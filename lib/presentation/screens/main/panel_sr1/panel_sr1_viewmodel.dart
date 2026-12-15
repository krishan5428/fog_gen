import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/core/utils/packets.dart';
import 'package:logger/logger.dart';

import '../../../../core/responses/socket_repository.dart';

enum PanelSR1ViewEvent {
  none,
  showAdminStatusUpdatedToast,
  showInputStatusUpdatedToast,
  showCommandFailedToast,
  showFoggerPulseSuccessToast,
  showFoggerTriggerSuccessToast,
  showSounderOffSuccessToast,
  showSounderToggleSuccessToast,
  showZoneToggleSuccessToast,
  showDateTimeSyncSuccessToast,
  showConnectionLostWarning,
  showFoggerArmedToast,
  showFoggerDisarmedToast,
  showExhaustFanOnToast,
  showExhaustFanOffToast,
  showOutputStatusUpdatedToast,
  showInputPulseSuccessToast,
  showAlarmResetSuccessToast,
  showFoggerNotActiveToast,
  showConnectionTimeout,
}

@immutable
class PanelSR1State {
  const PanelSR1State({
    this.isPanelStatusLoading = true,
    this.isZoneStatusLoading = true,
    this.isConnectionHealthy = true,
    this.isSystemErrorDetected = false,
    this.date = '--/--/----',
    this.time = '--:--:--',
    this.isAm = true,
    this.adminStatus = 'DISARMED',
    this.userStatus = 'DISARMED',
    this.outputSounderStatus = 'OFF',
    this.outputAuto1Status = 'OFF',
    this.outputAuto2Status = 'OFF',
    this.outputAuto3Status = 'OFF',
    this.inputStatuses = const [
      'UNKNOWN',
      'UNKNOWN',
      'UNKNOWN',
      'UNKNOWN',
      'UNKNOWN',
    ],
    this.isMainsOk = false,
    this.isFireFaultDetected = false,
    this.signalStrengthLevel = 0,
    this.event = PanelSR1ViewEvent.none,
    this.eventData,
    this.eventSeq = 0,
  });

  final bool isPanelStatusLoading;
  final bool isZoneStatusLoading;
  final bool isConnectionHealthy;
  final bool isSystemErrorDetected;
  final String date;
  final String time;
  final bool isAm;
  final String adminStatus;
  final String userStatus;
  final String outputSounderStatus;
  final String outputAuto1Status;
  final String outputAuto2Status;
  final String outputAuto3Status;
  final List<String> inputStatuses;
  final bool isMainsOk;
  final bool isFireFaultDetected;
  final int signalStrengthLevel;
  final PanelSR1ViewEvent event;
  final Map<String, dynamic>? eventData;
  final int eventSeq;

  PanelSR1State copyWith({
    bool? isPanelStatusLoading,
    bool? isZoneStatusLoading,
    bool? isConnectionHealthy,
    bool? isSystemErrorDetected,
    String? date,
    String? time,
    bool? isAm,
    String? adminStatus,
    String? userStatus,
    String? outputSounderStatus,
    String? outputAuto1Status,
    String? outputAuto2Status,
    String? outputAuto3Status,
    List<String>? inputStatuses,
    bool? isMainsOk,
    bool? isFireFaultDetected,
    int? signalStrengthLevel,
    PanelSR1ViewEvent? event,
    Map<String, dynamic>? eventData,
    bool clearEventData = false,
    int? eventSeq,
  }) {
    return PanelSR1State(
      isPanelStatusLoading: isPanelStatusLoading ?? this.isPanelStatusLoading,
      isZoneStatusLoading: isZoneStatusLoading ?? this.isZoneStatusLoading,
      isConnectionHealthy: isConnectionHealthy ?? this.isConnectionHealthy,
      isSystemErrorDetected:
          isSystemErrorDetected ?? this.isSystemErrorDetected,
      date: date ?? this.date,
      time: time ?? this.time,
      isAm: isAm ?? this.isAm,
      adminStatus: adminStatus ?? this.adminStatus,
      userStatus: userStatus ?? this.userStatus,
      outputSounderStatus: outputSounderStatus ?? this.outputSounderStatus,
      outputAuto1Status: outputAuto1Status ?? this.outputAuto1Status,
      outputAuto2Status: outputAuto2Status ?? this.outputAuto2Status,
      outputAuto3Status: outputAuto3Status ?? this.outputAuto3Status,
      inputStatuses: inputStatuses ?? this.inputStatuses,
      isMainsOk: isMainsOk ?? this.isMainsOk,
      isFireFaultDetected: isFireFaultDetected ?? this.isFireFaultDetected,
      signalStrengthLevel: signalStrengthLevel ?? this.signalStrengthLevel,
      event: event ?? this.event,
      eventData: clearEventData ? null : (eventData ?? this.eventData),
      eventSeq: eventSeq ?? this.eventSeq,
    );
  }
}

class PanelSR1Notifier extends Notifier<PanelSR1State> {
  PanelSR1Notifier(this.socketRepository);

  final SocketRepository socketRepository;
  final log = Logger();

  // WATCHDOG: timestamp of last valid response received from panel
  DateTime _lastResponseTime = DateTime.now();

  Timer? _clockTimer;
  Timer? _fastPollingTimer;
  Timer? _normalPollingTimer;
  DateTime? _currentPanelTime;

  bool _isDisposed = false;
  bool _isFastPolling = false;
  bool _isNormalPolling = false;

  @override
  PanelSR1State build() {
    _isDisposed = false;
    _isFastPolling = false;
    _isNormalPolling = false;
    _lastResponseTime = DateTime.now();
    _currentPanelTime = null;

    ref.onDispose(() {
      log.d("Disposing PanelSR1Notifier and stopping all timers.");
      _isDisposed = true;
      _clockTimer?.cancel();
      _fastPollingTimer?.cancel();
      _normalPollingTimer?.cancel();
    });

    unawaited(Future.microtask(_requestInitialData));
    return const PanelSR1State();
  }

  bool get _isAlive => !_isDisposed && ref.mounted;

  void _setEvent(PanelSR1ViewEvent event, {Map<String, dynamic>? data}) {
    if (!_isAlive) return;
    state = state.copyWith(
      event: event,
      eventData: data,
      clearEventData: data == null,
      eventSeq: state.eventSeq + 1,
    );
  }

  void resetEvent() {
    if (!_isAlive) return;
    state = state.copyWith(event: PanelSR1ViewEvent.none, clearEventData: true);
  }

  Future<void> _requestInitialData() async {
    if (!_isAlive) return;
    log.d("Requesting initial panel data");
    if (!state.isPanelStatusLoading || !state.isZoneStatusLoading) {
      state = state.copyWith(
        isPanelStatusLoading: true,
        isZoneStatusLoading: true,
      );
    }

    try {
      // 1. Get User Status (009)
      final userStatusResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["009"]),
        isPriority: true,
      );
      if (!_isAlive) return;
      _processReadResponse(userStatusResponse);
      state = state.copyWith(isPanelStatusLoading: false);

      // 2. Get Input Status (008)
      final inputResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["008"]),
        isPriority: true,
      );
      if (!_isAlive) return;
      _processReadResponse(inputResponse);
      state = state.copyWith(isZoneStatusLoading: false);

      // 3. Get Outputs (007)
      final outputResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["007"]),
      );
      if (!_isAlive) return;
      _processReadResponse(outputResponse);

      // 4. Get Time (011)
      final timeResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["011"]),
      );
      if (!_isAlive) return;
      _processReadResponse(timeResponse);

      // 5. Get Signal (020)
      final signalResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["020"]),
      );
      if (!_isAlive) return;
      _processReadResponse(signalResponse);

      _startStatusPolling();
    } catch (e) {
      if (_isAlive) {
        log.e("Failed to get initial panel data: $e");
        state = state.copyWith(
          isPanelStatusLoading: false,
          isZoneStatusLoading: false,
          isConnectionHealthy: false,
        );
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    }
  }

  Future<void> _requestFastPollUpdate() async {
    if (!_isAlive || _isFastPolling) return;
    _isFastPolling = true;

    try {
      final inputResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["008"]),
        isPriority: true,
      );
      if (!_isAlive) return;
      _processReadResponse(inputResponse);
    } catch (e) {
      if (_isAlive) {
        log.w("Fast poll (zone) failed: $e");
      }
    } finally {
      _isFastPolling = false;
    }
  }

  Future<void> _requestNormalPollUpdate() async {
    if (!_isAlive || _isNormalPolling) return;
    _isNormalPolling = true;

    try {
      final userStatusResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["009"]),
      );
      if (!_isAlive) return;
      _processReadResponse(userStatusResponse);

      final outputResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["007"]),
      );
      if (!_isAlive) return;
      _processReadResponse(outputResponse);

      final signalResponse = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["020"]),
      );
      if (!_isAlive) return;
      _processReadResponse(signalResponse);

      if (!state.isConnectionHealthy) {
        state = state.copyWith(isConnectionHealthy: true);
        log.i("Connection restored (detected in normal poll)");
      }
    } catch (e) {
      if (_isAlive) {
        log.w("Normal poll failed: $e");
        state = state.copyWith(isConnectionHealthy: false);
      }
    } finally {
      _isNormalPolling = false;
    }
  }

  void _startStatusPolling() {
    log.i("STARTED STATUS POLLING");
    _fastPollingTimer?.cancel();
    _normalPollingTimer?.cancel();

    // Fast Polling (2s) for Zones
    _fastPollingTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!_isAlive) {
        timer.cancel();
        return;
      }
      _requestFastPollUpdate();
    });

    // Normal Polling (5s) for System Status
    _normalPollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!_isAlive) {
        timer.cancel();
        return;
      }

      final timeSinceLastResponse = DateTime.now().difference(
        _lastResponseTime,
      );

      // Watchdog Check (60 seconds timeout)
      if (timeSinceLastResponse.inSeconds > 60) {
        log.e("CRITICAL: No data received for > 60s. Triggering timeout.");
        timer.cancel();
        _fastPollingTimer?.cancel();
        _setEvent(PanelSR1ViewEvent.showConnectionTimeout);
        return;
      }

      if (_isNormalPolling) return; // Skip if busy

      _requestNormalPollUpdate();
    });
  }

  @visibleForTesting
  void processReadResponseForTesting(String data) {
    _processReadResponse(data);
  }

  void _processReadResponse(String data) {
    if (!_isAlive) return;

    // Classify by the reply's packet id ("S*<id>#...*E"), not by whether the
    // text contains it anywhere: an 008 reply with mains code 9 ("…009") or
    // an 011 time of 10:09 ("100915…") also contains "009" and used to be
    // parsed as the user-status reply.
    final packetId = data.startsWith("S*") && data.length >= 5
        ? data.substring(2, 5)
        : "";
    const knownIds = {"007", "008", "009", "011", "020"};
    final isValidPacket = data.endsWith("*E") && knownIds.contains(packetId);

    if (isValidPacket) {
      _lastResponseTime = DateTime.now(); // Reset Watchdog
      if (!state.isConnectionHealthy) {
        state = state.copyWith(isConnectionHealthy: true);
      }
    } else {
      // Ignore random noise or partial packets
      return;
    }

    try {
      if (packetId == "009") {
        final splitData = Packets.splitPacket(data);
        if (splitData.isNotEmpty) _updateUserStatus(splitData[0].split(''));
      } else if (packetId == "007") {
        final splitData = Packets.splitOutputPacket(data);
        if (splitData.isNotEmpty) _updateOutputStatus(splitData);
      } else if (packetId == "011") {
        final splitData = Packets.splitOutputPacket(data);
        if (splitData.isNotEmpty) _extractDateAndTime(splitData.join());
      } else if (packetId == "008") {
        final splitData = Packets.splitPacket(data);
        if (splitData.isNotEmpty && splitData[0].length >= 4) {
          final statusString = splitData[0];
          final nextInputs = List<String>.from(state.inputStatuses);
          nextInputs[0] = _getInputStatusDesc(statusString[0]);
          nextInputs[1] = _getInputStatusDesc(statusString[1]);
          nextInputs[2] = _getInputStatusDesc(statusString[2]);
          nextInputs[3] = _getInputStatusDesc(statusString[3]);

          bool nextSysError = state.isSystemErrorDetected;
          if (statusString.length >= 5) {
            nextSysError = statusString[4] != '0';
          }

          bool nextMainsOk = state.isMainsOk;
          if (statusString.length >= 6) {
            nextMainsOk = statusString[5] == '1' || statusString[5] == '9';
          }

          state = state.copyWith(
            inputStatuses: nextInputs,
            isSystemErrorDetected: nextSysError,
            isMainsOk: nextMainsOk,
          );
        }
      } else if (packetId == "020") {
        final splitData = Packets.splitPacket(data);
        if (splitData.isNotEmpty && splitData[0].length == 1) {
          final level = int.tryParse(splitData[0]) ?? 0;
          state = state.copyWith(signalStrengthLevel: level.clamp(0, 4));
        }
      }
    } catch (e) {
      log.e("Error parsing read response: $e");
    }
  }

  Future<void> sendAutomationToggleCommand(int autoNumber, bool turnOn) async {
    try {
      final command = turnOn ? "1" : "0";
      log.i(
        "[Automation] Sending command → autoNumber=$autoNumber, command=$command",
      );

      final packet = Packets.getPacket(
        isReadPacket: false,
        args: ["007", "00$autoNumber", command],
      );

      final response = await socketRepository.sendPacketSR1(
        packet,
        isPriority: true,
      );

      if (!_isAlive) return;

      if (response.contains("S*007#")) {
        log.i("[Automation] ACK received.");

        if (autoNumber == 1) {
          state = state.copyWith(outputAuto1Status: turnOn ? "ON" : "OFF");
          _setEvent(
            turnOn
                ? PanelSR1ViewEvent.showFoggerArmedToast
                : PanelSR1ViewEvent.showFoggerDisarmedToast,
          );
        } else if (autoNumber == 3) {
          state = state.copyWith(outputAuto3Status: turnOn ? "ON" : "OFF");
          _setEvent(
            turnOn
                ? PanelSR1ViewEvent.showExhaustFanOnToast
                : PanelSR1ViewEvent.showExhaustFanOffToast,
          );
        }

        await Future.delayed(const Duration(milliseconds: 250));
        if (!_isAlive) return;

        await refreshOutputStatus();
        if (autoNumber == 1) await refreshInputStatus();
      } else {
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      log.e("[Automation] Exception: $e");
      if (_isAlive) _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
    }
  }

  Future<void> sendAutomationPulseCommand(int autoNumber) async {
    try {
      if (autoNumber == 2 && state.outputAuto1Status != "ON") {
        log.w("Blocked Fogger Trigger: System not ARMED.");
        _setEvent(PanelSR1ViewEvent.showFoggerNotActiveToast);
        return;
      }

      const command = "3"; // Pulse
      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(
          isReadPacket: false,
          args: ["007", "00$autoNumber", command],
        ),
        isPriority: true,
      );
      if (!_isAlive) return;

      if (response.contains("S*007#")) {
        if (autoNumber == 1) {
          _setEvent(PanelSR1ViewEvent.showFoggerPulseSuccessToast);
        } else if (autoNumber == 2) {
          _setEvent(PanelSR1ViewEvent.showFoggerTriggerSuccessToast);
          await sendSounderOnCommand();
        } else {
          _setEvent(PanelSR1ViewEvent.showOutputStatusUpdatedToast);
        }

        await Future.delayed(const Duration(milliseconds: 250));
        if (!_isAlive) return;
        await refreshOutputStatus();
      } else {
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      log.e("Failed to send automation pulse: $e");
      if (_isAlive) _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
    }
  }

  Future<void> sendInputPulseCommand(int inputNumber) async {
    try {
      if (inputNumber == 1 && state.outputAuto1Status != "ON") {
        _setEvent(PanelSR1ViewEvent.showFoggerNotActiveToast);
        return;
      }

      const command = "3";
      final packetIndex = (inputNumber - 1).toString().padLeft(3, '0');

      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(
          isReadPacket: false,
          args: ["008", packetIndex, command],
        ),
        isPriority: true,
      );
      if (!_isAlive) return;

      if (response.contains("S*008#")) {
        _setEvent(
          PanelSR1ViewEvent.showInputPulseSuccessToast,
          data: {'inputNumber': inputNumber},
        );

        await Future.delayed(const Duration(milliseconds: 250));
        if (!_isAlive) return;
        await refreshInputStatus();
      } else {
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      log.e("Failed to send input pulse: $e");
      if (_isAlive) _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
    }
  }

  Future<void> sendSounderOffAckCommand() async {
    try {
      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: false, args: ["007", "000", "2"]),
        isPriority: true,
      );
      if (!_isAlive) return;

      if (response.contains("S*007#")) {
        state = state.copyWith(outputSounderStatus: "ACK");
        _setEvent(PanelSR1ViewEvent.showSounderOffSuccessToast);

        await Future.delayed(const Duration(milliseconds: 250));
        if (!_isAlive) return;
        await refreshOutputStatus();
      } else {
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      if (_isAlive) _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
    }
  }

  Future<void> sendSounderOnCommand() async {
    try {
      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: false, args: ["007", "000", "1"]),
        isPriority: true,
      );
      if (!_isAlive) return;

      if (response.contains("S*007#")) {
        state = state.copyWith(outputSounderStatus: "ON");
        _setEvent(PanelSR1ViewEvent.showSounderToggleSuccessToast);

        await Future.delayed(const Duration(milliseconds: 250));
        if (!_isAlive) return;
        await refreshOutputStatus();
      } else {
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      if (_isAlive) _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
    }
  }

  Future<void> sendAlarmResetCommand() async {
    try {
      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: false, args: ["007", "000", "4"]),
        isPriority: true,
      );
      if (!_isAlive) return;

      if (response.contains("S*007#")) {
        state = state.copyWith(outputSounderStatus: "OFF");
        _setEvent(PanelSR1ViewEvent.showAlarmResetSuccessToast);

        await Future.delayed(const Duration(milliseconds: 250));
        if (!_isAlive) return;
        await refreshOutputStatus();
      } else {
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      if (_isAlive) _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
    }
  }

  Future<void> refreshOutputStatus() async {
    try {
      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["007"]),
      );
      if (_isAlive) _processReadResponse(response);
    } catch (e) {
      log.e("Failed to refresh output status: $e");
    }
  }

  Future<void> refreshInputStatus() async {
    try {
      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(isReadPacket: true, args: ["008"]),
        isPriority: true,
      );
      if (_isAlive) _processReadResponse(response);
    } catch (e) {
      log.e("Failed to refresh input status: $e");
    }
  }

  Future<void> syncDateTime() async {
    final now = DateTime.now();
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    final second = now.second.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    final month = now.month.toString().padLeft(2, '0');
    final year = now.year.toString();

    final formattedDateTime = "$hour$minute$second$day$month$year";

    try {
      final response = await socketRepository.sendPacketSR1(
        Packets.getPacket(
          isReadPacket: false,
          args: ["011", formattedDateTime],
        ),
      );
      if (!_isAlive) return;

      if (response.contains("S*011#0*E")) {
        _currentPanelTime = now;
        _startClock();
        _setEvent(PanelSR1ViewEvent.showDateTimeSyncSuccessToast);
      } else {
        _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
      }
    } catch (e) {
      if (_isAlive) _setEvent(PanelSR1ViewEvent.showCommandFailedToast);
    }
  }

  String _getInputStatusDesc(String ch) {
    switch (ch) {
      case '0':
        return "NORMAL";
      case '1':
        return "ARM ALERT";
      case '2':
        return "AUTOMATION ALERT";
      case '3':
        return "DISARM ALERT";
      case '4':
        return "LONG OPEN";
      case '5':
        return "OUT OF SCHEDULE";
      case '6':
        return "NOT APPLICABLE";
      case '7':
        return "HOOTER ACK";
      case '8':
        return "IDLE";
      case '9':
        return "DISABLE";
      default:
        return "UNKNOWN";
    }
  }

  void _updateOutputStatus(List<String> strings) {
    if (strings.isEmpty || strings.length < 4) return;

    String sounder = state.outputSounderStatus;
    if (strings[0].length > 1) {
      final sounderState = strings[0][1];
      if (sounderState == '1') {
        sounder = "ON";
      } else if (sounderState == '2') {
        sounder = "ACK";
      } else {
        sounder = "OFF";
      }
    }

    state = state.copyWith(
      outputSounderStatus: sounder,
      outputAuto1Status: (strings[1].length > 1 && strings[1][1] == '0')
          ? "OFF"
          : "ON",
      outputAuto2Status: (strings[2].length > 1 && strings[2][1] == '0')
          ? "OFF"
          : "ON",
      outputAuto3Status: (strings[3].length > 1 && strings[3][1] == '0')
          ? "OFF"
          : "ON",
    );
  }

  void _updateUserStatus(List<String> chars) {
    if (chars.length >= 2) {
      state = state.copyWith(
        adminStatus: (chars[0] == '0') ? "ARMED" : "DISARMED",
        userStatus: (chars[1] == '0') ? "ARMED" : "DISARMED",
      );
    }
  }

  void _extractDateAndTime(String timestamp) {
    if (timestamp.length < 14) return;
    try {
      final hour = int.parse(timestamp.substring(0, 2));
      final minute = int.parse(timestamp.substring(2, 4));
      final second = int.parse(timestamp.substring(4, 6));
      final day = int.parse(timestamp.substring(6, 8));
      final month = int.parse(timestamp.substring(8, 10));
      final year = int.parse(timestamp.substring(10, 14));
      _currentPanelTime = DateTime(year, month, day, hour, minute, second);
      _startClock();
    } catch (e) {
      log.w("Error parsing date/time: $e");
    }
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isAlive) {
        timer.cancel();
        return;
      }

      if (_currentPanelTime == null) {
        _currentPanelTime = DateTime.now();
      } else {
        _currentPanelTime = _currentPanelTime!.add(const Duration(seconds: 1));
      }

      final dt = _currentPanelTime!;
      state = state.copyWith(
        date:
            "${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year}",
        time: panelClockTime(dt),
        isAm: dt.hour < 12,
      );
    });
  }
}

/// 12-hour clock text, e.g. 05:51:16 for 17:51:16; the AM / PM marker
/// next to it shows which half of the day.
String panelClockTime(DateTime dt) {
  final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(h12)}:${two(dt.minute)}:${two(dt.second)}';
}

final panelSR1Provider = NotifierProvider.autoDispose
    .family<PanelSR1Notifier, PanelSR1State, SocketRepository>(
      PanelSR1Notifier.new,
    );
