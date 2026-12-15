import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';

import '../panel_sr1/panel_sr1_viewmodel.dart';

class InputControlsWidget extends ConsumerWidget {
  const InputControlsWidget({super.key});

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

    if (sr1State.inputStatuses.length < 4) {
      return SizedBox(
        height: 80,
        child: Center(
          child: CircularProgressIndicator(color: context.tokens.ink),
        ),
      );
    }

    const buttonTextStyle = TextStyle(
      fontFamily: 'Montserrat',
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      fontSize: 12,
    );

    const buttonSize = Size(180, 36);

    final ButtonStyle panicButtonStyle = ElevatedButton.styleFrom(
      backgroundColor: context.tokens.ink,
      foregroundColor: context.tokens.onInk,
      shape: const StadiumBorder(),
      textStyle: buttonTextStyle,
      minimumSize: buttonSize,
    );

    // Input 3 (Index 2): Low Fluid - Shows LOW only when ARM ALERT
    final bool isLowFluid = sr1State.inputStatuses[2] == "ARM ALERT";

    // The card and "Inputs" title come from ControlSection (UI-2.4). Two
    // items per row, sized from the card's width.
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 10) / 2;
        Widget item(Widget child) => SizedBox(
          width: itemWidth,
          height: 36,
          child: Align(alignment: Alignment.center, child: child),
        );
        return Wrap(
          spacing: 10,
          runSpacing: 20,
          alignment: WrapAlignment.start,
          children: [
            item(
              ElevatedButton(
                style: panicButtonStyle,
                onPressed: () {
                  _showConfirmationDialog(
                    context: context,
                    title: "Trigger Panic Alarm?",
                    content: "Are you sure you want to send a panic pulse?",
                    onConfirm: () {
                      HapticFeedback.lightImpact();
                      notifier.sendInputPulseCommand(1);
                    },
                  );
                },
                child: const Text("PANIC ALARM"),
              ),
            ),
            item(_SystemErrorIndicator(sr1State: sr1State)),
            item(
              _BlinkingStatusIndicator(
                size: buttonSize,
                isLowFluid: isLowFluid,
              ),
            ),
            item(_MainsStatusIndicator(sr1State: sr1State)),
          ],
        );
      },
    );
  }
}

class _MainsStatusIndicator extends StatelessWidget {
  final PanelSR1State sr1State;
  const _MainsStatusIndicator({required this.sr1State});

  @override
  Widget build(BuildContext context) {
    if (sr1State.isPanelStatusLoading || sr1State.isZoneStatusLoading) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0),
        height: 32.0,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.tokens.border,
          borderRadius: BorderRadius.circular(50),
        ),
      );
    }

    final bool isMainsOk = sr1State.isMainsOk;
    final Color color = isMainsOk
        ? context.tokens.success
        : context.tokens.danger;
    final String text = isMainsOk ? "ON" : "OFF";

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      height: 32.0,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        'MAINS $text',
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.bold,
          color: color,
          fontSize: 12,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SystemErrorIndicator extends StatefulWidget {
  final PanelSR1State sr1State;
  const _SystemErrorIndicator({required this.sr1State});

  @override
  State<_SystemErrorIndicator> createState() => _SystemErrorIndicatorState();
}

class _SystemErrorIndicatorState extends State<_SystemErrorIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sr1State = widget.sr1State;

    // 1. Loading State
    if (sr1State.isPanelStatusLoading || sr1State.isZoneStatusLoading) {
      return Container(
        width: 120.0,
        height: 32.0,
        decoration: BoxDecoration(
          color: context.tokens.border,
          borderRadius: BorderRadius.circular(50),
        ),
      );
    }

    // 2. Determine Active State
    final bool isActive = sr1State.isSystemErrorDetected;

    // 3. Handle Animation
    if (isActive) {
      if (!_animationController.isAnimating) {
        _animationController.repeat(reverse: true);
      }
    } else {
      if (_animationController.isAnimating) {
        _animationController.stop();
        _animationController.value = 1.0; // Reset opacity to full
      }
    }

    // 4. Define Styles
    final Color backgroundColor = isActive
        ? context.tokens.danger
        : context.tokens.success;

    final Color borderColor = Colors.transparent;
    final Color textColor = context.tokens.onInk;

    final String text = isActive ? "SYSTEM ERROR" : "SYSTEM NORMAL";

    return FadeTransition(
      opacity: isActive
          ? _animationController
          : const AlwaysStoppedAnimation(1.0),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(50),
          border: isActive ? null : Border.all(color: borderColor, width: 1.5),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: AppPalette.dangerGlow,
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            fontSize: 12,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

class _BlinkingStatusIndicator extends StatefulWidget {
  final Size size;
  final bool isLowFluid;

  const _BlinkingStatusIndicator({
    required this.size,
    required this.isLowFluid,
  });

  @override
  State<_BlinkingStatusIndicator> createState() =>
      _BlinkingStatusIndicatorState();
}

class _BlinkingStatusIndicatorState extends State<_BlinkingStatusIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 1. Determine Active State (Low Fluid is the "Error" state)
    final bool isActive = widget.isLowFluid;

    // 2. Handle Animation (Exact logic from SystemErrorIndicator)
    if (isActive) {
      if (!_animationController.isAnimating) {
        _animationController.repeat(reverse: true);
      }
    } else {
      if (_animationController.isAnimating) {
        _animationController.stop();
        _animationController.value = 1.0; // Reset opacity to full
      }
    }

    // 3. Define Styles
    // Active (Low Fluid) = Red
    // Inactive (Normal) = Green (Matches System Normal)
    final Color backgroundColor = isActive
        ? context.tokens.ink
        : context.tokens.success;

    final String text = isActive ? "FLUID: LOW" : "FLUID: NORMAL";

    // Use the height from the size property, but width can be flexible
    final double height = widget.size.height;

    return FadeTransition(
      opacity: isActive
          ? _animationController
          : const AlwaysStoppedAnimation(1.0),
      child: Container(
        height: height, // Use fixed height from buttonSize
        width: widget.size.width, // Use fixed width from buttonSize
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(height / 2), // Make it a pill
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: context.tokens.ink.withValues(alpha: 0.5),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            fontSize: 12,
            color: context.tokens.onInk,
          ),
        ),
      ),
    );
  }
}
