import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/core/repo/mqtt_repository.dart';
import 'package:fog_gen_new/features/mqtt/screens/mqtt_control_screen.dart';
import 'package:fog_gen_new/features/mqtt/services/fourg_mqtt_commands.dart';
import 'package:fog_gen_new/features/mqtt/services/fourg_mqtt_service.dart';
import 'package:fog_gen_new/presentation/screens/mqtt_panel_details.dart';
import 'package:toastification/toastification.dart';
import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/core/utils/packets.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/ok_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/dialog/progress_with_message.dart';
import 'package:fog_gen_new/presentation/screens/main/main_screen.dart';

import '../../core/data/pojo/panel_data.dart';
import '../../core/utils/application_class.dart';
import '../screens/panel_details/panel_details.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/core/utils/time_ago.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class PanelCard extends StatelessWidget {
  final PanelData panelData;

  /// Newest alert received on this phone for this panel, if any.
  final AlertItem? lastAlert;

  /// Clock for the "Last alert" time (tests pass a fixed one).
  final DateTime? now;

  const PanelCard({
    super.key,
    required this.panelData,
    this.lastAlert,
    this.now,
  });

  bool get isGsmDialerPanel {
    final name = panelData.panelName.trim().toUpperCase();
    return name == 'GALAXY GX GSMD DIALER' ||
        name == 'SEC GSMD 4G' ||
        name == 'SEC GSMD 4GC';
  }

  /// G4 (4GCOM) panels are identified by a non-empty IMEI and use MQTT.
  bool get _isFourG => panelData.panelImei.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasUnread = lastAlert != null && !lastAlert!.isRead;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        borderColor: hasUnread ? t.brand.withValues(alpha: 0.35) : t.border,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: hasUnread ? t.brandTint : t.surfaceMuted,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    _isFourG ? Icons.cell_tower_rounded : Icons.shield_outlined,
                    size: 21,
                    color: hasUnread ? t.brand : t.ink,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        panelData.siteName.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title.copyWith(
                          color: t.ink,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          StatusPill(
                            label: _isFourG ? '4G' : 'IP/GSM',
                            foreground: _isFourG ? t.info : t.muted,
                            background: _isFourG ? t.infoTint : t.surfaceMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              panelData.panelName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.small.copyWith(
                                color: t.muted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _isFourG
                          ? MqttPanelDetailsScreen(panelData: panelData)
                          : PanelDetailsScreen(panelData: panelData),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: t.ink,
                    backgroundColor: t.surfaceMuted,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'DETAILS',
                        style: AppText.caption.copyWith(
                          color: t.ink,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: t.muted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _LastAlertLine(alert: lastAlert, now: now),
            const SizedBox(height: AppSpacing.md),
            _buildButtons(context),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Same on every card: ALARM RESET | TRIGGER FOGGER, SOUNDER OFF | CONNECT.
  // CONNECT opens the control screen (IP/SR1) or the G4 dashboard (MQTT).
  // ---------------------------------------------------------------------------

  Widget _buildButtons(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                text: 'ALARM RESET',
                icon: Icons.restart_alt_rounded,
                onPressed: () => onAlarmReset(context),
                tone: _Tone.reset,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                text: 'TRIGGER FOGGER',
                icon: Icons.warning_amber_rounded,
                onPressed: () => onTriggerFogger(context),
                tone: _Tone.fog,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                text: 'SOUNDER OFF',
                icon: Icons.volume_off_rounded,
                onPressed: () => onSounderOff(context),
                tone: _Tone.sounder,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                text: 'CONNECT',
                icon: Icons.sensors_rounded,
                onPressed: () => _isFourG
                    ? _openFourGDashboard(context)
                    : onExtendedButtonClicked(context, panelData),
                tone: _Tone.connect,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openFourGDashboard(BuildContext context) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MqttControlScreen(
          panelName: panelData.panelName,
          siteName: panelData.siteName,
          panelId: panelData.pnlAccNo,
          imei: panelData.panelImei,
          passcode: panelData.pass,
          panelData: panelData,
        ),
      ),
    );
    if (result == "disconnected" && context.mounted) {
      toastification.show(
        context: context,
        type: ToastificationType.info,
        style: ToastificationStyle.fillColored,
        alignment: Alignment.bottomCenter,
        title: Text(
          "Disconnected",
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.bold,
            fontSize: 14.sp,
          ),
        ),
        description: Text(
          "Device Disconnected",
          style: TextStyle(fontFamily: 'Montserrat', fontSize: 12.sp),
        ),
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
        primaryColor: AppPalette.inkSoft, // same in both themes
        icon: const Icon(Icons.link_off, color: Colors.white),
      );
    }
  }

  // One-shot quick action over a short-lived MQTT link:
  // connect (8 s cap) → enable output if disabled (011, not a 001 dashboard
  // read, which the backend treats as an app login) → ON → 9 s → OFF →
  // wait for queue → disconnect. Unreachable → offer SMS fallback.
  Future<void> _sendCommandMqtt(BuildContext context, int outputNumber) async {
    final imei = panelData.panelImei.trim();
    if (!_busyImeis.add(imei)) {
      _showBottomToast(
        context: context,
        success: false,
        title: 'Please Wait',
        message: 'A command is already running on this device.',
      );
      return;
    }

    final mqttRepository = MqttRepository();
    final fourGService = FourGMqttService(mqttRepository);

    ProgressDialog.show(context, message: 'Connecting to device...');

    bool connected;
    try {
      connected = await fourGService
          .connectAndHandshake(imei: imei, passcode: panelData.pass)
          .timeout(const Duration(seconds: 8), onTimeout: () => false);
    } catch (_) {
      connected = false;
    }

    if (!connected) {
      // ignore: use_build_context_synchronously — dismiss() checks mounted itself and must run so the spinner never stays up
      ProgressDialog.dismiss(context);
      mqttRepository.disconnect();
      _busyImeis.remove(imei);
      if (!context.mounted) return;
      await _offerMqttSmsFallback(
        context: context,
        outputNumber: outputNumber,
        message:
            'We couldn’t reach the device over MQTT.\nWould you like to try sending the command by SMS instead?',
      );
      return;
    }

    try {
      await fourGService.ensureOutputsEnabled(
        imei: imei,
        passcode: panelData.pass,
        outputs: [_fourGOutputFor(outputNumber)],
        viaDashboard: false,
      );
    } catch (_) {}

    // ignore: use_build_context_synchronously — dismiss() checks mounted itself and must run so the spinner never stays up
    ProgressDialog.dismiss(context);

    // The user confirmed: the command goes out even if the card is gone;
    // context is only used for result toasts, which check mounted.
    unawaited(
      _fireControlCommand(
        // ignore: use_build_context_synchronously
        context: context,
        mqttRepository: mqttRepository,
        fourGService: fourGService,
        outputNumber: outputNumber,
      ),
    );
  }

  Future<void> _fireControlCommand({
    required BuildContext context,
    required MqttRepository mqttRepository,
    required FourGMqttService fourGService,
    required int outputNumber,
  }) async {
    final fourGOutput = _fourGOutputFor(outputNumber);
    final actionLabel = switch (outputNumber) {
      2 => 'Trigger Fogger',
      3 => 'Alarm Reset',
      _ => 'Sounder Off',
    };

    Future<bool> setOutput(bool on) => fourGService.setOutput(
      imei: panelData.panelImei,
      passcode: panelData.pass,
      output: fourGOutput,
      on: on,
    );

    bool success;
    try {
      success = await setOutput(true);
    } catch (_) {
      success = false;
    }

    if (context.mounted) {
      _showBottomToast(
        context: context,
        success: success,
        title: success ? 'Sent' : 'Send Failed',
        message: success
            ? '$actionLabel command sent to the device.'
            : '$actionLabel command could not be sent.',
      );
    }

    try {
      if (success) {
        await Future.delayed(FourGMqttCommands.outputPulseDuration);
        await setOutput(false);
      }
      await fourGService.idle;
    } catch (_) {
      // The ON result was already shown.
    } finally {
      mqttRepository.disconnect();
      _busyImeis.remove(panelData.panelImei.trim());
    }
  }

  static final Set<String> _busyImeis = {};

  /// Card buttons are numbered 2/3/4 (Trigger Fogger / Reset / Sounder Off); on a
  /// 4GCOM they drive Outputs 1/2/3.
  static int _fourGOutputFor(int outputNumber) => outputNumber - 1;

  void _showBottomToast({
    required BuildContext context,
    required bool success,
    required String title,
    required String message,
  }) {
    if (!context.mounted) return;
    toastification.show(
      context: context,
      type: success ? ToastificationType.success : ToastificationType.error,
      style: ToastificationStyle.fillColored,
      alignment: Alignment.bottomCenter,
      title: Text(
        title,
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.bold,
          fontSize: 14.sp,
        ),
      ),
      description: Text(
        message,
        style: TextStyle(fontFamily: 'Montserrat', fontSize: 12.sp),
      ),
      autoCloseDuration: const Duration(seconds: 3),
      showProgressBar: false,
      primaryColor: success ? AppPalette.success : AppPalette.danger,
      icon: Icon(
        success ? Icons.check_circle_outline : Icons.error_outline,
        color: Colors.white,
      ),
    );
  }

  Future<void> _offerMqttSmsFallback({
    required BuildContext context,
    required int outputNumber,
    required String message,
  }) async {
    if (panelData.panelSimNumber.trim().isEmpty) {
      showInfoDialog(
        context: context,
        message:
            'Unable to reach the device and no SMS number is configured for it.',
      );
      return;
    }
    final confirm = await showConfirmationDialog(
      context: context,
      title: 'Device Unreachable❗️',
      message: message,
    );
    if (confirm == true && context.mounted) {
      _sendCommandSMS(outputNumber, context);
    }
  }

  void onAlarmReset(BuildContext context) {
    final usesIpOrMqtt =
        _isFourG || panelData.isIpPanel || panelData.isIpGsmPanel;
    _sendOutputCommand(
      context: context,
      outputNumber: 3,
      title: "Confirm Alarm Reset",
      confirmationMessage: usesIpOrMqtt
          ? "Are you sure you want to reset the alarm?"
          : "Are you sure you want to SEND SMS to reset the alarm?",
    );
  }

  void onExtendedButtonClicked(BuildContext context, PanelData panelData) {
    // push (not replace): Home stays underneath, so back returns to it with
    // the same list and scroll position.
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => MainScreen(panelData: panelData)));
  }

  void onTriggerFogger(BuildContext context) {
    _sendOutputCommand(
      context: context,
      outputNumber: 2,
      title: "Confirm Trigger Fogger",
      confirmationMessage: "Are you sure you want to trigger the fogger?",
    );
  }

  void onSounderOff(BuildContext context) {
    final usesIpOrMqtt =
        _isFourG || panelData.isIpPanel || panelData.isIpGsmPanel;
    _sendOutputCommand(
      context: context,
      outputNumber: 4,
      title: "Confirm Sounder Off",
      confirmationMessage: usesIpOrMqtt
          ? "Are you sure you want to turn off the sounder?"
          : "Do you really want to SEND SMS to turn off the sounder?",
    );
  }

  Future<void> _sendOutputCommand({
    required BuildContext context,
    required int outputNumber,
    required String title,
    required String confirmationMessage,
  }) async {
    final socketRepository = SocketRepository();
    final confirm = await showConfirmationDialog(
      context: context,
      title: title,
      message: confirmationMessage,
    );

    if (!context.mounted) return;
    if (confirm != true) {
      ToastHelper.show(context, 'Cancelled!');
      return;
    }

    if (_isFourG) {
      await _sendCommandMqtt(context, outputNumber);
      return;
    }

    if (panelData.isIpPanel || panelData.isIpGsmPanel) {
      ProgressDialog.show(context);

      final _ = Application()
        ..mIPAddress = panelData.ipAdd
        ..mPortNumber = int.tryParse(panelData.portNo)
        ..mPassword = panelData.pass;

      final lastOutput = outputNumber - 1;

      try {
        final response = await socketRepository.sendPacketSR1(
          Packets.getPacket(
            isReadPacket: false,
            args: ["007", lastOutput.toString().padLeft(3, '0'), "3"],
          ),
        );

        // ignore: use_build_context_synchronously — dismiss() checks mounted itself and must run so the spinner never stays up
        ProgressDialog.dismiss(context);
        if (!context.mounted) return;

        if (response == "S*007#0*E") {
          ToastHelper.show(context, 'Successful');
        } else {
          await _handleFailedIPCommand(context, outputNumber);
        }
      } catch (e) {
        // ignore: use_build_context_synchronously — dismiss() checks mounted itself and must run so the spinner never stays up
        ProgressDialog.dismiss(context);
        if (!context.mounted) return;
        final errorText = e.toString().toLowerCase();
        final isConnectionFailed =
            errorText.contains('socketexception') ||
            errorText.contains('connection refused') ||
            errorText.contains('timed out') ||
            errorText.contains('did not respond') ||
            errorText.contains('failed');

        if (isConnectionFailed) {
          if (panelData.isIpGsmPanel) {
            final confirm = await showConfirmationDialog(
              context: context,
              title: 'Network Unavailable❗️',
              message:
                  'We couldn’t reach the device through IP.\n Would you like to try sending the command by SMS?',
            );
            if (confirm == true && context.mounted) {
              _sendCommandSMS(outputNumber, context);
            }
          } else {
            showInfoDialog(
              context: context,
              message:
                  'Unable to connect to the panel.\nPlease check the network connection and try again.',
            );
          }
        } else {
          ToastHelper.show(context, 'Unexpected error: $e');
        }
      }
    } else {
      _sendCommandSMS(outputNumber, context);
    }
  }

  Future<void> _handleFailedIPCommand(
    BuildContext context,
    int outputNumber,
  ) async {
    if (panelData.isIpGsmPanel) {
      final confirm = await showConfirmationDialog(
        context: context,
        message:
            'Unable to send IP Command!\nDo you want to send the SMS command instead?',
      );
      if (confirm == true && context.mounted) {
        _sendCommandSMS(outputNumber, context);
      }
    } else {
      showInfoDialog(
        context: context,
        message:
            'Panel seems to be offline.\nPlease check the connection and try again.',
      );
    }
  }

  void _sendCommandSMS(int outputNumber, BuildContext context) async {
    final sim = panelData.panelSimNumber;
    // G4 panels use their own passcode and Outputs 1/2/3.
    final pass = _isFourG ? panelData.pass : "1234";
    final output = _isFourG ? _fourGOutputFor(outputNumber) : outputNumber;
    final onMessage = "< $pass OUTPUT $output ON >";
    final offMessage = "< $pass OUTPUT $output OFF >";

    final messages = [onMessage, offMessage];

    final isSend = await ProgressDialogWithMessage.show(
      context,
      messages: messages,
      panelSimNumber: sim,
    );

    if (!context.mounted) return;
    if (isSend == true) {
      ToastHelper.show(context, 'Done');
    } else {
      ToastHelper.show(context, 'Cancelled!');
    }
  }

  void onArmButtonPressed(BuildContext context) async {
    final String simNumber = panelData.panelSimNumber;
    final String adminCode = panelData.adminCode;
    final String panelName = panelData.panelName.trim().toUpperCase();

    String message = panelName == "MULTICOM 4G DIALER"
        ? "< $adminCode ARM >"
        : "$adminCode FULL ARM END";

    final isSend = await ProgressDialogWithMessage.show(
      context,
      messages: [message],
      panelSimNumber: simNumber,
    );

    if (!context.mounted) return;
    if (isSend == true) {
      ToastHelper.show(context, 'Send!');
    } else {
      ToastHelper.show(context, 'Cancelled');
    }
  }

  void onDisarmButtonPressed(BuildContext context) async {
    final String simNumber = panelData.panelSimNumber;
    final String adminCode = panelData.adminCode;
    final String panelName = panelData.panelName.trim().toUpperCase();

    String message = panelName == "MULTICOM 4G DIALER"
        ? "< $adminCode DISARM >"
        : "$adminCode DISARM END";

    final isSend = await ProgressDialogWithMessage.show(
      context,
      messages: [message],
      panelSimNumber: simNumber,
    );

    if (!context.mounted) return;
    if (isSend == true) {
      ToastHelper.show(context, 'Send!');
    } else {
      ToastHelper.show(context, 'Cancelled');
    }
  }

  void onAlarmResetButtonPressed(BuildContext context) async {
    final String simNumber = panelData.panelSimNumber;
    final String adminCode = panelData.adminCode;
    final String panelName = panelData.panelName.trim().toUpperCase();

    String message = panelName == "MULTICOM 4G DIALER"
        ? "< $adminCode ALARM RESET >"
        : "$adminCode ALARM RESET END";

    final isSend = await ProgressDialogWithMessage.show(
      context,
      messages: [message],
      panelSimNumber: simNumber,
    );

    if (!context.mounted) return;
    if (isSend == true) {
      ToastHelper.show(context, 'Send!');
    } else {
      ToastHelper.show(context, 'Cancelled');
    }
  }

  void onPanicButtonPressed(BuildContext context) async {
    final String simNumber = panelData.panelSimNumber;
    final String adminCode = panelData.adminCode;
    final String message = "$adminCode PANIC 1 END";

    final isSend = await ProgressDialogWithMessage.show(
      context,
      messages: [message],
      panelSimNumber: simNumber,
    );

    if (!context.mounted) return;
    if (isSend == true) {
      ToastHelper.show(context, 'Send!');
    } else {
      ToastHelper.show(context, 'Cancelled');
    }
  }

  void onSounderButtonPressed(BuildContext context) async {
    final String simNumber = panelData.panelSimNumber;
    final String adminCode = panelData.adminCode;
    final String message = "$adminCode SOUNDER OFF END";

    final isSend = await ProgressDialogWithMessage.show(
      context,
      messages: [message],
      panelSimNumber: simNumber,
    );

    if (!context.mounted) return;
    if (isSend == true) {
      ToastHelper.show(context, 'Send!');
    } else {
      ToastHelper.show(context, 'Cancelled');
    }
  }
}

enum _Tone { reset, fog, sounder, connect }

/// "Last alert · 2 h ago · Fogger triggered" under the panel name; a small
/// brand dot while it's unread. "No alerts yet" when this phone has none.
class _LastAlertLine extends StatelessWidget {
  const _LastAlertLine({required this.alert, this.now});

  final AlertItem? alert;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final a = alert;
    final isUnread = a != null && !a.isRead;
    final what = a == null
        ? ''
        : (a.body.trim().isNotEmpty ? a.body.trim() : a.title.trim());

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isUnread ? t.brandTint : t.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: [
          if (a == null) ...[
            Icon(Icons.check_circle_outline_rounded, size: 14, color: t.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'No alerts yet',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(color: t.muted),
              ),
            ),
          ] else ...[
            if (isUnread) ...[
              Container(
                key: const ValueKey('unread-dot'),
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: t.brand,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ] else ...[
              Icon(Icons.notifications_none_rounded, size: 14, color: t.muted),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                'Last alert · ${timeAgo(a.time, now: now)}'
                '${what.isEmpty ? '' : ' · $what'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(
                  color: isUnread ? t.ink : t.muted,
                  fontWeight: isUnread ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Card action: crisp icon + label with flagship hierarchy.
/// TRIGGER FOGGER in brand crimson, CONNECT in primary ink, and secondary
/// resets/sounder in tonal muted surface.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.text,
    required this.icon,
    required this.onPressed,
    required this.tone,
  });

  final String text;
  final IconData icon;
  final VoidCallback onPressed;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (Color bg, Color fg) = switch (tone) {
      _Tone.fog => (t.brand, Colors.white),
      _Tone.connect => (t.ink, t.onInk),
      _Tone.reset || _Tone.sounder => (t.surfaceMuted, t.inkSoft),
    };

    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        minimumSize: const Size.fromHeight(44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
