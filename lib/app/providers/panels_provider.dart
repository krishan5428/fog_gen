// ignore_for_file: non_constant_identifier_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/strings.dart';
import '../../core/api/api_error_handler.dart';
import '../../core/data/pojo/panel_data.dart';
import '../../core/logging/app_logger.dart';
import '../../core/notifications/notification_manager.dart';
import '../../core/repo/panel_repo.dart';
import '../../core/responses/add_panel_response.dart';
import '../../features/mqtt/repository/fourg_repository.dart';
import '../../utils/auth_helper.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

enum PanelActionFlow {
  fetch,
  addIpGprs,
  addMqtt,
  deletePanel,
  addNumber,
  deleteNumber,
  changeAddress,
  changeAdminNumber,
  updateDetails,
}

enum PanelEvent {
  none,
  loadSuccess,
  loadFailure,
  addSuccess,
  addFailure,
  deleteSuccess,
  deleteFailure,
  updateSuccess,
  updateFailure,
}

@immutable
class PanelsState {
  const PanelsState({
    this.panels = const [],
    this.isLoading = false,
    this.isMutating = false,
    this.fromServer = false,
    this.loadFailed = false,
    this.isPollingPaused = false,
    this.errorMessage,
    this.actionFlow,
    this.event = PanelEvent.none,
    this.eventMessage = '',
    this.eventSeq = 0,
    this.addedPanelAccNo,
    this.updatedPanel,
  });

  final List<PanelData> panels;
  final bool isLoading;
  final bool isMutating;
  final bool fromServer;
  final bool loadFailed;
  final bool isPollingPaused;
  final String? errorMessage;
  final PanelActionFlow? actionFlow;
  final PanelEvent event;
  final String eventMessage;
  final int eventSeq;
  final String? addedPanelAccNo;
  final PanelData? updatedPanel;

  List<String> get siteNames {
    return panels
        .map((panel) => panel.siteName.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> get panelSimNumbers {
    return panels
        .map((panel) => panel.panelSimNumber.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<PanelData> filtered(String? siteFilter, {String typeFilter = 'ALL'}) {
    final trimmedSite = siteFilter?.trim() ?? '';
    final effectiveSite =
        (trimmedSite.isEmpty ||
            trimmedSite == 'All' ||
            !siteNames.contains(trimmedSite))
        ? null
        : trimmedSite;
    final type = typeFilter.trim().toUpperCase();
    return panels.where((panel) {
      final isFourG =
          panel.panelImei.trim().isNotEmpty ||
          panel.panelType.toUpperCase() == '4GCOM';
      final bool typeOk;
      if (type == 'ALL') {
        typeOk = true;
      } else if (type == '4GCOM') {
        typeOk = isFourG;
      } else if (type == 'SR1') {
        typeOk = !isFourG;
      } else {
        typeOk = panel.panelType.toUpperCase() == type;
      }
      final siteOk =
          effectiveSite == null || panel.siteName.trim() == effectiveSite;
      return typeOk && siteOk;
    }).toList();
  }

  PanelsState copyWith({
    List<PanelData>? panels,
    bool? isLoading,
    bool? isMutating,
    bool? fromServer,
    bool? loadFailed,
    bool? isPollingPaused,
    String? errorMessage,
    bool clearError = false,
    PanelActionFlow? actionFlow,
    bool clearActionFlow = false,
    PanelEvent? event,
    String? eventMessage,
    int? eventSeq,
    String? addedPanelAccNo,
    bool clearAddedPanelAccNo = false,
    PanelData? updatedPanel,
    bool clearUpdatedPanel = false,
  }) {
    return PanelsState(
      panels: panels ?? this.panels,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      fromServer: fromServer ?? this.fromServer,
      loadFailed: loadFailed ?? this.loadFailed,
      isPollingPaused: isPollingPaused ?? this.isPollingPaused,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      actionFlow: clearActionFlow ? null : (actionFlow ?? this.actionFlow),
      event: event ?? this.event,
      eventMessage: eventMessage ?? this.eventMessage,
      eventSeq: eventSeq ?? this.eventSeq,
      addedPanelAccNo: clearAddedPanelAccNo
          ? null
          : (addedPanelAccNo ?? this.addedPanelAccNo),
      updatedPanel: clearUpdatedPanel
          ? null
          : (updatedPanel ?? this.updatedPanel),
    );
  }
}

class SiteFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setFilter(String? site) {
    final trimmed = site?.trim() ?? '';
    state = (trimmed.isEmpty || trimmed == 'All') ? null : trimmed;
  }

  void clear() => state = null;
}

final siteFilterProvider = NotifierProvider<SiteFilterNotifier, String?>(
  SiteFilterNotifier.new,
);

class PanelTypeFilterNotifier extends Notifier<String> {
  @override
  String build() => 'ALL';

  void setFilter(String type) {
    final trimmed = type.trim();
    state = trimmed.isEmpty ? 'ALL' : trimmed;
  }

  void clear() => state = 'ALL';
}

final panelTypeFilterProvider =
    NotifierProvider<PanelTypeFilterNotifier, String>(
      PanelTypeFilterNotifier.new,
    );

class PanelSimMapNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => const {};

  void updateFromPanels(List<PanelData> panels) {
    state = {
      for (final p in panels)
        if (p.panelSimNumber.isNotEmpty) p.pnlId.toString(): p.panelSimNumber,
    };
  }

  void setMapping(String panelId, String simNumber) {
    state = {...state, panelId: simNumber};
  }

  void clear() => state = const {};
}

final panelSimMapProvider =
    NotifierProvider<PanelSimMapNotifier, Map<String, String>>(
      PanelSimMapNotifier.new,
    );

class PanelsNotifier extends Notifier<PanelsState> {
  static const String CACHED_PANELS_KEY = 'cached_panel_list';
  static const String PENDING_ADDS_KEY = 'pending_panels_list';
  static const String PENDING_UPDATES_KEY = 'pending_updates_list';
  static const String PENDING_DELETES_KEY = 'pending_deletes_list';

  bool _disposed = false;
  Future<void>? _syncInFlight;
  StreamSubscription<Map<String, dynamic>>? _hubChangedSub;

  /// Wait after each G4 provisioning write before reading it back.
  @visibleForTesting
  Duration fourGWriteSettle = const Duration(seconds: 3);

  /// G4 read-backs after a write before calling the write failed.
  int fourGReadAttempts = 3;

  PanelRepo get _repo => ref.read(panelRepoProvider);
  FourGRepository? get _fourGRepo => ref.read(fourGRepositoryProvider);

  @override
  PanelsState build() {
    _disposed = false;
    _hubChangedSub?.cancel();
    _hubChangedSub = NotificationManager.instance.hubChangedEvents.listen((_) {
      unawaited(_refreshOnHubChanged());
    });

    ref.listen<AuthState>(authProvider, (prev, next) {
      if (prev?.isLoggedIn == true && !next.isLoggedIn) {
        reset();
      }
    });

    ref.onDispose(() {
      _disposed = true;
      unawaited(_hubChangedSub?.cancel());
      _hubChangedSub = null;
    });

    return const PanelsState();
  }

  bool get _isAlive => !_disposed && ref.mounted;

  void _setState(PanelsState next) {
    if (!_isAlive) return;
    state = next;
  }

  void _updateState(PanelsState Function(PanelsState current) transform) {
    if (!_isAlive) return;
    state = transform(state);
  }

  Future<void> _refreshOnHubChanged() async {
    if (!_isAlive) return;
    final auth = ref.read(authProvider);
    final userId = auth.user?.usrId ?? await SharedPreferenceHelper.getUserId();
    if (userId == null || !_isAlive) return;
    await getPanels(userId: userId.toString());
  }

  void pausePolling() => _updateState((s) => s.copyWith(isPollingPaused: true));

  void resumePolling() =>
      _updateState((s) => s.copyWith(isPollingPaused: false));

  void reset() {
    _syncInFlight = null;
    _setState(const PanelsState());
  }

  Future<void> getPanels({required String userId}) async {
    if (!_isAlive) return;
    final hasCachedData = await _emitCachedData();
    if (!_isAlive) return;
    if (!hasCachedData) {
      _updateState(
        (s) => s.copyWith(isLoading: true, loadFailed: false, clearError: true),
      );
    }

    try {
      await _syncPendingOnce(userId);
      if (!_isAlive) return;
      final response = await _repo.getPanels(userId);
      if (!_isAlive) return;
      if (response.status) {
        await _cachePanels(response.panelsData);
        await _emitCachedData(fromServer: true);
      } else if (!hasCachedData) {
        final fallback = await _emitCachedData();
        if (!fallback) {
          _updateState(
            (s) => s.copyWith(
              isLoading: false,
              loadFailed: true,
              errorMessage: 'No internet and no data available.',
              actionFlow: PanelActionFlow.fetch,
              event: PanelEvent.loadFailure,
              eventMessage: 'No internet and no data available.',
              eventSeq: s.eventSeq + 1,
            ),
          );
        }
      }
    } catch (_) {
      if (!_isAlive) return;
      if (!hasCachedData) {
        final fallback = await _emitCachedData();
        if (!fallback) {
          _updateState(
            (s) => s.copyWith(
              isLoading: false,
              loadFailed: true,
              errorMessage: 'No internet and no data available.',
              actionFlow: PanelActionFlow.fetch,
              event: PanelEvent.loadFailure,
              eventMessage: 'No internet and no data available.',
              eventSeq: s.eventSeq + 1,
            ),
          );
        }
      }
    }
  }

  Future<bool> _emitCachedData({bool fromServer = false}) async {
    try {
      final cachedString = await SharedPreferenceHelper.getString(
        CACHED_PANELS_KEY,
      );
      if (!_isAlive) return false;
      List<PanelData> cachedList = [];
      if (cachedString != null && cachedString.isNotEmpty) {
        final List<dynamic> jsonList = json.decode(cachedString);
        cachedList = jsonList.map((e) => PanelData.fromJson(e)).toList();
      }
      final pendingAdds = await _getPendingList(PENDING_ADDS_KEY);
      if (!_isAlive) return false;
      final combined = [...pendingAdds, ...cachedList];
      _updateState(
        (s) => s.copyWith(
          panels: combined,
          isLoading: false,
          loadFailed: false,
          fromServer: fromServer,
          clearError: true,
          actionFlow: PanelActionFlow.fetch,
          event: PanelEvent.loadSuccess,
          eventMessage: '',
          eventSeq: s.eventSeq + 1,
        ),
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        AppLogger.w('Panels cache load error: $e');
      }
      return false;
    }
  }

  Future<void> addPanel({
    required String userId,
    required String panelType,
    required String panelName,
    required String site,
    required String panelSimNumber,
    required String adminCode,
    required String adminMobileNumber,
    required String mobileNumberSubId,
    required String mobileNumber1,
    required String mobileNumber2,
    required String mobileNumber3,
    required String mobileNumber4,
    required String mobileNumber5,
    required String mobileNumber6,
    required String mobileNumber7,
    required String mobileNumber8,
    required String mobileNumber9,
    required String mobileNumber10,
    required String address,
    required String cOn,
    required bool is_ip_gsm_panel,
    required bool is_ip_panel,
    required String ip_address,
    required String port_no,
    required String static_ip_address,
    required String static_port_no,
    required String password,
    String panel_acc_no = '',
    required String mac_id,
    required String version,
    String imei = '',
    PanelActionFlow? flow,
  }) async {
    final isFourG =
        panelType == fourGComPanelType || fourGComPanels.contains(panelName);
    final resolvedFlow =
        flow ?? (isFourG ? PanelActionFlow.addMqtt : PanelActionFlow.addIpGprs);

    if (isFourG) {
      await _addFourGPanel(
        userId: userId,
        panelType: panelType,
        panelName: panelName,
        site: site,
        imei: imei,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        address: address,
        cOn: cOn,
        password: password,
        flow: resolvedFlow,
      );
      return;
    }

    _setState(
      state.copyWith(
        isMutating: true,
        actionFlow: resolvedFlow,
        event: PanelEvent.none,
        eventMessage: '',
        clearAddedPanelAccNo: true,
      ),
    );

    try {
      final response = await _repo.addPanel(
        userId: userId,
        panelType: panelType,
        panelName: panelName,
        site: site,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        mobileNumberSubId: mobileNumberSubId,
        mobileNumber1: mobileNumber1,
        mobileNumber2: mobileNumber2,
        mobileNumber3: mobileNumber3,
        mobileNumber4: mobileNumber4,
        mobileNumber5: mobileNumber5,
        mobileNumber6: mobileNumber6,
        mobileNumber7: mobileNumber7,
        mobileNumber8: mobileNumber8,
        mobileNumber9: mobileNumber9,
        mobileNumber10: mobileNumber10,
        address: address,
        cOn: cOn,
        ip_address: ip_address,
        port_no: port_no,
        static_ip_address: static_ip_address,
        static_port_no: static_port_no,
        password: password,
        is_ip_panel: is_ip_panel,
        is_ip_gsm_panel: is_ip_gsm_panel,
        panel_acc_no: panel_acc_no,
        mac_id: mac_id,
        version: version,
      );

      if (response.status) {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: resolvedFlow,
            event: PanelEvent.addSuccess,
            eventMessage: response.msg,
            addedPanelAccNo: response.panelAccNo,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
      } else {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: resolvedFlow,
            event: PanelEvent.addFailure,
            eventMessage: response.msg,
            eventSeq: state.eventSeq + 1,
          ),
        );
      }
    } catch (_) {
      final tempPanel = PanelData(
        pnlId: -DateTime.now().millisecondsSinceEpoch,
        usrId: userId,
        appType: 'fogshield',
        panelType: panelType,
        panelName: panelName,
        siteName: site,
        siteAddress: address,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        mobileNumberSubId: mobileNumberSubId,
        mobileNumber1: mobileNumber1,
        mobileNumber2: mobileNumber2,
        mobileNumber3: mobileNumber3,
        mobileNumber4: mobileNumber4,
        mobileNumber5: mobileNumber5,
        mobileNumber6: mobileNumber6,
        mobileNumber7: mobileNumber7,
        mobileNumber8: mobileNumber8,
        mobileNumber9: mobileNumber9,
        mobileNumber10: mobileNumber10,
        cOn: cOn,
        ipAdd: ip_address,
        portNo: port_no,
        staticIp: static_ip_address,
        staticPort: static_port_no,
        pass: password,
        isIpPanel: is_ip_panel,
        isIpGsmPanel: is_ip_gsm_panel,
        pnlAccNo: panel_acc_no,
        pnlMac: mac_id,
        pnlVer: version,
        pnlLineNo: '',
        pnlRcvrNo: '',
        usr1: '',
        usr2: '',
        usr3: '',
        usr4: '',
      );

      await _addToPendingList(PENDING_ADDS_KEY, tempPanel);
      _setState(
        state.copyWith(
          isMutating: false,
          actionFlow: resolvedFlow,
          event: PanelEvent.addSuccess,
          eventMessage: 'Saved Offline.',
          eventSeq: state.eventSeq + 1,
        ),
      );
      unawaited(getPanels(userId: userId));
    }
  }

  Future<String?> _readBack(
    Future<String?> Function() read,
    bool Function(String? reply) ok,
  ) async {
    String? reply;
    for (var i = 0; i < fourGReadAttempts; i++) {
      await Future.delayed(fourGWriteSettle);
      reply = await read();
      if (ok(reply)) return reply;
      AppLogger.d('⏳ Read-back ${i + 1}/$fourGReadAttempts not yet: $reply');
    }
    return reply;
  }

  Future<void> _addFourGPanel({
    required String userId,
    required String panelType,
    required String panelName,
    required String site,
    required String imei,
    required String panelSimNumber,
    required String adminCode,
    required String adminMobileNumber,
    required String address,
    required String cOn,
    required String password,
    required PanelActionFlow flow,
  }) async {
    _setState(
      state.copyWith(
        isMutating: true,
        actionFlow: flow,
        event: PanelEvent.none,
        eventMessage: '',
        clearAddedPanelAccNo: true,
      ),
    );

    final formattedPassword = password.startsWith('00')
        ? password
        : '00$password';
    final repo = _fourGRepo;
    if (repo == null) {
      _setState(
        state.copyWith(
          isMutating: false,
          actionFlow: flow,
          event: PanelEvent.addFailure,
          eventMessage: 'MQTT service not available',
          eventSeq: state.eventSeq + 1,
        ),
      );
      return;
    }

    var mqttConnected = false;
    try {
      AppLogger.d('🚀 Starting MQTT handshake');
      mqttConnected = await repo.connectPanel(
        imei: imei,
        passcode: formattedPassword,
      );
    } catch (e) {
      AppLogger.d('MQTT handshake error: $e');
    }
    AppLogger.d('MQTT Result: $mqttConnected');
    if (!mqttConnected) {
      _setState(
        state.copyWith(
          isMutating: false,
          actionFlow: flow,
          event: PanelEvent.addFailure,
          eventMessage: 'Device MQTT handshake failed',
          eventSeq: state.eventSeq + 1,
        ),
      );
      return;
    }

    final AddPanelResponse response;
    try {
      response = await _repo.addPanel(
        userId: userId,
        panelType: panelType,
        panelName: panelName,
        site: site,
        panelSimNumber: panelSimNumber,
        adminCode: adminCode,
        adminMobileNumber: adminMobileNumber,
        mobileNumberSubId: '0',
        mobileNumber1: '0000000000',
        mobileNumber2: '0000000000',
        mobileNumber3: '0000000000',
        mobileNumber4: '0000000000',
        mobileNumber5: '0000000000',
        mobileNumber6: '0000000000',
        mobileNumber7: '0000000000',
        mobileNumber8: '0000000000',
        mobileNumber9: '0000000000',
        mobileNumber10: '0000000000',
        address: address,
        cOn: cOn,
        ip_address: '',
        port_no: '',
        static_ip_address: '',
        static_port_no: '',
        password: formattedPassword,
        is_ip_panel: false,
        is_ip_gsm_panel: false,
        panel_acc_no: '',
        mac_id: '',
        version: '',
        imei: imei,
      );
    } catch (e) {
      _setState(
        state.copyWith(
          isMutating: false,
          actionFlow: flow,
          event: PanelEvent.addFailure,
          eventMessage: e.toString(),
          eventSeq: state.eventSeq + 1,
        ),
      );
      return;
    }

    if (!response.status) {
      _setState(
        state.copyWith(
          isMutating: false,
          actionFlow: flow,
          event: PanelEvent.addFailure,
          eventMessage: response.msg.isNotEmpty
              ? response.msg
              : 'Add Device failed',
          eventSeq: state.eventSeq + 1,
        ),
      );
      return;
    }

    AppLogger.d('PANEL ACC NO: ${response.panelAccNo}');
    AppLogger.d('PANEL DB ID: ${response.pnlId}');

    Future<void> rollback(String message) async {
      try {
        final pnlId = response.pnlId ?? await _findPanelIdByImei(userId, imei);
        if (pnlId != null) {
          await _repo.deletePanel(userId, pnlId, permanent: true);
          AppLogger.d('✅ Rollback completed');
        } else {
          AppLogger.w('⚠️ Rollback skipped: pnl_id not found for IMEI $imei');
        }
      } catch (e) {
        AppLogger.w('⚠️ Rollback failed: $e');
      }
      _setState(
        state.copyWith(
          isMutating: false,
          actionFlow: flow,
          event: PanelEvent.addFailure,
          eventMessage: message,
          eventSeq: state.eventSeq + 1,
        ),
      );
    }

    final panelAccNo = response.panelAccNo ?? '';
    if (panelAccNo.isEmpty) {
      await rollback('Server did not return a Device ID. Device removed.');
      return;
    }

    try {
      AppLogger.d('📤 Assigning Panel ID: $panelAccNo');
      await repo.assignPanelId(
        imei: imei,
        passcode: formattedPassword,
        panelId: panelAccNo,
      );
      String idOf(String? reply) {
        var id = reply ?? '';
        if (id.contains('\$')) {
          final parts = id.split('\$');
          if (parts.length >= 7) id = parts[6];
        }
        return id;
      }

      final readBackId = await _readBack(
        () => repo.readPanelId(imei: imei, passcode: formattedPassword),
        (r) => idOf(r) == panelAccNo,
      );
      AppLogger.d('READ BACK PANEL ID: $readBackId');
      if (idOf(readBackId) != panelAccNo) {
        await rollback('Device ID verification failed. Device removed.');
        return;
      }

      AppLogger.d('📤 Assigning Admin Number...');
      await repo.assignAdminNumber(
        imei: imei,
        passcode: formattedPassword,
        adminNumber: adminMobileNumber,
      );
      final telephoneResponse = await _readBack(
        () =>
            repo.readTelephoneSettings(imei: imei, passcode: formattedPassword),
        (r) => r != null && r.contains(adminMobileNumber.trim()),
      );
      if (telephoneResponse == null) {
        await rollback('Unable to verify Admin Number. Device removed.');
        return;
      }
      if (!telephoneResponse.contains(adminMobileNumber.trim())) {
        AppLogger.d('❌ Admin Number Verification Failed: $telephoneResponse');
        await rollback('Admin Number verification failed. Device removed.');
        return;
      }

      await repo.assignDestinationSettings(
        imei: imei,
        passcode: formattedPassword,
      );
      const expectedIp = '182.73.129.27';
      const expectedPort = '05600';
      final destinationResponse = await _readBack(
        () => repo.readDestinationSettings(
          imei: imei,
          passcode: formattedPassword,
        ),
        (r) => r != null && r.contains(expectedIp) && r.contains(expectedPort),
      );
      if (destinationResponse == null) {
        await rollback(
          'Unable to verify destination settings. Device removed.',
        );
        return;
      }
      if (!destinationResponse.contains(expectedIp) ||
          !destinationResponse.contains(expectedPort)) {
        await rollback('Destination verification failed. Device removed.');
        return;
      }
      AppLogger.d('✅ Destination Verified');
    } catch (e) {
      await rollback(e.toString());
      return;
    }

    _setState(
      state.copyWith(
        isMutating: false,
        actionFlow: flow,
        event: PanelEvent.addSuccess,
        eventMessage: response.msg,
        addedPanelAccNo: panelAccNo,
        eventSeq: state.eventSeq + 1,
      ),
    );
    unawaited(getPanels(userId: userId));
  }

  Future<int?> _findPanelIdByImei(String userId, String imei) async {
    final panels = await _repo.getPanels(userId);
    if (!panels.status) return null;
    for (final p in panels.panelsData) {
      if (p.panelImei.trim() == imei.trim()) return p.pnlId;
    }
    return null;
  }

  Future<void> deletePanel({
    required String userId,
    required int panelId,
    PanelActionFlow flow = PanelActionFlow.deletePanel,
  }) async {
    _setState(
      state.copyWith(
        isMutating: true,
        actionFlow: flow,
        event: PanelEvent.none,
        eventMessage: '',
      ),
    );

    try {
      final response = await _repo.deletePanel(userId, panelId);
      if (response.status) {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.deleteSuccess,
            eventMessage: 'Panel Deleted Successfully',
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
      } else {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.deleteFailure,
            eventMessage: 'Error deleting panel',
            eventSeq: state.eventSeq + 1,
          ),
        );
      }
    } catch (_) {
      if (panelId < 0) {
        await _removeFromPendingList(PENDING_ADDS_KEY, panelId);
      } else {
        await _removeFromCache(panelId);
        await _addPendingAction(PENDING_DELETES_KEY, {'id': panelId});
      }
      _setState(
        state.copyWith(
          isMutating: false,
          actionFlow: flow,
          event: PanelEvent.deleteSuccess,
          eventMessage: 'Deleted Offline',
          eventSeq: state.eventSeq + 1,
        ),
      );
      unawaited(getPanels(userId: userId));
    }
  }

  Future<void> updatePanelData({
    required String userId,
    required int panelId,
    required String key,
    required String value,
    PanelActionFlow flow = PanelActionFlow.updateDetails,
  }) async {
    _setState(
      state.copyWith(
        isMutating: true,
        actionFlow: flow,
        event: PanelEvent.none,
        eventMessage: '',
        clearUpdatedPanel: true,
      ),
    );

    try {
      final response = await _repo.updatePanelData(userId, panelId, key, value);
      if (response.status && response.panelData != null) {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateSuccess,
            eventMessage: response.msg,
            updatedPanel: response.panelData!,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
      } else if (response.status) {
        final updated = await _updateLocalPanel(panelId, {key: value});
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateSuccess,
            eventMessage: response.msg.isNotEmpty
                ? response.msg
                : 'Updated Successfully',
            updatedPanel: updated,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
      } else {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateFailure,
            eventMessage: response.msg,
            eventSeq: state.eventSeq + 1,
          ),
        );
      }
    } catch (e) {
      if (e.toString().contains('SERVER_UPDATED_BUT_NO_DATA')) {
        final updated = await _updateLocalPanel(panelId, {key: value});
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateSuccess,
            eventMessage: 'Updated Successfully',
            updatedPanel: updated,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
        return;
      }

      if (!isNetworkError(e)) {
        _failUpdate(flow, e);
        return;
      }

      final updated = await _updateLocalPanel(panelId, {key: value});
      if (updated != null) {
        if (panelId > 0) {
          await _addPendingAction(PENDING_UPDATES_KEY, {
            'id': panelId,
            'key': key,
            'value': value,
          });
        }
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateSuccess,
            eventMessage: 'Updated Offline',
            updatedPanel: updated,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
      } else {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateFailure,
            eventMessage: 'Failed to update offline',
            eventSeq: state.eventSeq + 1,
          ),
        );
      }
    }
  }

  Future<void> updatePanelDataList({
    required String userId,
    required int panelId,
    required List<String> keys,
    required List<dynamic> values,
    PanelActionFlow flow = PanelActionFlow.updateDetails,
  }) async {
    _setState(
      state.copyWith(
        isMutating: true,
        actionFlow: flow,
        event: PanelEvent.none,
        eventMessage: '',
        clearUpdatedPanel: true,
      ),
    );

    try {
      final response = await _repo.updatePanelDataInList(
        userId,
        panelId,
        keys,
        values,
      );
      if (response.status && response.panelData != null) {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateSuccess,
            eventMessage: response.msg,
            updatedPanel: response.panelData!,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
      } else if (response.status) {
        final changes = <String, dynamic>{};
        for (var i = 0; i < keys.length; i++) {
          changes[keys[i]] = values[i];
        }
        final updated = await _updateLocalPanel(panelId, changes);
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateSuccess,
            eventMessage: response.msg.isNotEmpty
                ? response.msg
                : 'Updated Successfully',
            updatedPanel: updated,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
      } else {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateFailure,
            eventMessage: response.msg,
            eventSeq: state.eventSeq + 1,
          ),
        );
      }
    } catch (e) {
      final changes = <String, dynamic>{};
      for (var i = 0; i < keys.length; i++) {
        changes[keys[i]] = values[i];
      }

      if (e.toString().contains('SERVER_UPDATED_BUT_NO_DATA')) {
        final updated = await _updateLocalPanel(panelId, changes);
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateSuccess,
            eventMessage: 'Updated Successfully',
            updatedPanel: updated,
            eventSeq: state.eventSeq + 1,
          ),
        );
        unawaited(getPanels(userId: userId));
        return;
      }

      if (!isNetworkError(e)) {
        _failUpdate(flow, e);
        return;
      }

      try {
        final updated = await _updateLocalPanel(panelId, changes);
        if (updated != null) {
          if (panelId > 0) {
            for (var i = 0; i < keys.length; i++) {
              await _addPendingAction(PENDING_UPDATES_KEY, {
                'id': panelId,
                'key': keys[i],
                'value': values[i],
              });
            }
          }
          _setState(
            state.copyWith(
              isMutating: false,
              actionFlow: flow,
              event: PanelEvent.updateSuccess,
              eventMessage: 'Updated Offline',
              updatedPanel: updated,
              eventSeq: state.eventSeq + 1,
            ),
          );
          unawaited(getPanels(userId: userId));
        } else {
          _setState(
            state.copyWith(
              isMutating: false,
              actionFlow: flow,
              event: PanelEvent.updateFailure,
              eventMessage: 'Failed to update offline (Panel not found)',
              eventSeq: state.eventSeq + 1,
            ),
          );
        }
      } catch (innerE) {
        _setState(
          state.copyWith(
            isMutating: false,
            actionFlow: flow,
            event: PanelEvent.updateFailure,
            eventMessage: 'Offline update failed: $innerE',
            eventSeq: state.eventSeq + 1,
          ),
        );
      }
    }
  }

  /// The server could be reached but the update failed (bad reply, server
  /// error): show it as a failure, and don't keep it to resend later.
  void _failUpdate(PanelActionFlow flow, Object error) {
    AppLogger.w('Panel update failed: $error');
    _setState(
      state.copyWith(
        isMutating: false,
        actionFlow: flow,
        event: PanelEvent.updateFailure,
        eventMessage: 'Update failed. Please try again.',
        eventSeq: state.eventSeq + 1,
      ),
    );
  }

  Future<void> _syncPendingOnce(String userId) {
    return _syncInFlight ??= _syncAllPendingActions(
      userId,
    ).whenComplete(() => _syncInFlight = null);
  }

  Future<void> _syncAllPendingActions(String userId) async {
    final adds = await _getPendingList(PENDING_ADDS_KEY);
    if (adds.isNotEmpty) {
      final remAdds = <PanelData>[];
      for (final p in adds) {
        try {
          final res = await _repo.addPanel(
            userId: userId,
            panelType: p.panelType,
            panelName: p.panelName,
            site: p.siteName,
            panelSimNumber: p.panelSimNumber,
            adminCode: p.adminCode,
            adminMobileNumber: p.adminMobileNumber,
            mobileNumberSubId: p.mobileNumberSubId,
            mobileNumber1: p.mobileNumber1,
            mobileNumber2: p.mobileNumber2,
            mobileNumber3: p.mobileNumber3,
            mobileNumber4: p.mobileNumber4,
            mobileNumber5: p.mobileNumber5,
            mobileNumber6: p.mobileNumber6,
            mobileNumber7: p.mobileNumber7,
            mobileNumber8: p.mobileNumber8,
            mobileNumber9: p.mobileNumber9,
            mobileNumber10: p.mobileNumber10,
            address: p.siteAddress,
            cOn: p.cOn,
            ip_address: p.ipAdd,
            port_no: p.portNo,
            static_ip_address: p.staticIp,
            static_port_no: p.staticPort,
            password: p.pass,
            is_ip_panel: p.isIpPanel,
            is_ip_gsm_panel: p.isIpGsmPanel,
            panel_acc_no: p.pnlAccNo,
            mac_id: p.pnlMac,
            version: p.pnlVer,
          );
          if (!res.status) remAdds.add(p);
        } catch (_) {
          remAdds.add(p);
        }
      }
      await _savePendingList(PENDING_ADDS_KEY, remAdds);
    }

    final dels = await _getPendingActions(PENDING_DELETES_KEY);
    if (dels.isNotEmpty) {
      final remDels = <Map<String, dynamic>>[];
      for (final d in dels) {
        try {
          await _repo.deletePanel(userId, d['id']);
        } catch (_) {
          remDels.add(d);
        }
      }
      await _savePendingActions(PENDING_DELETES_KEY, remDels);
    }

    final upds = await _getPendingActions(PENDING_UPDATES_KEY);
    if (upds.isNotEmpty) {
      final remUpds = <Map<String, dynamic>>[];
      for (final u in upds) {
        try {
          if (u['endpoint'] == 'updateAdminCode') {
            await _repo.updateAdminCode(userId, u['id'], u['adminCode']);
          } else {
            await _repo.updatePanelData(userId, u['id'], u['key'], u['value']);
          }
        } catch (_) {
          remUpds.add(u);
        }
      }
      await _savePendingActions(PENDING_UPDATES_KEY, remUpds);
    }
  }

  Future<PanelData?> _updateLocalPanel(
    int panelId,
    Map<String, dynamic> changes,
  ) async {
    final pending = await _getPendingList(PENDING_ADDS_KEY);
    final idx = pending.indexWhere((p) => p.pnlId == panelId);
    if (idx != -1) {
      return pending[idx];
    }

    final str = await SharedPreferenceHelper.getString(CACHED_PANELS_KEY);
    if (str != null) {
      final List<dynamic> list = json.decode(str);
      final panels = list.map((e) => PanelData.fromJson(e)).toList();
      final cIdx = panels.indexWhere((p) => p.pnlId == panelId);
      if (cIdx != -1) {
        final target = Map<String, dynamic>.from(list[cIdx] as Map);
        changes.forEach((k, v) => target[k] = v);
        list[cIdx] = target;
        await SharedPreferenceHelper.setString(
          CACHED_PANELS_KEY,
          json.encode(list),
        );
        return PanelData.fromJson(target);
      }
    }
    return null;
  }

  Future<void> _removeFromCache(int panelId) async {
    final str = await SharedPreferenceHelper.getString(CACHED_PANELS_KEY);
    if (str != null) {
      final List<dynamic> list = json.decode(str);
      list.removeWhere((i) => i['pnl_id'] == panelId);
      await SharedPreferenceHelper.setString(
        CACHED_PANELS_KEY,
        json.encode(list),
      );
    }
  }

  Future<void> _cachePanels(List<PanelData> panels) async {
    await SharedPreferenceHelper.setString(
      CACHED_PANELS_KEY,
      json.encode(panels.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<PanelData>> _getPendingList(String key) async {
    final str = await SharedPreferenceHelper.getString(key);
    return (str != null && str.isNotEmpty)
        ? (json.decode(str) as List).map((e) => PanelData.fromJson(e)).toList()
        : [];
  }

  Future<void> _addToPendingList(String key, PanelData item) async {
    final list = await _getPendingList(key);
    list.insert(0, item);
    await _savePendingList(key, list);
  }

  Future<void> _savePendingList(String key, List<PanelData> list) async {
    await SharedPreferenceHelper.setString(
      key,
      json.encode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _removeFromPendingList(String key, int id) async {
    final list = await _getPendingList(key);
    list.removeWhere((p) => p.pnlId == id);
    await _savePendingList(key, list);
  }

  Future<List<Map<String, dynamic>>> _getPendingActions(String key) async {
    final str = await SharedPreferenceHelper.getString(key);
    return (str != null && str.isNotEmpty)
        ? List<Map<String, dynamic>>.from(json.decode(str))
        : [];
  }

  Future<void> _addPendingAction(String key, Map<String, dynamic> item) async {
    final list = await _getPendingActions(key);
    list.add(item);
    await _savePendingActions(key, list);
  }

  Future<void> _savePendingActions(
    String key,
    List<Map<String, dynamic>> list,
  ) async {
    await SharedPreferenceHelper.setString(key, json.encode(list));
  }
}

final panelsProvider = NotifierProvider<PanelsNotifier, PanelsState>(
  PanelsNotifier.new,
);
