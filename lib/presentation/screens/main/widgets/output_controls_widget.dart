import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';

import '../panel_sr1/panel_sr1_viewmodel.dart';

class OutputControlsWidget extends ConsumerWidget {
  const OutputControlsWidget({super.key});

  void _showConfirmationDialog({
    required BuildContext context,
    required String title,
    required String content,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
          elevation: 4,
          backgroundColor: context.tokens.surface,
          title: Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: context.tokens.ink,
            ),
          ),
          content: Text(
            content,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 14,
              color: context.tokens.inkSoft,
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(
                "Cancel",
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w600,
                  color: context.tokens.muted,
                ),
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: context.tokens.ink),
              child: const Text(
                "Confirm",
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                onConfirm();
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final socketRepo = ref.watch(currentSr1SocketProvider);
    final sr1State = ref.watch(panelSR1Provider(socketRepo));
    final notifier = ref.read(panelSR1Provider(socketRepo).notifier);

    const buttonTextStyle = TextStyle(
      fontFamily: 'Montserrat',
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      fontSize: 12,
    );
    final bool isSounderOn = sr1State.outputSounderStatus == "ON";
    final String sounderButtonText = isSounderOn ? "OFF SOUNDER" : "ON SOUNDER";

    final ButtonStyle sounderButtonStyle = ElevatedButton.styleFrom(
      backgroundColor: isSounderOn
          ? context.tokens.ink
          : context.tokens.inkSoft,
      foregroundColor: context.tokens.onInk,
      shape: const StadiumBorder(),
      textStyle: buttonTextStyle,
    );

    final ButtonStyle triggerButtonStyle = ElevatedButton.styleFrom(
      backgroundColor: context.tokens.warning,
      foregroundColor: context.tokens.onInk,
      shape: const StadiumBorder(),
      textStyle: buttonTextStyle,
    );

    final bool isFanOn = sr1State.outputAuto3Status == "ON";
    final String fanButtonText = isFanOn ? "OFF EXHAUST FAN" : "ON EXHAUST FAN";

    final ButtonStyle fanButtonStyle = ElevatedButton.styleFrom(
      backgroundColor: isFanOn ? context.tokens.muted : context.tokens.success,
      foregroundColor: context.tokens.onInk,
      shape: const StadiumBorder(),
      textStyle: buttonTextStyle,
    );

    // The card and "Outputs" title come from ControlSection (UI-2.4).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // First row
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                style: sounderButtonStyle,
                onPressed: () {
                  _showConfirmationDialog(
                    context: context,
                    title: isSounderOn
                        ? "Turn Sounder OFF?"
                        : "Turn Sounder ON?",
                    content:
                        "Are you sure you want to turn the sounder ${isSounderOn ? "OFF" : "ON"}?",
                    onConfirm: () {
                      HapticFeedback.lightImpact();
                      if (isSounderOn) {
                        notifier.sendSounderOffAckCommand();
                      } else {
                        notifier.sendSounderOnCommand();
                      }
                    },
                  );
                },
                child: Text(sounderButtonText),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                style: triggerButtonStyle,
                onPressed: () {
                  _showConfirmationDialog(
                    context: context,
                    title: "Trigger Fogger?",
                    content:
                        "Are you sure you want to trigger the fogger (pulse)?",
                    onConfirm: () {
                      HapticFeedback.lightImpact();
                      notifier.sendAutomationPulseCommand(2);
                    },
                  );
                },
                child: const Text(
                  "FOGGER TRIGGER",
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                style: fanButtonStyle,
                onPressed: () {
                  _showConfirmationDialog(
                    context: context,
                    title: isFanOn
                        ? "Turn Exhaust Fan OFF?"
                        : "Turn Exhaust Fan ON?",
                    content:
                        "Are you sure you want to turn the exhaust fan ${isFanOn ? "OFF" : "ON"}?",
                    onConfirm: () {
                      HapticFeedback.lightImpact();
                      notifier.sendAutomationToggleCommand(3, !isFanOn);
                    },
                  );
                },
                child: Text(
                  fanButtonText,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  _showConfirmationDialog(
                    context: context,
                    title: "Reset Alarms?",
                    content: "Are you sure you want to reset all alarms?",
                    onConfirm: () {
                      HapticFeedback.lightImpact();
                      notifier.sendAlarmResetCommand();
                    },
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tokens.success,
                  foregroundColor: context.tokens.onInk,
                  shape: const StadiumBorder(),
                  textStyle: buttonTextStyle,
                ),
                child: const Text('ALARM RESET'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
