import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:async';
import 'package:fog_gen_new/features/mqtt/repository/fourg_repository.dart';
import 'package:flutter/material.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';
import 'package:fog_gen_new/features/mqtt/services/fourg_mqtt_service.dart';
import 'package:fog_gen_new/features/mqtt/services/fourg_mqtt_parser.dart';
import 'package:fog_gen_new/features/mqtt/services/fourg_mqtt_commands.dart';
import 'package:fog_gen_new/core/repo/mqtt_repository.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/features/mqtt/screens/fourg_mqtt_settings_screen.dart';
import 'package:logger/logger.dart';
import 'package:toastification/toastification.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/control/control_layout.dart';
import 'package:fog_gen_new/features/mqtt/widgets/g4_dashboard_sections.dart';

class MqttControlScreen extends StatefulWidget {
  final String panelName;
  final String panelId;
  final String imei;
  final String passcode;
  final String siteName;
  final PanelData? panelData;

  const MqttControlScreen({
    super.key,
    required this.panelName,
    required this.panelId,
    required this.imei,
    required this.passcode,
    required this.siteName,
    this.panelData,
  });

  @override
  State<MqttControlScreen> createState() => _MqttControlScreenState();
}

class _MqttControlScreenState extends State<MqttControlScreen>
    with WidgetsBindingObserver {
  final _logger = Logger();
  Timer? dashboardTimer;
  Timer? _connectionTimeoutTimer;
  Timer? _refreshTimeoutTimer;
  Timer? _settingsLockTimer;
  Timer? _commandTimeoutTimer;
  Timer? _outputOffTimer;
  int? _pendingOffOutput;
  int? _lastSentOutput;
  bool _outputsSyncing = false;
  late FourGRepository fourGRepository;
  bool _isConnected = false;
  bool _isConnecting = true;
  bool _connectionFailed = false;
  bool _hasDashboardData = false;
  bool _isRefreshing = false;
  bool _cleanupDone = false;
  int _connectAttemptId = 0;
  // True from a successful handshake until the user disconnects or leaves —
  // i.e. while a dropped link should be recovered automatically.
  bool _wantConnected = false;
  bool _isRecovering = false;
  int _recoveryId = 0;
  // Shown as RECONNECTING (not DISCONNECTED) while the session is restored
  // in the background after minimising or a dropped link.
  bool _isReconnecting = false;
  bool _wasBackgrounded = false;
  DateTime? _backgroundedAt;
  Timer? _backgroundTimer;
  // Short app switches keep the link and only re-verify on return; longer
  // ones release it and reconnect from scratch.
  static const _backgroundGrace = Duration(seconds: 30);
  bool panicTriggered = false;
  String lastResponse = '';
  String? _lastSentCommand;
  StreamSubscription? mqttSub;
  StreamSubscription? _connectionStatusSub;
  late MqttRepository mqttRepository;
  String signalStatus = "NO SIGNAL";
  int signalValue = 0;
  int signalPercentage = 0;
  String mainsStatus = "MAINS ON";
  String systemStatus = "NORMAL";
  String batteryPercent = "100";

  List<String> zoneStatus = ["NORMAL", "NORMAL", "NORMAL", "NORMAL"];

  List<String> zoneNames = ["Zone 1", "Zone 2", "Zone 3", "Zone 4"];

  bool get _isCommunicatorOrDialer {
    final panelTypeUpper = widget.panelData?.panelType.toUpperCase() ?? "";
    final nameUpper = widget.panelName.toUpperCase();
    return panelTypeUpper == 'FIRE COMMUNICATOR' ||
        panelTypeUpper == 'FIRE DIALERS' ||
        nameUpper.contains('FIRE COMMUNICATOR') ||
        nameUpper.contains('FIRE DIALERS');
  }

  void _handleMqttResponse(String response) {
    try {
      _logger.d("FULL MQTT RESPONSE => $response");
      final parts = response.split('\$');
      _logger.d(
        "RAW RESPONSE TYPE => ${parts.length > 4 ? parts[4] : 'UNKNOWN'}",
      );

      if (parts.length > 4) {
        _logger.d("PACKET ID => ${parts[4]}");
      }
      for (int i = 0; i < parts.length; i++) {
        _logger.d("PART[$i] => ${parts[i]}");
      }

      _logger.d("PARSING RESPONSE => $parts");

      // Dashboard Response
      if (parts.length >= 6 &&
          parts[2] == "03" &&
          parts[3] == "01" &&
          parts[4] == "001") {
        String rawSignalBars = "0";
        String rawPowerStatus = "0";
        String rawBatteryStatus = "0";
        String rawPanicState = "0";
        String rawSecurityState = "5";

        String rawSignalPct = "0";

        // Check if status fields are concatenated in parts[5] (as documented)
        if (parts[5].length >= 8 && !parts[5].contains('\$')) {
          final statusStr = parts[5];
          rawSignalBars = statusStr.substring(0, 1);
          if (statusStr.length >= 4) {
            rawSignalPct = statusStr.substring(1, 4);
          }
          // networkMode is statusStr.substring(4, 5)
          // deviceMode is statusStr.substring(5, 6)
          rawPowerStatus = statusStr.substring(6, 7);
          rawBatteryStatus = statusStr.substring(7, 8);
          rawPanicState = statusStr.substring(8, 9);
          if (statusStr.length > 9) {
            rawSecurityState = statusStr.substring(9, 10);
          }
        } else {
          // Fallback to original dollar-separated parsing (based on document Section 2 indices)
          rawSignalBars = parts[5];
          rawSignalPct = parts.length > 6 ? parts[6] : "0";
          rawPowerStatus = parts.length > 9 ? parts[9] : "0";
          rawBatteryStatus = parts.length > 10 ? parts[10] : "0";
          rawPanicState = parts.length > 11 ? parts[11] : "0";
          rawSecurityState = parts.length > 12 ? parts[12] : "5";
        }

        signalValue = int.tryParse(rawSignalBars) ?? 0;
        signalPercentage = int.tryParse(rawSignalPct) ?? 0;

        _logger.d("SIGNAL BARS => $rawSignalBars");
        _logger.d("BATTERY STATUS => $rawBatteryStatus");
        _logger.d("POWER STATUS => $rawPowerStatus");
        _logger.d("PANIC STATE => $rawPanicState");
        _logger.d("SECURITY STATE => $rawSecurityState");

        _refreshTimeoutTimer?.cancel();

        setState(() {
          _hasDashboardData = true;
          _isConnected = true;
          _isConnecting = false;
          _isRefreshing = false;
          _connectionFailed = false;
          switch (signalValue.toString()) {
            case "0":
              signalStatus = "NO SIGNAL";
              break;
            case "1":
              signalStatus = "MARGINAL";
              break;
            case "2":
              signalStatus = "OK";
              break;
            case "3":
              signalStatus = "GOOD";
              break;
            case "4":
              signalStatus = "EXCELLENT";
              break;
            default:
              signalStatus = "NO SIGNAL";
          }

          final panelTypeUpper =
              widget.panelData?.panelType.toUpperCase() ?? "";
          final nameUpper = widget.panelName.toUpperCase();
          final isCommunicatorType =
              panelTypeUpper == 'FIRE COMMUNICATOR' ||
              panelTypeUpper == 'FIRE DIALERS' ||
              nameUpper.contains('FIRE COMMUNICATOR') ||
              nameUpper.contains('FIRE DIALERS');
          _logger.d(
            "DEBUG MAINS INVERSION: panelTypeUpper='$panelTypeUpper', panelName='$nameUpper', isCommunicatorType=$isCommunicatorType, rawPowerStatus='$rawPowerStatus'",
          );
          mainsStatus = isCommunicatorType
              ? (rawPowerStatus == "1" ? "MAINS ON" : "MAINS OFF")
              : (rawPowerStatus == "0" ? "MAINS ON" : "MAINS OFF");

          // Battery Status: 0 = Normal (100%), 1 = Low
          batteryPercent = rawBatteryStatus == "1" ? "Low" : "100";

          if (!panicTriggered) {
            if (rawPanicState == "1") {
              systemStatus = "PANIC";
            } else if (rawSecurityState == "4") {
              systemStatus = "ARMED";
            } else if (rawSecurityState == "5") {
              systemStatus = "DISARMED";
            } else {
              systemStatus = "NORMAL";
            }
          }

          // Zone Parsing: Find zone status entry (starts with D| or contains '|')
          String? zoneData;
          for (final part in parts) {
            if (part.startsWith('D|') || part.contains('|')) {
              zoneData = part;
              break;
            }
          }

          if (zoneData != null) {
            if (zoneData.startsWith('D|')) {
              zoneData = zoneData.substring(2);
            }
            final zones = zoneData.split(';');
            // Per protocol (Section 2): only the first 4 parsed pairs are
            // Input 1-4 — position determines the slot, not the name text
            // (a renamed input can contain any characters).
            for (int i = 0; i < zones.length && i < zoneStatus.length; i++) {
              final zone = zones[i].trim();
              if (zone.isEmpty) continue;
              _logger.d("APP Zone ${i + 1} <-- $zone");

              final zoneParts = zone.split('|');
              if (zoneParts.length >= 2) {
                final status = zoneParts[0] == "1" ? "FIRE" : "NORMAL";
                final rawName = zoneParts[1].trim();

                zoneStatus[i] = status;
                if (rawName.isNotEmpty) {
                  zoneNames[i] = rawName;
                }
              }
            }
          }
        });

        _logger.d("ZONE1 => ${zoneStatus[0]}");
        _logger.d("ZONE2 => ${zoneStatus[1]}");
        _logger.d("ZONE3 => ${zoneStatus[2]}");
        _logger.d("ZONE4 => ${zoneStatus[3]}");

        _logger.d(
          "UPDATED VALUES | signalStatus => $signalStatus | "
          "mainsStatus => $mainsStatus | systemStatus => $systemStatus | "
          "zone1 => ${zoneStatus[0]}",
        );
      }

      // ARM RESPONSE
      if (response.contains(r'$04$01$001$04')) {
        setState(() {
          systemStatus = "ARMED";
        });
      }
      _logger.d("CONTROL RESPONSE => $response");

      // DISARM RESPONSE
      if (response.contains(r'$04$01$001$05')) {
        setState(() {
          systemStatus = "DISARMED";
        });
      }
      _logger.d("CONTROL RESPONSE => $response");

      // Dashboard command acknowledgment (write ack, error frame, or a
      // read-shaped confirmation from some firmware)
      final ackParts = response.trim().split('\$');
      final isOtherOutputAck =
          ackParts.length > 5 &&
          ackParts[4] == "012" &&
          ackParts[5].replaceAll('*ED', '') != "08$_lastSentOutput";
      if (_lastSentCommand != null && !isOtherOutputAck) {
        final result = FourGMqttParser.parseCommandResult(
          response,
          widget.imei,
        );
        if (result != null) _onCommandResult(result);
      }
    } catch (e) {
      _logger.e("PARSE ERROR => $e");
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    mqttRepository = MqttRepository();

    fourGRepository = FourGRepository(FourGMqttService(mqttRepository));

    mqttSub = mqttRepository.messageStream.listen((message) {
      _logger.d("MQTT SCREEN RESPONSE: $message");

      setState(() {
        lastResponse = message;
      });
      _handleMqttResponse(message);
    });

    // Catches a mid-session broker drop, not just a timed-out request —
    // including the OS cutting the socket while the app is minimised.
    _connectionStatusSub = mqttRepository.connectionStatusStream.listen((
      connected,
    ) {
      if (connected ||
          !mounted ||
          !_wantConnected ||
          _isConnecting ||
          _isRecovering) {
        return;
      }
      if (_wasBackgrounded) {
        // The resume handler recovers it — the OS usually blocks network
        // until then anyway.
        setState(() {
          _isConnected = false;
          _isReconnecting = true;
          _isRefreshing = false;
        });
        return;
      }
      _recoverSession(forceReconnect: true);
    });

    _connectPanel();
  }

  Future<void> _sendDisconnectAndCleanup() async {
    if (_cleanupDone) return;
    _cleanupDone = true;
    // Don't leave a pulsed output stuck ON when disconnecting mid-pulse.
    _flushPendingOutputOff();
    dashboardTimer?.cancel();
    _connectionTimeoutTimer?.cancel();
    final attemptId = _connectAttemptId;
    await fourGRepository.disconnectPanel(
      imei: widget.imei,
      passcode: widget.passcode,
    );
    await Future.delayed(const Duration(milliseconds: 500));
    // A reconnect started meanwhile (e.g. app resumed) owns the link now.
    if (attemptId != _connectAttemptId) return;
    mqttRepository.disconnect();
  }

  void _showConfirmationDialog({
    required String title,
    required String message,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: context.tokens.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.bold,
              fontSize: 16.sp,
              color: context.tokens.ink,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 14.sp,
              color: context.tokens.muted,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                "CANCEL",
                style: TextStyle(
                  color: context.tokens.muted,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Montserrat',
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                onConfirm();
              },
              child: Text(
                "YES, PROCEED",
                style: TextStyle(
                  color: context.tokens.ink,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Montserrat',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showExitConfirmationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: context.tokens.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            "Exit Device Control?",
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.bold,
              fontSize: 16.sp,
              color: context.tokens.ink,
            ),
          ),
          content: Text(
            "Going back will disconnect your active session with the device. Are you sure you want to exit?",
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 14.sp,
              color: context.tokens.muted,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                "CANCEL",
                style: TextStyle(
                  color: context.tokens.muted,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Montserrat',
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, "disconnected");
              },
              child: Text(
                "YES, EXIT",
                style: TextStyle(
                  color: context.tokens.danger,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Montserrat',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _connectPanel() async {
    _connectionTimeoutTimer?.cancel();
    final int attemptId = ++_connectAttemptId;
    _cleanupDone = false;
    setState(() {
      _isConnecting = true;
      _isConnected = false;
      _connectionFailed = false;
      _hasDashboardData = false;
      _isRefreshing = false;
      _isReconnecting = false;
    });

    // Kept as a fallback safety net beyond the service's own ~20s handshake
    // timeout (fourg_mqtt_service.dart), so it never preempts a real result.
    _connectionTimeoutTimer = Timer(const Duration(seconds: 25), () {
      if (mounted && attemptId == _connectAttemptId && !_hasDashboardData) {
        setState(() {
          _isConnecting = false;
          _connectionFailed = true;
          _isConnected = false;
          _hasDashboardData = false;
        });
        _sendDisconnectAndCleanup();
        _showFeedback("Connection timeout");
      }
    });

    try {
      final success = await fourGRepository.connectPanel(
        imei: widget.imei,
        passcode: widget.passcode,
      );

      if (success && mounted && attemptId == _connectAttemptId) {
        _wantConnected = true;
        setState(() {
          _isConnected = true;
          _isConnecting = false;
        });

        await Future.delayed(const Duration(seconds: 1));

        if (mounted && _isConnected && attemptId == _connectAttemptId) {
          await _syncOutputs();
        }

        //--------- Polling -----------------------------------
        // dashboardTimer?.cancel();
        // dashboardTimer = Timer.periodic(
        //   const Duration(seconds: 5),
        //   (_) async {
        //     if (_isConnected) {
        //       await fourGRepository.readDashboard(
        //         imei: widget.imei,
        //         passcode: widget.passcode,
        //       );
        //     }
        //   },
        // );
      }
    } catch (e) {
      if (mounted && attemptId == _connectAttemptId) {
        _connectionTimeoutTimer?.cancel();
        setState(() {
          _isConnected = false;
          _isConnecting = false;
          _connectionFailed = true;
          _hasDashboardData = false;
        });
        _sendDisconnectAndCleanup();

        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains("socketexception") ||
            errorStr.contains("failed host lookup") ||
            errorStr.contains("connection error") ||
            errorStr.contains("network")) {
          _showFeedback(
            "Network error: Please check your internet connection.",
          );
        } else if (errorStr.contains("password") ||
            errorStr.contains("handshake failed")) {
          _showFeedback(
            "Connection failed: Invalid device password or handshake failed.",
          );
        } else {
          _showFeedback("Connection error: $e");
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_wasBackgrounded) return;
      _wasBackgrounded = true;
      _backgroundedAt = DateTime.now();
      _abandonInFlightConnect();
      _backgroundTimer?.cancel();
      _backgroundTimer = Timer(_backgroundGrace, _releaseForBackground);
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      _backgroundTimer?.cancel();
      final away = DateTime.now().difference(_backgroundedAt!);
      // The OS may have frozen the app before the timer fired, so judge by
      // elapsed time too — never trust a link that sat idle past the grace.
      // A connect abandoned on the way out also left the link state
      // unknown, so start that one over from scratch as well.
      _recoverSession(
        forceReconnect: away >= _backgroundGrace || _isReconnecting,
      );
    }
  }

  /// A connect/reconnect still running when the app is minimised would keep
  /// trying while the OS blocks the network, fail, and greet the user with
  /// "Device Disconnected" on return — while also blocking resume from
  /// starting a fresh one. Cancel it here; resume starts over.
  void _abandonInFlightConnect() {
    if (!_isRecovering && !_isConnecting) return;
    _logger.i("Minimised mid-connect — abandoning attempt, resume retries");
    _recoveryId++; // stops the running _recoverSession at its next step
    _connectAttemptId++; // its in-flight handshake result is ignored
    _isRecovering = false;
    _connectionTimeoutTimer?.cancel();
    // A first connect the user started counts as wanting a session too.
    _wantConnected = true;
    setState(() {
      _isConnecting = false;
      _isConnected = false;
      _isRefreshing = false;
      _isReconnecting = true;
      _connectionFailed = false;
    });
  }

  /// Drops the link after the app has been in the background past the
  /// grace period. [_wantConnected] stays true so resume reconnects, and the
  /// last dashboard stays on screen marked RECONNECTING until it does.
  void _releaseForBackground() {
    if (!mounted || !_wasBackgrounded || !_wantConnected) return;
    _logger.i("Backgrounded past grace period — releasing MQTT link");
    _connectAttemptId++; // ignore any connect still in flight
    _connectionTimeoutTimer?.cancel();
    _refreshTimeoutTimer?.cancel();
    _commandTimeoutTimer?.cancel();
    _lastSentCommand = null;
    setState(() {
      _isConnected = false;
      _isConnecting = false;
      _isRefreshing = false;
      _isReconnecting = true;
      _connectionFailed = false;
    });
    _sendDisconnectAndCleanup();
  }

  /// Brings the session back after the app was minimised or the link
  /// dropped, without presenting it as a disconnect. A link that is still up
  /// is verified silently with a real round trip (the panel may have stopped
  /// answering); otherwise, or on [forceReconnect], it reconnects with a
  /// fresh handshake. Only a failed reconnect shows the disconnected state.
  Future<void> _recoverSession({bool forceReconnect = false}) async {
    if (!mounted || !_wantConnected || _isConnecting || _isRecovering) return;
    final recoveryId = ++_recoveryId;
    // False once _abandonInFlightConnect (or a newer recovery) took over.
    bool isCurrent() => recoveryId == _recoveryId;
    _isRecovering = true;
    try {
      if (!forceReconnect &&
          mqttRepository.isConnected &&
          await _panelResponds()) {
        if (mounted && isCurrent() && _isReconnecting) {
          setState(() => _isReconnecting = false);
        }
        return;
      }
      if (!mounted || !_wantConnected || !isCurrent()) return;

      setState(() {
        _isReconnecting = true;
        _isConnected = false;
        _isRefreshing = false;
        _connectionFailed = false;
      });

      // Network is often not up yet in the first moment after the OS
      // unfreezes the app, so allow one retry before giving up.
      var ok = await _reconnectSilently();
      if (!ok && mounted && _wantConnected && isCurrent()) {
        await Future.delayed(const Duration(seconds: 2));
        if (isCurrent()) ok = await _reconnectSilently();
      }

      // Abandoned while minimised — resume owns the session now.
      if (!isCurrent()) return;

      if (!mounted || !_wantConnected) {
        // Screen closed mid-reconnect — don't leave the new link open.
        if (ok) mqttRepository.disconnect();
        return;
      }

      if (ok) {
        setState(() {
          _isReconnecting = false;
          _isConnected = true;
          _connectionFailed = false;
        });
      } else {
        setState(() {
          _isReconnecting = false;
          _isConnected = false;
          _hasDashboardData = false;
          _connectionFailed = true;
        });
        _sendDisconnectAndCleanup();
        _showFeedback("Reconnect failed: device not reachable");
      }
    } finally {
      if (isCurrent()) _isRecovering = false;
    }
  }

  /// Reconnect + handshake + dashboard read, without touching the on-screen
  /// state the way [_connectPanel] does. True once the panel has answered.
  Future<bool> _reconnectSilently() async {
    final attemptId = ++_connectAttemptId;
    _cleanupDone = false;
    _connectionTimeoutTimer?.cancel();
    try {
      final connected = await fourGRepository.connectPanel(
        imei: widget.imei,
        passcode: widget.passcode,
      );
      if (!connected || attemptId != _connectAttemptId) return false;

      await Future.delayed(const Duration(seconds: 1));
      final summary = await fourGRepository.readDashboardInputSummary(
        imei: widget.imei,
        passcode: widget.passcode,
      );
      return summary != null && attemptId == _connectAttemptId;
    } catch (e) {
      _logger.w("SILENT RECONNECT FAILED => $e");
      return false;
    }
  }

  bool _checkConnected() {
    if (_isConnected) return true;
    _showFeedback(
      _isReconnecting
          ? "Reconnecting to device, please wait..."
          : "Device not connected",
    );
    return false;
  }

  /// Re-sends the connect packet (the panel session may have lapsed while
  /// idle) and waits for a dashboard reply. The reply also reaches
  /// [_handleMqttResponse], which refreshes the screen.
  Future<bool> _panelResponds() async {
    try {
      fourGRepository.sendSilentConnectPing(
        imei: widget.imei,
        passcode: widget.passcode,
      );
      await Future.delayed(const Duration(seconds: 1));
      final summary = await fourGRepository.readDashboardInputSummary(
        imei: widget.imei,
        passcode: widget.passcode,
      );
      return summary != null;
    } catch (e) {
      _logger.e("RESUME CHECK ERROR => $e");
      return false;
    }
  }

  String _commandLabel(String command) {
    switch (command) {
      case "TRIGGER FOGGER":
        return "trigger fogger";
      case "ALARM_RESET":
        return "alarm reset";
      default:
        return "silence sounder";
    }
  }

  /// Sends a packet-001 dashboard command and tracks it until the panel
  /// answers (see [_onCommandResult]) or 10 s pass with no answer.
  Future<void> _sendDashboardCommand(
    String command,
    Future<bool> Function() send,
  ) async {
    _lastSentCommand = command;
    _commandTimeoutTimer?.cancel();
    _commandTimeoutTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted || _lastSentCommand != command) return;
      _lastSentCommand = null;
      _showFeedback(
        "Device not responding - ${_commandLabel(command)} timeout",
      );
    });

    bool sent;
    try {
      sent = await send();
    } catch (e) {
      _logger.e("COMMAND PUBLISH ERROR => $e");
      sent = false;
    }
    if (!sent && _lastSentCommand == command) {
      _commandTimeoutTimer?.cancel();
      _lastSentCommand = null;
      _showFeedback("Failed to send ${_commandLabel(command)} command");
    }
  }

  /// Enables any disabled Output 1-3 on the panel; the dashboard read this
  /// does also refreshes the screen through the message listener.
  Future<void> _syncOutputs() async {
    setState(() => _outputsSyncing = true);
    try {
      final enabled = await fourGRepository.ensureOutputsEnabled(
        imei: widget.imei,
        passcode: widget.passcode,
      );
      if (enabled.isNotEmpty && mounted && _isConnected) {
        _showFeedback(
          "Enabled ${enabled.map((o) => 'Output $o').join(', ')} successfully",
        );
        await fourGRepository.readDashboard(
          imei: widget.imei,
          passcode: widget.passcode,
        );
      }
    } catch (e) {
      _logger.e("OUTPUT SYNC ERROR => $e");
    } finally {
      if (mounted) setState(() => _outputsSyncing = false);
    }
  }

  /// Switches [output] ON as [command], then back OFF after
  /// [FourGMqttCommands.outputPulseDuration]. Only the ON write is tracked
  /// for feedback; the OFF write is fire-and-forget.
  Future<void> _pulseOutput(String command, int output) async {
    if (_outputsSyncing) {
      _showFeedback("Preparing outputs, please try again in a moment");
      return;
    }

    // A previous pulse still holding its output ON gets switched OFF now.
    _flushPendingOutputOff();

    _lastSentOutput = output;
    await _sendDashboardCommand(command, () async {
      final sent = await fourGRepository.setOutput(
        imei: widget.imei,
        passcode: widget.passcode,
        output: output,
        on: true,
      );
      if (sent) {
        _pendingOffOutput = output;
        _outputOffTimer = Timer(
          FourGMqttCommands.outputPulseDuration,
          _flushPendingOutputOff,
        );
      }
      return sent;
    });
  }

  void _flushPendingOutputOff() {
    _outputOffTimer?.cancel();
    _outputOffTimer = null;
    final output = _pendingOffOutput;
    if (output == null) return;
    _pendingOffOutput = null;
    fourGRepository
        .setOutput(
          imei: widget.imei,
          passcode: widget.passcode,
          output: output,
          on: false,
        )
        .catchError((e) {
          _logger.e("OUTPUT $output OFF ERROR => $e");
          return false;
        });
    // Queued behind the OFF, so it shows the output's final state.
    if (!_cleanupDone) {
      fourGRepository
          .readDashboard(imei: widget.imei, passcode: widget.passcode)
          .catchError((e) => _logger.e("POST-OFF READ ERROR => $e"));
    }
  }

  void _onCommandResult(FourGCommandResult result) {
    final command = _lastSentCommand;
    if (command == null) return;
    _lastSentCommand = null;
    _commandTimeoutTimer?.cancel();

    if (!result.isSuccess) {
      final reason = result.failureReason;
      switch (command) {
        case "SOUNDER_OFF":
          _showFeedback("Failed to silence sounder: $reason");
          break;
        case "ALARM_RESET":
          _showFeedback("Failed to reset alarm: $reason");
          break;
        case "TRIGGER FOGGER":
          _showFeedback("Failed to trigger fogger: $reason");
          break;
      }
      return;
    }

    switch (command) {
      case "SOUNDER_OFF":
        _showFeedback("Sounder Silenced successfully");
        break;
      case "ALARM_RESET":
        // Let the follow-up dashboard read drive systemStatus again.
        setState(() => panicTriggered = false);
        _showFeedback("Alarm Reset successfully");
        break;
      case "TRIGGER FOGGER":
        _showFeedback("Fogger active");
        break;
    }
  }

  Future<void> _onRefresh() async {
    if (!_isConnected || _isRefreshing) return;

    setState(() => _isRefreshing = true);

    _refreshTimeoutTimer?.cancel();
    _refreshTimeoutTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _isRefreshing) {
        // Drop stale data too, else the chain below falls into the old
        // dashboard branch instead of the disconnected one.
        setState(() {
          _isRefreshing = false;
          _hasDashboardData = false;
          _isConnected = false;
          _connectionFailed = true;
        });
        _showFeedback("Device not responding");
      }
    });

    try {
      await fourGRepository.readDashboard(
        imei: widget.imei,
        passcode: widget.passcode,
      );
    } catch (e) {
      _refreshTimeoutTimer?.cancel();
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _hasDashboardData = false;
          _isConnected = false;
          _connectionFailed = true;
        });
        _showFeedback("Failed to refresh");
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wantConnected = false;
    _backgroundTimer?.cancel();
    dashboardTimer?.cancel();
    _connectionTimeoutTimer?.cancel();
    _refreshTimeoutTimer?.cancel();
    _settingsLockTimer?.cancel();
    _commandTimeoutTimer?.cancel();
    mqttSub?.cancel();
    _connectionStatusSub?.cancel();
    _sendDisconnectAndCleanup();
    super.dispose();
  }

  void _showFeedback(String message) {
    if (!mounted) return;

    ToastificationType toastType = ToastificationType.info;
    String toastTitle = "Info";
    // Filled toasts look the same in light and dark mode.
    Color toastColor = AppPalette.ink;
    IconData toastIcon = Icons.info_outline;

    final lowerMsg = message.toLowerCase();
    if (lowerMsg.contains("success") ||
        lowerMsg.contains("verified") ||
        lowerMsg.contains("saved")) {
      toastType = ToastificationType.success;
      toastTitle = "Success";
      toastColor = AppPalette.success;
      toastIcon = Icons.check_circle_outline;
    } else if (lowerMsg.contains("failed") ||
        lowerMsg.contains("timeout") ||
        lowerMsg.contains("error") ||
        lowerMsg.contains("not connected")) {
      toastType = ToastificationType.error;
      toastTitle = "Error";
      toastColor = AppPalette.danger;
      toastIcon = Icons.error_outline;
    } else if (lowerMsg.contains("disconnect")) {
      toastType = ToastificationType.info;
      toastTitle = "Disconnected";
      toastColor = AppPalette.inkSoft;
      toastIcon = Icons.link_off;
    } else if (lowerMsg.contains("reset")) {
      toastType = ToastificationType.success;
      toastTitle = "Reset Command";
      toastColor = AppPalette.success;
      toastIcon = Icons.refresh;
    } else if (lowerMsg.contains("fogger") || lowerMsg.contains("panic")) {
      toastType = ToastificationType.warning;
      toastTitle = "Trigger Fogger";
      toastColor = AppPalette.danger;
      toastIcon = Icons.warning_amber_outlined;
    } else if (lowerMsg.contains("sounder off") ||
        lowerMsg.contains("silence")) {
      toastType = ToastificationType.info;
      toastTitle = "Sounder Silenced";
      toastColor = AppPalette.warning;
      toastIcon = Icons.volume_off;
    }

    toastification.show(
      context: context,
      type: toastType,
      style: ToastificationStyle.fillColored,
      alignment: Alignment.bottomCenter,
      title: Text(
        toastTitle,
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.bold,
          fontSize: 14.sp,
          color: Colors.white,
        ),
      ),
      description: Text(
        message,
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w500,
          fontSize: 12.sp,
          color: Colors.white,
        ),
      ),
      autoCloseDuration: const Duration(seconds: 3),
      showProgressBar: false,
      primaryColor: toastColor,
      foregroundColor: Colors.white,
      icon: Icon(toastIcon, color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isConnected) {
          _showExitConfirmationDialog();
        } else {
          Navigator.pop(context, "disconnected");
        }
      },
      child: Scaffold(
        backgroundColor: context.tokens.page,
        appBar: CustomAppBar(
          pageName: "Dashboard",
          isFilter: false,
          isDash: false,
          onBack: () {
            if (_isConnected) {
              _showExitConfirmationDialog();
            } else {
              Navigator.pop(context, "disconnected");
            }
          },
          extraActions: _isConnected
              ? [
                  IconButton(
                    icon: _isRefreshing
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.tokens.ink,
                            ),
                          )
                        : Icon(
                            Icons.refresh_rounded,
                            color: context.tokens.ink,
                          ),
                    color: context.tokens.ink,
                    onPressed: _isRefreshing ? null : _onRefresh,
                  ),
                ]
              : null,
        ),
        // UI-2.4 layout, same as the SR1 dashboard: header, STATUS /
        // INPUTS / OUTPUTS, then LOGS · SETTINGS. Buttons send the same
        // MQTT commands as before.
        body: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            ControlHeader(
              siteName: widget.siteName,
              panelName: widget.panelName,
              link: _link,
              onConnectToggle: _onConnectToggle,
              onSounderOff: _isCommunicatorOrDialer ? null : _onSounderOff,
            ),
            if (_isRefreshing)
              const ControlLoading(message: 'Refreshing dashboard…')
            else if (_hasDashboardData) ...[
              ControlSection(
                title: 'Status',
                padding: const EdgeInsets.all(12),
                child: G4StatusTiles(
                  signalStatus: signalStatus,
                  signalValue: signalValue,
                  signalPercentage: signalPercentage,
                  mainsOn: mainsStatus == "MAINS ON",
                ),
              ),
              ControlSection(
                title: 'Inputs',
                child: G4ZoneGrid(names: zoneNames, statuses: zoneStatus),
              ),
              if (!_isCommunicatorOrDialer)
                ControlSection(
                  title: 'Outputs',
                  child: G4OutputButtons(
                    onAlarmReset: _onAlarmReset,
                    onTriggerFogger: _onTriggerFogger,
                  ),
                ),
            ] else if (!_connectionFailed)
              ControlLoading(
                message: _isConnected
                    ? 'Fetching data from device…'
                    : 'Connecting to device…',
              )
            else
              const ControlOffline(
                title: 'Device disconnected',
                message: 'Unable to establish connection with the device.',
              ),
            ControlFooter(onLogs: _openLogs, onSettings: _openSettings),
          ],
        ),
      ),
    );
  }

  ControlLink get _link {
    if (_isReconnecting) return ControlLink.reconnecting;
    if (_isConnecting) return ControlLink.connecting;
    if (_isConnected) return ControlLink.connected;
    return ControlLink.disconnected;
  }

  void _onAlarmReset() {
    if (!_checkConnected()) return;
    _showConfirmationDialog(
      title: "Alarm Reset",
      message: "Are you sure you want to reset the alarm?",
      onConfirm: () async {
        await _pulseOutput("ALARM_RESET", 2);
      },
    );
  }

  void _onTriggerFogger() {
    if (!_checkConnected()) return;
    _showConfirmationDialog(
      title: "Trigger Fogger",
      message:
          "WARNING: This will trigger the fogger on the device. Are you sure you want to proceed?",
      onConfirm: () async {
        await _pulseOutput("TRIGGER FOGGER", 1);
      },
    );
  }

  void _onSounderOff() {
    if (!_checkConnected()) return;
    _showConfirmationDialog(
      title: "Silence Sounder",
      message: "Are you sure you want to silence the sounder?",
      onConfirm: () async {
        await _pulseOutput("SOUNDER_OFF", 3);
      },
    );
  }

  Future<void> _onConnectToggle() async {
    if (_isConnected) {
      _showConfirmationDialog(
        title: "Disconnect Device",
        message: "Are you sure you want to disconnect from this device?",
        onConfirm: () async {
          _connectAttemptId++;
          _wantConnected = false;
          await _sendDisconnectAndCleanup();
          if (!mounted) return;
          setState(() {
            _isConnected = false;
            _isConnecting = false;
            _connectionFailed = true;
            _hasDashboardData = false;
          });
          _showFeedback("Device Disconnected");
        },
      );
    } else {
      _connectPanel();
    }
  }

  void _openLogs() {
    if (!_checkConnected()) return;
    final PanelData logsPanelData =
        widget.panelData ??
        PanelData(
          pnlId: int.tryParse(widget.panelId) ?? 0,
          usrId: "",
          appType: "",
          pnlAccNo: widget.panelId,
          panelName: widget.panelName,
          panelType: "",
          siteName: widget.siteName,
          siteAddress: "",
          pnlMac: "",
          pnlVer: "",
          pnlLineNo: "",
          pnlRcvrNo: "",
          ipAdd: "",
          portNo: "",
          staticIp: "",
          staticPort: "",
          pass: widget.passcode,
          adminCode: "",
          cOn: "",
          usr1: "",
          usr2: "",
          usr3: "",
          usr4: "",
          panelSimNumber: "",
          adminMobileNumber: "",
          mobileNumberSubId: "",
          mobileNumber1: "",
          mobileNumber2: "",
          mobileNumber3: "",
          mobileNumber4: "",
          mobileNumber5: "",
          mobileNumber6: "",
          mobileNumber7: "",
          mobileNumber8: "",
          mobileNumber9: "",
          mobileNumber10: "",
          isIpPanel: false,
          panelImei: widget.imei,
          isIpGsmPanel: false,
        );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LogsScreen(panelData: logsPanelData),
      ),
    );
  }

  Future<void> _openSettings() async {
    final isGuest = widget.panelData?.shareStatus.toLowerCase() == 'accepted';
    if (isGuest) {
      toastification.show(
        context: context,
        type: ToastificationType.warning,
        style: ToastificationStyle.fillColored,
        alignment: Alignment.bottomCenter,
        title: Text(
          'Permission Denied',
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.bold,
            fontSize: 14.sp,
            color: Colors.white,
          ),
        ),
        description: Text(
          'You do not have permission to view device settings. Please contact the owner/admin.',
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12.sp,
            color: Colors.white,
          ),
        ),
        autoCloseDuration: const Duration(seconds: 4),
      );
      return;
    }

    if (!_checkConnected()) return;
    final PanelData settingsPanelData =
        widget.panelData ??
        PanelData(
          pnlId: int.tryParse(widget.panelId) ?? 0,
          usrId: "",
          appType: "",
          pnlAccNo: widget.panelId,
          panelName: widget.panelName,
          panelType: "",
          siteName: widget.siteName,
          siteAddress: "",
          pnlMac: "",
          pnlVer: "",
          pnlLineNo: "",
          pnlRcvrNo: "",
          ipAdd: "",
          portNo: "",
          staticIp: "",
          staticPort: "",
          pass: widget.passcode,
          adminCode: "",
          cOn: "",
          usr1: "",
          usr2: "",
          usr3: "",
          usr4: "",
          panelSimNumber: "",
          adminMobileNumber: "",
          mobileNumberSubId: "",
          mobileNumber1: "",
          mobileNumber2: "",
          mobileNumber3: "",
          mobileNumber4: "",
          mobileNumber5: "",
          mobileNumber6: "",
          mobileNumber7: "",
          mobileNumber8: "",
          mobileNumber9: "",
          mobileNumber10: "",
          isIpPanel: false,
          panelImei: widget.imei,
          isIpGsmPanel: false,
        );

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FourGMqttSettingsScreen(
          panelData: settingsPanelData,
          fourGRepository: fourGRepository,
        ),
      ),
    );

    // Settings (e.g. renaming a zone/input) writes changes
    // straight to the panel, so pull fresh dashboard data
    // on return instead of leaving stale values on screen.
    if (mounted && _isConnected) {
      _onRefresh();
    }
  }
}
