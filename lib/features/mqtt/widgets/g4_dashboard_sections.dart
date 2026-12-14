import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// The G4 (4GCOM) dashboard's STATUS / INPUTS / OUTPUTS contents (UI-4.3).
/// They only draw what [MqttControlScreen] gives them; the screen keeps the
/// MQTT link, the parsing and the commands.

BoxDecoration _tileDecoration() => BoxDecoration(
  color: AppPalette.page,
  borderRadius: BorderRadius.circular(AppRadius.md),
);

TextStyle _tileLabel() => TextStyle(
  fontSize: 9.5.sp,
  fontWeight: FontWeight.w800,
  color: AppPalette.muted,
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

  /// e.g. "GOOD" / "NO SIGNAL".
  final String signalStatus;

  /// Bars lit, 0–4.
  final int signalValue;
  final int signalPercentage;
  final bool mainsOn;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _signalTile()),
        const SizedBox(width: 12),
        Expanded(child: _powerTile()),
      ],
    );
  }

  Widget _signalTile() {
    return Container(
      padding: const EdgeInsets.all(14.0),
      height: 110,
      decoration: _tileDecoration(),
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
                  style: _tileLabel(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sensors, size: 11.5, color: AppPalette.muted),
                  const SizedBox(width: 3),
                  Text(
                    "$signalPercentage%",
                    style: TextStyle(
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.muted,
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
                color: signalValue > 0 ? AppPalette.success : AppPalette.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _powerTile() {
    final icon = mainsOn ? Icons.power : Icons.battery_alert;
    final color = mainsOn ? AppPalette.success : AppPalette.warning;
    return Container(
      padding: const EdgeInsets.all(14.0),
      height: 110,
      decoration: _tileDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("POWER", style: _tileLabel()),
          Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Coloured glow.
                ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 3.0, sigmaY: 3.0),
                  child: Icon(
                    icon,
                    color: color.withValues(alpha: 0.28),
                    size: 30,
                  ),
                ),
                // Soft drop shadow.
                Transform.translate(
                  offset: const Offset(0, 2.0),
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
                    child: Icon(
                      icon,
                      color: AppPalette.ink.withValues(alpha: 0.18),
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
                color: lit ? AppPalette.success : AppPalette.border,
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  BoxShadow(
                    color: AppPalette.shadow,
                    offset: const Offset(0, 2),
                    blurRadius: 4,
                  ),
                  if (lit)
                    BoxShadow(
                      color: AppPalette.success.withValues(alpha: 0.18),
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
              color: AppPalette.danger,
              size: 18,
              shadows: [Shadow(color: AppPalette.dangerGlow, blurRadius: 4)],
            ),
          ),
      ],
    );
  }
}

/// INPUTS: the four zones in a 2 × 2 grid.
class G4ZoneGrid extends StatelessWidget {
  const G4ZoneGrid({super.key, required this.names, required this.statuses});

  /// Four of each.
  final List<String> names;

  /// "NORMAL" / "FIRE" per zone.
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: isFire ? AppPalette.dangerTint : AppPalette.successTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFire ? AppPalette.dangerBorder : Colors.transparent,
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
                color: AppPalette.ink,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isFire ? AppPalette.danger : AppPalette.successTint,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: isFire ? Colors.white : AppPalette.success,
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

/// OUTPUTS: ALARM RESET and TRIGGER FOGGER. The screen asks for
/// confirmation and sends the command.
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
    return Row(
      children: [
        Expanded(child: _pill("ALARM RESET", AppPalette.success, onAlarmReset)),
        const SizedBox(width: 12),
        Expanded(
          child: _pill("TRIGGER FOGGER", AppPalette.danger, onTriggerFogger),
        ),
      ],
    );
  }

  Widget _pill(String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13.sp,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}
