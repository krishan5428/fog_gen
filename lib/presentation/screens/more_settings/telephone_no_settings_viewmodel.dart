import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/packets.dart';
import 'package:logger/logger.dart';

import '../../../core/data/pojo/panel_data.dart';
import '../../../core/responses/socket_repository.dart';
import '../../../core/utils/application_class.dart';

enum AlertType {
  disabled(0, "Disable"),
  sms(1, "SMS"),
  call(2, "Call"),
  smsAndCall(3, "SMS and Call");

  const AlertType(this.value, this.displayName);
  final int value;
  final String displayName;

  static AlertType fromValue(int value) {
    return AlertType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => AlertType.disabled,
    );
  }

  Map<String, dynamic> toJson() => {'value': value};
  static AlertType fromJson(Map<String, dynamic> json) =>
      fromValue(json['value'] ?? 0);
}

class TelephoneNumberSetting {
  String number;
  AlertType type;

  TelephoneNumberSetting({required this.number, required this.type});

  TelephoneNumberSetting copyWith({String? number, AlertType? type}) {
    return TelephoneNumberSetting(
      number: number ?? this.number,
      type: type ?? this.type,
    );
  }

  Map<String, dynamic> toJson() => {'number': number, 'type': type.toJson()};

  factory TelephoneNumberSetting.fromJson(Map<String, dynamic> json) =>
      TelephoneNumberSetting(
        number: json['number'] ?? "",
        type: AlertType.fromJson(json['type']),
      );
}

enum TelephoneSettingsEvent {
  none,
  showUpdateSuccessToast,
  showUpdateFailedToast,
  showFetchFailedToast,
  settingsReverted,
}

@immutable
class TelephoneSettingsState {
  const TelephoneSettingsState({
    this.isLoading = true,
    this.isUpdating = false,
    required this.settings,
    this.event = TelephoneSettingsEvent.none,
    this.eventSeq = 0,
    this.hasLoadedFromPanel = false,
    this.lastUpdateMessage = '',
  });

  final bool isLoading;
  final bool isUpdating;
  final List<TelephoneNumberSetting> settings;
  final TelephoneSettingsEvent event;
  final int eventSeq;
  final bool hasLoadedFromPanel;
  final String lastUpdateMessage;

  TelephoneSettingsState copyWith({
    bool? isLoading,
    bool? isUpdating,
    List<TelephoneNumberSetting>? settings,
    TelephoneSettingsEvent? event,
    int? eventSeq,
    bool? hasLoadedFromPanel,
    String? lastUpdateMessage,
  }) {
    return TelephoneSettingsState(
      isLoading: isLoading ?? this.isLoading,
      isUpdating: isUpdating ?? this.isUpdating,
      settings: settings ?? this.settings,
      event: event ?? this.event,
      eventSeq: eventSeq ?? this.eventSeq,
      hasLoadedFromPanel: hasLoadedFromPanel ?? this.hasLoadedFromPanel,
      lastUpdateMessage: lastUpdateMessage ?? this.lastUpdateMessage,
    );
  }
}

class TelephoneSettingsNotifier extends Notifier<TelephoneSettingsState> {
  TelephoneSettingsNotifier(this.panelData);

  final PanelData panelData;
  final log = Logger();

  List<TelephoneNumberSetting> _fetchedSettings = _emptySettings();
  bool _isDisposed = false;

  /// One socket for this screen's lifetime, kept alive by the watch in
  /// [build] (a bare `ref.read` of the autoDispose provider could hand out a
  /// new one on every call, losing its send queue).
  late SocketRepository _socketRepository;

  static List<TelephoneNumberSetting> _emptySettings() => List.generate(
    10,
    (_) => TelephoneNumberSetting(number: "", type: AlertType.disabled),
  );

  @override
  TelephoneSettingsState build() {
    _isDisposed = false;
    _socketRepository = ref.watch(socketRepoProvider);
    _fetchedSettings = _emptySettings();
    ref.onDispose(() => _isDisposed = true);
    _initializePanelConnection();
    unawaited(Future.microtask(fetchTelephoneNumbers));
    return TelephoneSettingsState(isLoading: true, settings: _emptySettings());
  }

  bool get _isAlive => !_isDisposed && ref.mounted;

  void _initializePanelConnection() {
    final app = Application();
    app.mIPAddress = panelData.ipAdd;
    app.mPortNumber = int.tryParse(panelData.portNo);
    app.mPassword = panelData.pass;
    app.mStaticIPAddress = panelData.staticIp;
    app.mStaticPortNumber = int.tryParse(panelData.staticPort);
  }

  void _setEvent(
    TelephoneSettingsEvent event, {
    String? lastUpdateMessage,
    List<TelephoneNumberSetting>? settings,
  }) {
    if (!_isAlive) return;
    state = state.copyWith(
      event: event,
      eventSeq: state.eventSeq + 1,
      lastUpdateMessage: lastUpdateMessage,
      settings: settings,
    );
  }

  void resetEvent() {
    if (!_isAlive) return;
    state = state.copyWith(event: TelephoneSettingsEvent.none);
  }

  List<TelephoneNumberSetting> _deepCopySettings(
    List<TelephoneNumberSetting> source,
  ) {
    final String encoded = jsonEncode(source.map((e) => e.toJson()).toList());
    final List<dynamic> decoded = jsonDecode(encoded);
    return decoded.map((e) => TelephoneNumberSetting.fromJson(e)).toList();
  }

  Future<void> fetchTelephoneNumbers() async {
    if (!_isAlive) return;
    if (!state.isLoading) {
      state = state.copyWith(isLoading: true);
    }

    try {
      final response = await _socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["018"]),
        isPriority: true,
      );
      if (!_isAlive) return;
      if (!_parseReadResponse(response)) {
        _setEvent(TelephoneSettingsEvent.showFetchFailedToast);
      }
    } catch (e) {
      log.e("Failed to fetch telephone numbers: $e");
      if (_isAlive) {
        _setEvent(TelephoneSettingsEvent.showFetchFailedToast);
      }
    } finally {
      if (_isAlive) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  /// Returns false when [data] isn't a complete 018 read reply.
  bool _parseReadResponse(String data) {
    AppLogger.d("telephone number response: $data");
    if (!data.startsWith("S*018#") || !data.endsWith("*E")) {
      log.w("Invalid telephone data format: $data");
      return false;
    }

    final parts = data.substring(6, data.length - 2).split('#');
    if (parts.length < 20) {
      log.w("Incomplete response. Expected 20 parts, got ${parts.length}");
      return false;
    }

    final List<TelephoneNumberSetting> newSettings = [];
    for (int i = 0; i < 10; i++) {
      final number = parts[i * 2];
      final typeValue = int.tryParse(parts[i * 2 + 1]) ?? 0;

      newSettings.add(
        TelephoneNumberSetting(
          number: number == "DISABLED" ? "" : number,
          type: AlertType.fromValue(typeValue),
        ),
      );
    }

    _fetchedSettings = _deepCopySettings(newSettings);
    state = state.copyWith(
      settings: _deepCopySettings(newSettings),
      hasLoadedFromPanel: true,
    );

    log.i("Telephone settings loaded successfully.");
    return true;
  }

  void updateLocalSetting(int index, {String? number, AlertType? type}) {
    if (!_isAlive) return;
    if (index < 0 || index >= state.settings.length) return;

    final next = List<TelephoneNumberSetting>.from(state.settings);
    next[index] = next[index].copyWith(number: number, type: type);
    state = state.copyWith(settings: next);
  }

  void cancelChanges() {
    if (!_isAlive) return;
    _setEvent(
      TelephoneSettingsEvent.settingsReverted,
      settings: _deepCopySettings(_fetchedSettings),
    );
  }

  void _handleNoImplementation() {
    log.w("No action executed. Operation not implemented or unavailable.");
    _setEvent(
      TelephoneSettingsEvent.showUpdateFailedToast,
      lastUpdateMessage: "Cannot complete this operation right now.",
    );
  }

  Future<void> submitAllChanges() async {
    if (!_isAlive) return;
    if (state.isUpdating) {
      log.w("Update already in progress.");
      return;
    }
    if (!state.hasLoadedFromPanel) {
      log.w("Refusing to save: numbers were never read from the panel.");
      _setEvent(
        TelephoneSettingsEvent.showUpdateFailedToast,
        lastUpdateMessage:
            "Could not read the panel's numbers. Refresh before saving.",
      );
      return;
    }

    state = state.copyWith(isUpdating: true);

    // Prepare packet
    final List<String> packetArgs = ["018"];
    for (final setting in state.settings) {
      packetArgs.add(setting.number.isEmpty ? "DISABLED" : setting.number);
      packetArgs.add(setting.type.value.toString());
    }

    try {
      final writeResponse = await _socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: false, args: packetArgs),
        isPriority: true,
      );
      if (!_isAlive) return;

      if (writeResponse == "S*018#0*E") {
        log.i("Update successful, reloading data.");

        await fetchTelephoneNumbers();
        if (!_isAlive) return;

        _setEvent(
          TelephoneSettingsEvent.showUpdateSuccessToast,
          lastUpdateMessage: "Telephone settings updated successfully.",
        );
      } else {
        log.w("Unexpected write response: $writeResponse");
        _handleNoImplementation();
      }
    } catch (e) {
      log.e("Failed to send update packet: $e");
      if (_isAlive) _handleNoImplementation();
    } finally {
      if (_isAlive) {
        state = state.copyWith(isUpdating: false);
      }
    }
  }
}

final telephoneSettingsProvider = NotifierProvider.autoDispose
    .family<TelephoneSettingsNotifier, TelephoneSettingsState, PanelData>(
      TelephoneSettingsNotifier.new,
    );
