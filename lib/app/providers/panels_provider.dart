import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/pojo/panel_data.dart';
import '../../core/logging/app_logger.dart';
import '../../core/notifications/notification_manager.dart';
import '../../core/repo/panel_repo.dart';
import '../../presentation/cubit/panel/panel_cubit.dart';
import '../../utils/auth_helper.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

@immutable
class PanelsState {
  const PanelsState({
    this.panels = const [],
    this.isLoading = false,
    this.fromServer = false,
    this.isPollingPaused = false,
    this.errorMessage,
  });

  final List<PanelData> panels;
  final bool isLoading;
  final bool fromServer;
  final bool isPollingPaused;
  final String? errorMessage;

  List<PanelData> filtered(String? siteFilter) {
    final f = siteFilter?.trim() ?? '';
    if (f.isEmpty || f == 'All') return panels;
    return panels.where((p) => p.siteName == f).toList();
  }

  PanelsState copyWith({
    List<PanelData>? panels,
    bool? isLoading,
    bool? fromServer,
    bool? isPollingPaused,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PanelsState(
      panels: panels ?? this.panels,
      isLoading: isLoading ?? this.isLoading,
      fromServer: fromServer ?? this.fromServer,
      isPollingPaused: isPollingPaused ?? this.isPollingPaused,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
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
  bool _disposed = false;
  Future<void>? _syncInFlight;
  StreamSubscription<Map<String, dynamic>>? _hubChangedSub;

  PanelRepo get _repo => ref.read(panelRepoProvider);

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

  void _setState(PanelsState next) {
    if (_disposed) return;
    state = next;
  }

  Future<void> _refreshOnHubChanged() async {
    final auth = ref.read(authProvider);
    final userId = auth.user?.usrId ?? await SharedPreferenceHelper.getUserId();
    if (userId == null) return;
    await getPanels(userId: userId.toString());
  }

  void pausePolling() => _setState(state.copyWith(isPollingPaused: true));

  void resumePolling() => _setState(state.copyWith(isPollingPaused: false));

  void reset() {
    _syncInFlight = null;
    _setState(const PanelsState());
  }

  Future<void> getPanels({required String userId}) async {
    final hasCachedData = await _emitCachedData();
    if (!hasCachedData) {
      _setState(state.copyWith(isLoading: true, clearError: true));
    }

    try {
      await _syncPendingOnce(userId);
      final response = await _repo.getPanels(userId);
      if (response.status) {
        await _cachePanels(response.panelsData);
        await _emitCachedData(fromServer: true);
      } else if (!hasCachedData) {
        _setState(
          state.copyWith(
            isLoading: false,
            errorMessage: 'No internet and no data available.',
          ),
        );
      }
    } catch (_) {
      if (!hasCachedData) {
        final fallback = await _emitCachedData();
        if (!fallback) {
          _setState(
            state.copyWith(
              isLoading: false,
              errorMessage: 'No internet and no data available.',
            ),
          );
        }
      }
    }
  }

  Future<bool> _emitCachedData({bool fromServer = false}) async {
    try {
      final cachedString = await SharedPreferenceHelper.getString(
        PanelCubit.CACHED_PANELS_KEY,
      );
      List<PanelData> cachedList = [];
      if (cachedString != null && cachedString.isNotEmpty) {
        final List<dynamic> jsonList = json.decode(cachedString);
        cachedList = jsonList.map((e) => PanelData.fromJson(e)).toList();
      }
      final pendingAdds = await _getPendingList(PanelCubit.PENDING_ADDS_KEY);
      final combined = [...pendingAdds, ...cachedList];
      _setState(
        state.copyWith(
          panels: combined,
          isLoading: false,
          fromServer: fromServer,
          clearError: true,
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

  Future<void> _syncPendingOnce(String userId) {
    return _syncInFlight ??= _syncAllPendingActions(
      userId,
    ).whenComplete(() => _syncInFlight = null);
  }

  Future<void> _syncAllPendingActions(String userId) async {
    final adds = await _getPendingList(PanelCubit.PENDING_ADDS_KEY);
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
    await _savePendingList(PanelCubit.PENDING_ADDS_KEY, remAdds);

    final dels = await _getPendingActions(PanelCubit.PENDING_DELETES_KEY);
    final remDels = <Map<String, dynamic>>[];
    for (final d in dels) {
      try {
        await _repo.deletePanel(userId, d['id']);
      } catch (_) {
        remDels.add(d);
      }
    }
    await _savePendingActions(PanelCubit.PENDING_DELETES_KEY, remDels);

    final upds = await _getPendingActions(PanelCubit.PENDING_UPDATES_KEY);
    final remUpds = <Map<String, dynamic>>[];
    for (final u in upds) {
      try {
        if (u['endpoint'] == 'updateAdminCode') {
          await _repo.updateAdminCode(userId, u['id'], u['adminCode']);
        } else {
          await _repo.updatePanelData(
            userId,
            u['id'],
            u['key'],
            u['value'],
          );
        }
      } catch (_) {
        remUpds.add(u);
      }
    }
    await _savePendingActions(PanelCubit.PENDING_UPDATES_KEY, remUpds);
  }

  Future<void> _cachePanels(List<PanelData> panels) async {
    await SharedPreferenceHelper.setString(
      PanelCubit.CACHED_PANELS_KEY,
      json.encode(panels.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<PanelData>> _getPendingList(String key) async {
    final str = await SharedPreferenceHelper.getString(key);
    return (str != null && str.isNotEmpty)
        ? (json.decode(str) as List).map((e) => PanelData.fromJson(e)).toList()
        : [];
  }

  Future<void> _savePendingList(String key, List<PanelData> list) async {
    await SharedPreferenceHelper.setString(
      key,
      json.encode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<Map<String, dynamic>>> _getPendingActions(String key) async {
    final str = await SharedPreferenceHelper.getString(key);
    return (str != null && str.isNotEmpty)
        ? List<Map<String, dynamic>>.from(json.decode(str))
        : [];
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
