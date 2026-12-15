import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_switch/flutter_switch.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';

class LayoutConfig {
  static const double spaceBetweenTimerAndDivider = 8.0;
  static const double spaceBetweenDividerAndContent = 12.0;
  static const double headerVerticalDividerHeight = 74.0;
  static const double actionButtonWidth = 180.0;
}

class PanelSR1Fragment extends ConsumerWidget {
  final bool isUserEvent;
  const PanelSR1Fragment({super.key, this.isUserEvent = false});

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
              color: context.tokens.muted,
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
    final signalData = _getSignalData(context, sr1State.signalStrengthLevel);

    // The card and "Status" title come from ControlSection (UI-2.4).
    return Column(
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, sr1State, notifier),
            const Divider(height: 16, thickness: 0.5),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        "Signal Strength",
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: context.tokens.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Icon(signalData.icon, color: signalData.color, size: 30),
                      const SizedBox(height: 4),
                      Text(
                        signalData.text,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: signalData.color,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: LayoutConfig.headerVerticalDividerHeight,
                  width: 1,
                  color: context.tokens.border,
                ),
                const SizedBox(width: LayoutConfig.spaceBetweenTimerAndDivider),
                Expanded(
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          left: LayoutConfig.spaceBetweenDividerAndContent,
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 15.0),
                              child: Text(
                                isUserEvent
                                    ? "User Status"
                                    : "Fog Machine Status",
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: context.tokens.ink,
                                ),
                              ),
                            ),
                            isUserEvent
                                ? SizedBox(
                                    width: 120.0,
                                    height: 36.0,
                                    child: Text(
                                      sr1State.userStatus,
                                      style: TextStyle(
                                        fontFamily: 'Montserrat',
                                        color: sr1State.userStatus == "ARMED"
                                            ? context.tokens.success
                                            : context.tokens.danger,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  )
                                : FittedBox(
                                    // Narrow phones: shrink, don't overflow.
                                    fit: BoxFit.scaleDown,
                                    child: _buildFoggerStatusToggle(
                                      context,
                                      sr1State,
                                      notifier,
                                    ),
                                  ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    PanelSR1State sr1State,
    PanelSR1Notifier notifier,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _buildDateTime(context, sr1State, notifier),
          ),
        ),
      ],
    );
  }

  Widget _buildFoggerStatusToggle(
    BuildContext context,
    PanelSR1State sr1State,
    PanelSR1Notifier notifier,
  ) {
    if (sr1State.isPanelStatusLoading) {
      return Container(
        width: 120.0,
        height: 32.0,
        decoration: BoxDecoration(
          color: context.tokens.border,
          borderRadius: BorderRadius.circular(30.0),
        ),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: context.tokens.ink,
            ),
          ),
        ),
      );
    }

    final bool isFoggerOn = sr1State.outputAuto1Status == "ON";

    return FlutterSwitch(
      width: 125.0,
      height: 35.0,
      valueFontSize: 11.0,
      toggleSize: 24.0,
      value: isFoggerOn,
      borderRadius: 40.0,
      padding: 4.0,
      showOnOff: true,
      activeText: "ACTIVATED",
      inactiveText: "DEACTIVATED",
      activeTextColor: context.tokens.onInk,
      inactiveTextColor: context.tokens.onInk,
      activeColor: context.tokens.success,
      inactiveColor: context.tokens.inkSoft,
      toggleColor: context.tokens.surface,
      onToggle: (val) {
        final action = val ? "ACTIVATE" : "DEACTIVATE";
        _showConfirmationDialog(
          context: context,
          title: "$action Fogger?",
          content: "Are you sure you want to $action the fogger?",
          onConfirm: () {
            HapticFeedback.lightImpact();
            notifier.sendAutomationToggleCommand(1, val);
          },
        );
      },
    );
  }

  Widget _buildDateTime(
    BuildContext context,
    PanelSR1State sr1State,
    PanelSR1Notifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              sr1State.time,
              style: TextStyle(
                fontSize: 28,
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.bold,
                color: context.tokens.ink,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 5),
            Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Column(
                children: [
                  Text(
                    "AM",
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      color: sr1State.isAm
                          ? context.tokens.ink
                          : context.tokens.muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    "PM",
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      color: !sr1State.isAm
                          ? context.tokens.ink
                          : context.tokens.muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              sr1State.date,
              style: TextStyle(
                fontSize: 16,
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.bold,
                color: context.tokens.inkSoft,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 28,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.sync, size: 12),
                label: const Text('SYNC', style: TextStyle(fontSize: 11)),
                onPressed: () {
                  _showConfirmationDialog(
                    context: context,
                    title: "Sync Date & Time?",
                    content:
                        "This will set the panel's time to your phone's time.",
                    onConfirm: () {
                      HapticFeedback.lightImpact();
                      notifier.syncDateTime();
                    },
                  );
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 0,
                  ),
                  backgroundColor: context.tokens.inkSoft,
                  foregroundColor: context.tokens.onInk,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  minimumSize: const Size(0, 28), // ensures compact fit
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  _SignalDisplayData _getSignalData(BuildContext context, int level) {
    switch (level) {
      case 0:
        return _SignalDisplayData(
          icon: Icons.signal_cellular_off_outlined,
          color: context.tokens.inkSoft,
          text: "No SIM",
        );
      case 1:
        return _SignalDisplayData(
          icon: Icons.signal_cellular_alt_1_bar_rounded,
          color: context.tokens.danger,
          text: "Poor",
        );
      case 2:
        return _SignalDisplayData(
          icon: Icons.signal_cellular_alt_2_bar_rounded,
          color: context.tokens.warning,
          text: "Fair",
        );
      case 3:
        return _SignalDisplayData(
          icon: Icons.signal_cellular_alt_rounded,
          color: context.tokens.success,
          text: "Good",
        );
      case 4:
        return _SignalDisplayData(
          icon: Icons.signal_cellular_alt_rounded,
          color: context.tokens.success,
          text: "Excellent",
        );
      default:
        return _SignalDisplayData(
          icon: Icons.signal_cellular_nodata_rounded,
          color: context.tokens.muted,
          text: "N/A",
        );
    }
  }
}

class _SignalDisplayData {
  final IconData icon;
  final Color color;
  final String text;

  _SignalDisplayData({
    required this.icon,
    required this.color,
    required this.text,
  });
}
