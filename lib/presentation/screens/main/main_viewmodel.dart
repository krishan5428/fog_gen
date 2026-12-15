import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';
import 'package:logger/logger.dart';

import '../../../core/data/pojo/panel_data.dart';
import '../../../core/responses/socket_repository.dart';
import '../../../core/utils/application_class.dart';
import '../../../core/utils/packets.dart';

enum MainViewEvent {
  none,
  showAlreadyConnectedDialog,
  showDisconnectedToast,
  showNoSiteSelectedToast,
  showConnectionFailedToast,
  showInactivityWarningDialog,
  dismissInactivityDialog,
  showSounderOffSuccessToast,
  showCommandFailedToast,
}

@immutable
class MainState {
  const MainState({
    required this.panel,
    this.isForceCooldownActive = false,
    this.isConnected = false,
    this.isConnecting = false,
    this.isInitializing = false,
    this.isUserEvent = false,
    this.event = MainViewEvent.none,
    this.eventSeq = 0,
    this.activeSocketRepository,
  });

  final PanelData panel;
  final bool isForceCooldownActive;
  final bool isConnected;
  final bool isConnecting;
  final bool isInitializing;
  final bool isUserEvent;
  final MainViewEvent event;
  final int eventSeq;
  final SocketRepository? activeSocketRepository;

  MainState copyWith({
    bool? isForceCooldownActive,
    bool? isConnected,
    bool? isConnecting,
    bool? isInitializing,
    bool? isUserEvent,
    MainViewEvent? event,
    int? eventSeq,
    SocketRepository? activeSocketRepository,
    bool clearActiveSocketRepository = false,
  }) {
    return MainState(
      panel: panel,
      isForceCooldownActive:
          isForceCooldownActive ?? this.isForceCooldownActive,
      isConnected: isConnected ?? this.isConnected,
      isConnecting: isConnecting ?? this.isConnecting,
      isInitializing: isInitializing ?? this.isInitializing,
      isUserEvent: isUserEvent ?? this.isUserEvent,
      event: event ?? this.event,
      eventSeq: eventSeq ?? this.eventSeq,
      activeSocketRepository: clearActiveSocketRepository
          ? null
          : (activeSocketRepository ?? this.activeSocketRepository),
    );
  }
}

class MainNotifier extends Notifier<MainState> {
  MainNotifier(this.panel);

  final PanelData panel;
  final log = Logger();

  SocketRepository? _socketRepository;
  SocketRepository? get socketRepository => _socketRepository;

  Timer? _inactivityTimer;
  Timer? _autoDisconnectTimer;
  Timer? _initWatchdogTimer;
  DateTime? _connectionTime;
  ProviderSubscription<PanelSR1State>? _sr1InitSub;

  bool _showingInactivityDialog = false;
  bool _isAutoRetryingBusyState = false;
  bool _isDisposed = false;

  @override
  MainState build() {
    _isDisposed = false;
    _showingInactivityDialog = false;
    _isAutoRetryingBusyState = false;
    _connectionTime = null;
    loadPanelDetails();

    ref.onDispose(() {
      _isDisposed = true;
      _inactivityTimer?.cancel();
      _autoDisconnectTimer?.cancel();
      _initWatchdogTimer?.cancel();
      _sr1InitSub?.close();
      _sr1InitSub = null;
      _socketRepository?.stopAllActivity();
    });

    return MainState(panel: panel);
  }

  bool get _isAlive => !_isDisposed && ref.mounted;

  // ----------------------------------------------------------------------
  // FORCE DISCONNECT (Manual User Action)
  // ----------------------------------------------------------------------
  Future<void> forceDisconnectAndAllowReconnect() async {
    log.w("Force disconnect initiated. Cooling down for 5 seconds.");
    if (!_isAlive) return;

    state = state.copyWith(isForceCooldownActive: true);

    // Perform a full disconnect
    await disconnect();

    // Wait extra time for hardware to clear socket
    await Future.delayed(const Duration(seconds: 5));

    if (!_isAlive) return;
    state = state.copyWith(isForceCooldownActive: false);

    log.i("Force disconnect cooldown complete. Connect allowed.");
  }

  // ----------------------------------------------------------------------
  // INACTIVITY LOGIC
  // ----------------------------------------------------------------------
  void onUserInteraction() {
    if (!state.isConnected) return;
    _restartInactivityTimer();
  }

  void startInactivityTimer() {
    if (!state.isConnected) return;
    _restartInactivityTimer();
  }

  void stopInactivityTimers() {
    _inactivityTimer?.cancel();
    _autoDisconnectTimer?.cancel();
    _showingInactivityDialog = false;
  }

  void _restartInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(
      const Duration(minutes: 3),
      () => _triggerInactivityDialog(),
    );
  }

  void _triggerInactivityDialog() {
    if (!_isAlive || !state.isConnected || _showingInactivityDialog) return;
    _showingInactivityDialog = true;
    _setEvent(MainViewEvent.showInactivityWarningDialog);

    _autoDisconnectTimer?.cancel();
    _autoDisconnectTimer = Timer(const Duration(minutes: 1), () {
      _showingInactivityDialog = false;
      disconnect();
    });
  }

  void stayConnected() {
    _showingInactivityDialog = false;
    _autoDisconnectTimer?.cancel();
    _restartInactivityTimer();
  }

  // ----------------------------------------------------------------------
  // COMMANDS
  // ----------------------------------------------------------------------
  Future<void> sendSounderOffAckCommand() async {
    final repo = _socketRepository;
    if (repo == null) return;
    log.i("[Sounder] Sending Sounder OFF / ACK command");
    try {
      final packet = Packets.getPacket(
        isReadPacket: false,
        args: ["007", "000", "2"],
      );

      final response = await repo.sendPacketSR1(packet, isPriority: true);

      if (!_isAlive) return;

      if (response.contains("S*007#")) {
        log.i("[Sounder] ACK received");
        _setEvent(MainViewEvent.showSounderOffSuccessToast);
      } else {
        log.e("[Sounder] Unexpected response → $response");
        _setEvent(MainViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      log.e("[Sounder] Exception: $e");
      if (_isAlive) _setEvent(MainViewEvent.showCommandFailedToast);
    }
  }

  // ----------------------------------------------------------------------
  // CONNECTION & RESPONSE HANDLING
  // ----------------------------------------------------------------------
  void _handleSR1Response(String result, String siteName) {
    // CASE 1: PANEL BUSY (#3#)
    if (result.contains("S*000#3#")) {
      log.w("SR1 Response: Panel is BUSY (#3#).");

      if (!_isAutoRetryingBusyState) {
        log.i("First BUSY response detected. Attempting AUTO-FIX...");
        _attemptAutoFixBusyState();
      } else {
        // We already tried to fix it, and it's still busy. Show dialog.
        log.e("Auto-Fix failed. Panel remains busy. Showing dialog.");
        _isAutoRetryingBusyState = false;
        if (_isAlive) {
          state = state.copyWith(isConnecting: false);
          _setEvent(MainViewEvent.showAlreadyConnectedDialog);
        }
      }
    }
    // CASE 2: SUCCESS (#1#)
    else if (result.startsWith("S*000#1")) {
      try {
        final parts = result.replaceAll(RegExp(r'S\*|\*E'), '').split('#');
        if (parts.length >= 7) {
          final macId = parts[2];
          final version = parts[5];
          final panelId = parts[6];

          final app = Application();
          app.macAddress = macId;
          app.firmware = version;
          app.panelId = panelId;
          log.i("SR1 Response: Handshake successful.");

          // Success! Reset the retry flag
          _isAutoRetryingBusyState = false;

          _connectionSuccess();
        } else {
          log.w("SR1 Response: Handshake format unexpected: $result");
          _connectionFailed();
        }
      } catch (e) {
        log.e("Failed to parse SR1 handshake: $e");
        _connectionFailed();
      }
    }
    // CASE 3: UNKNOWN
    else {
      log.w("SR1 Response: Unknown response: $result");
      _connectionFailed();
    }
  }

  /// Logic to automatically kick a ghost session
  Future<void> _attemptAutoFixBusyState() async {
    _isAutoRetryingBusyState = true;

    // 1. Send Disconnect Command silently
    try {
      final pwd = panel.pass.isNotEmpty ? panel.pass : "1234";
      final disconnectPacket = "S*$pwd#W#013*E";
      log.i("[AutoFix] Sending Kill Command: $disconnectPacket");

      await _socketRepository
          ?.sendPacketSR1(disconnectPacket, isPriority: true)
          .timeout(const Duration(seconds: 2), onTimeout: () => "");
    } catch (e) {
      log.w("[AutoFix] Error sending kill packet (expected): $e");
    }

    if (!_isAlive) return;

    // 2. Wait for Hardware to reset (3 seconds is standard for IoT chips)
    log.i("[AutoFix] Waiting 3s for hardware socket reset...");
    await Future.delayed(const Duration(seconds: 3));

    if (!_isAlive) return;

    // 3. Close local socket to be sure
    _socketRepository?.stopAllActivity();

    // 4. Retry Connection
    log.i("[AutoFix] Retrying connection now...");
    state = state.copyWith(isConnecting: false);
    await connect();
  }

  void loadPanelDetails() {
    final app = Application();
    app.mIPAddress = panel.ipAdd;
    app.mPortNumber = int.tryParse(panel.portNo) ?? 0;
    app.mStaticIPAddress = panel.staticIp;
    app.mStaticPortNumber = int.tryParse(panel.staticPort) ?? 0;
    app.mPassword = panel.pass;
  }

  void _connectionSuccess() {
    if (!_isAlive) return;
    final repo = _socketRepository;
    state = state.copyWith(
      isConnected: true,
      isInitializing: true,
      activeSocketRepository: repo,
    );

    startInactivityTimer();
    if (repo != null) {
      _startInitializationCheck(repo);
    }
  }

  /// Closes the panel link. [notify] shows the "Disconnected" toast; it is
  /// off when the app closes the link itself on the way to another screen
  /// (panel settings), where the user did not disconnect.
  Future<void> disconnect({bool notify = true}) async {
    log.i("User/System initiated disconnect.");
    final repo = _socketRepository;

    if (state.isConnected && repo != null) {
      try {
        final pwd = panel.pass.isNotEmpty ? panel.pass : "1234";
        final disconnectPacket = "S*$pwd#W#013*E";

        log.i("Sending Disconnect Packet: $disconnectPacket");

        final response = await repo
            .sendPacketSR1(disconnectPacket, isPriority: true)
            .timeout(const Duration(seconds: 2), onTimeout: () => "TIMEOUT");

        if (response.contains("S*013#0")) {
          log.i("✅ Disconnect confirmed by panel.");
        }
      } catch (e) {
        log.w("Disconnect warning: $e");
      }
    }

    // Always clean up local socket
    repo?.stopAllActivity();

    if (!_isAlive) return;
    if (notify) _setEvent(MainViewEvent.showDisconnectedToast);
    resetState();
  }

  // ----------------------------------------------------------------------
  // INITIALIZATION CHECKERS
  // ----------------------------------------------------------------------
  void _startInitializationCheck(SocketRepository repo) {
    _sr1InitSub?.close();
    _initWatchdogTimer?.cancel();

    _sr1InitSub = ref.listen<PanelSR1State>(panelSR1Provider(repo), (
      prev,
      next,
    ) {
      if (!_isAlive || !state.isInitializing) return;
      if (!next.isPanelStatusLoading && !next.isZoneStatusLoading) {
        log.i("SR1 Panel initialization complete.");
        unawaited(_completeInitialization());
      }
    }, fireImmediately: true);

    // Watchdog for init
    _initWatchdogTimer = Timer(const Duration(seconds: 10), () {
      if (_isAlive && state.isInitializing) {
        log.w("Initialization timeout - forcing completion.");
        unawaited(_completeInitialization());
      }
    });
  }

  Future<void> _completeInitialization() async {
    if (!_isAlive || !state.isInitializing) return;
    _initWatchdogTimer?.cancel();

    // Ensure minimum 3s splash
    const minDisplayDuration = Duration(seconds: 3);
    final timeSinceConnection = _connectionTime != null
        ? DateTime.now().difference(_connectionTime!)
        : minDisplayDuration;

    if (timeSinceConnection < minDisplayDuration) {
      await Future.delayed(minDisplayDuration - timeSinceConnection);
    }

    if (!_isAlive) return;

    state = state.copyWith(isInitializing: false);
  }

  void _connectionFailed() {
    unawaited(disconnect());
    // Only show toast if we aren't in the middle of an auto-retry
    if (!_isAutoRetryingBusyState) {
      _setEvent(MainViewEvent.showConnectionFailedToast);
    }
  }

  Future<void> connect() async {
    if (!_isAlive || state.isConnecting) return;

    state = state.copyWith(isConnecting: true);

    try {
      loadPanelDetails();

      // Fresh Socket Repo for new attempt
      final repo = ref.read(socketRepoFactoryProvider)();
      _socketRepository = repo;

      final response = await repo.sendPacketSR1(Packets.connectPacket());
      if (!_isAlive) return;

      _handleSR1Response(response, panel.siteName);
    } catch (e) {
      log.e("Connection failed: $e");
      if (!_isAlive) return;

      if (_isAutoRetryingBusyState) {
        _isAutoRetryingBusyState = false;
        _setEvent(MainViewEvent.showAlreadyConnectedDialog);
      } else {
        _setEvent(MainViewEvent.showConnectionFailedToast);
      }
    } finally {
      if (_isAlive && !_isAutoRetryingBusyState) {
        state = state.copyWith(isConnecting: false);
      }
    }
  }

  void resetState() {
    _connectionTime = null;
    _isAutoRetryingBusyState = false;
    _initWatchdogTimer?.cancel();
    _sr1InitSub?.close();
    _sr1InitSub = null;
    stopInactivityTimers();

    if (!_isAlive) return;
    state = state.copyWith(
      isConnected: false,
      isConnecting: false,
      isInitializing: false,
      isUserEvent: false,
      clearActiveSocketRepository: true,
    );
  }

  void _setEvent(MainViewEvent event) {
    if (!_isAlive) return;
    state = state.copyWith(event: event, eventSeq: state.eventSeq + 1);
  }

  void resetEvent() {
    if (!_isAlive) return;
    state = state.copyWith(event: MainViewEvent.none);
  }
}

final mainProvider = NotifierProvider.autoDispose
    .family<MainNotifier, MainState, PanelData>(MainNotifier.new);
