import 'dart:io';

import 'package:flutter/painting.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/constants/app_colors.dart';

/// WCAG contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// UI-2.1: colours come from AppPalette, not hex codes in screens.
void main() {
  test('no hex colour codes in lib/ outside the token files', () {
    const allowed = {
      'lib/app/design_tokens.dart',
      'lib/constants/app_colors.dart',
    };
    final hex = RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)');
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (allowed.contains(path)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (hex.hasMatch(line)) offenders.add('$path:${i + 1}  $line');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'use an AppPalette token (lib/app/design_tokens.dart)',
    );
  });

  // UI-2.1 Batch B: Material shades (grey.shade300, red, black54 …) became
  // tokens. Plain white and transparent stay allowed.
  test('no Material Colors.* shades in lib/ outside the token files', () {
    const allowed = {
      'lib/app/design_tokens.dart',
      'lib/constants/app_colors.dart',
    };
    final material = RegExp(r'(?<![A-Za-z])Colors\.(?!white|transparent)\w');
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (allowed.contains(path)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (material.hasMatch(line)) offenders.add('$path:${i + 1}  $line');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'use an AppPalette token (lib/app/design_tokens.dart)',
    );
  });

  test('older AppColors names point at the same tokens', () {
    expect(AppColors.brandRed, AppPalette.brand);
    expect(AppColors.pageBackground, AppPalette.page);
    expect(AppColors.actionNeutral, AppPalette.surfaceMuted);
    expect(AppColors.red, AppPalette.danger);
    expect(AppColors.connectionGreen, AppPalette.success);
  });

  group('readable text (WCAG AA, 4.5:1)', () {
    const white = Color(0xFFFFFFFF);
    final pairs = <String, (Color, Color)>{
      'white on success (buttons)': (white, AppPalette.success),
      'white on warning (toasts)': (white, AppPalette.warning),
      'white on danger (alarm)': (white, AppPalette.danger),
      'white on brand (fogger)': (white, AppPalette.brand),
      'white on ink (dark buttons)': (white, AppPalette.ink),
      'success on its tint (badge)': (
        AppPalette.success,
        AppPalette.successTint,
      ),
      'warning on its tint (badge)': (
        AppPalette.warning,
        AppPalette.warningTint,
      ),
      'danger on its tint (badge)': (AppPalette.danger, AppPalette.dangerTint),
      'ink on page': (AppPalette.ink, AppPalette.page),
      'muted on white': (AppPalette.muted, AppPalette.surface),
      'muted on page': (AppPalette.muted, AppPalette.page),
      'inkSoft on white (toasts, labels)': (
        AppPalette.inkSoft,
        AppPalette.surface,
      ),
      'white on inkSoft (grey toasts)': (white, AppPalette.inkSoft),
    };
    pairs.forEach((name, pair) {
      test(name, () {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
      });
    });
  });

  test('one colour per status job', () {
    final statuses = {
      AppPalette.success,
      AppPalette.warning,
      AppPalette.danger,
      AppPalette.brand,
    };
    expect(statuses.length, 4, reason: 'status colours must differ');
  });
}
