import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// The G4 (4GCOM) dashboard's STATUS / INPUTS / OUTPUTS contents.

BoxDecoration _tileDecoration(AppTokens t) => BoxDecoration(
  color: t.surfaceMuted,
  borderRadius: BorderRadius.circular(AppRadius.md),
);

TextStyle _tileLabel(AppTokens t) => TextStyle(
  fontSize: 9.5.sp,
  fontWeight: FontWeight.w800,
  color: t.muted,
  letterSpacing: 0.5,
);

/// STATUS: signal strength and mains power, side by side.
class G4StatusTiles extends StatelessWidget {
  const G4StatusTiles({
    super.key,
    required this.signalStatus,
    required this.signalValue,
    required this.signalPercentage,
    required this.mainsOn,
  });

  final String signalStatus;
  final int signalValue;
  final int signalPercentage;
  final bool mainsOn;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(child: _signalTile(t)),
        const SizedBox(width: 12),
        Expanded(child: _powerTile(t)),
      ],
    );
  }

  Widget _signalTile(AppTokens t) {
    return Container(
      padding: const EdgeInsets.all(14.0),
      height: 112,
      decoration: _tileDecoration(t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  "SIGNAL STRENGTH",
                  style: _tileLabel(t),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sensors, size: 11.5, color: t.muted),
                  const SizedBox(width: 3),
                  Text(
                    "$signalPercentage%",
                    style: TextStyle(
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.w800,
                      color: t.muted,
                      fontFamily: 'Montserrat',
                    ),
                  ),
                ],
              ),
            ],
          ),
          Center(child: G4SignalBars(value: signalValue)),
          Center(
            child: Text(
              signalStatus,
              style: TextStyle(
                fontSize: 13.5.sp,
                fontWeight: FontWeight.bold,
                color: signalValue > 0 ? t.success : t.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _powerTile(AppTokens t) {
    final icon = mainsOn ? Icons.power : Icons.battery_alert;
    final color = mainsOn ? t.success : t.warning;
    return Container(
      padding: const EdgeInsets.all(14.0),
      height: 112,
      decoration: _tileDecoration(t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("POWER", style: _tileLabel(t)),
          Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 3.0, sigmaY: 3.0),
                  child: Icon(
                    icon,
                    color: color.withValues(alpha: 0.28),
                    size: 30,
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, 2.0),
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
                    child: Icon(
                      icon,
                      color: t.ink.withValues(alpha: 0.14),
                      size: 30,
                    ),
                  ),
                ),
                Icon(icon, color: color, size: 30),
              ],
            ),
          ),
          Center(
            child: Text(
              mainsOn ? "Mains ON" : "Mains OFF",
              style: TextStyle(
                fontSize: 13.5.sp,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Four rising bars, [value] of them lit; a red cross when there is none.
class G4SignalBars extends StatelessWidget {
  const G4SignalBars({super.key, required this.value});

  final int value;

  static const _heights = [12.0, 18.0, 24.0, 30.0];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(4, (index) {
            final lit = index < value;
            return Container(
              key: ValueKey('g4-bar-$index-${lit ? 'on' : 'off'}'),
              margin: const EdgeInsets.only(right: 3.5),
              width: 7,
              height: _heights[index],
              decoration: BoxDecoration(
                color: lit ? t.success : t.borderStrong,
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  if (!t.isDark)
                    const BoxShadow(
                      color: AppPalette.shadow,
                      offset: Offset(0, 2),
                      blurRadius: 4,
                    ),
                  if (lit)
                    BoxShadow(
                      color: t.success.withValues(alpha: 0.18),
                      offset: Offset.zero,
                      blurRadius: 6,
                      spreadRadius: 0.5,
                    ),
                ],
              ),
            );
          }),
        ),
        if (value == 0)
          Positioned(
            top: -6,
            right: -14,
            child: Icon(
              Icons.close_rounded,
              color: t.danger,
              size: 18,
              shadows: const [
                Shadow(color: AppPalette.dangerGlow, blurRadius: 4),
              ],
            ),
          ),
      ],
    );
  }
}

/// INPUTS: the four zones in a 2 × 2 grid.
class G4ZoneGrid extends StatelessWidget {
  const G4ZoneGrid({super.key, required this.names, required this.statuses});

  final List<String> names;
  final List<String> statuses;

  @override
  Widget build(BuildContext context) {
    Widget row(int a, int b) => Row(
      children: [
        Expanded(
          child: G4ZoneCard(title: names[a], status: statuses[a]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: G4ZoneCard(title: names[b], status: statuses[b]),
        ),
      ],
    );
    return Column(children: [row(0, 1), const SizedBox(height: 12), row(2, 3)]);
  }
}

/// One zone: its name and a status badge (red when FIRE).
class G4ZoneCard extends StatelessWidget {
  const G4ZoneCard({super.key, required this.title, required this.status});

  final String title;
  final String status;

  bool get isFire => status == "FIRE";

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: isFire ? t.dangerTint : t.successTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isFire ? t.danger.withValues(alpha: 0.35) : Colors.transparent,
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.bold,
                color: t.ink,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isFire ? t.danger : t.successTint,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: isFire ? t.onInk : t.success,
                fontWeight: FontWeight.bold,
                fontSize: 9.5.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// OUTPUTS: ALARM RESET and TRIGGER FOGGER.
class G4OutputButtons extends StatelessWidget {
  const G4OutputButtons({
    super.key,
    required this.onAlarmReset,
    required this.onTriggerFogger,
  });

  final VoidCallback onAlarmReset;
  final VoidCallback onTriggerFogger;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(
          child: _pill(
            "ALARM RESET",
            Icons.restart_alt_rounded,
            t.success,
            t.onInk,
            onAlarmReset,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _pill(
            "TRIGGER FOGGER",
            Icons.warning_amber_rounded,
            t.brand,
            Colors.white, // brand red stays dark enough in both themes
            onTriggerFogger,
          ),
        ),
      ],
    );
  }

  Widget _pill(
    String label,
    IconData icon,
    Color color,
    Color foreground,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: foreground),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.sp,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
