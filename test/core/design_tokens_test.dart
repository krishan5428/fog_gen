import 'dart:io';

import 'package:flutter/painting.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/app_theme.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// WCAG contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// `path:line  code` for every non-comment line in lib/ (outside the token
/// file) that matches [pattern].
List<String> offendersIn(RegExp pattern) {
  final offenders = <String>[];
  for (final f in Directory('lib').listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    final path = f.path.replaceAll(r'\', '/');
    if (path == 'lib/app/design_tokens.dart') continue;
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trimLeft();
      if (line.startsWith('//')) continue;
      if (pattern.hasMatch(line)) offenders.add('$path:${i + 1}  $line');
    }
  }
  return offenders;
}

/// UI-2.1: colours come from AppPalette, not hex codes in screens.
void main() {
  test('no hex colour codes in lib/ outside the token file', () {
    expect(
      offendersIn(RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)')),
      isEmpty,
      reason: 'use an AppPalette token (lib/app/design_tokens.dart)',
    );
  });

  // The line scan above misses `Color(` and the hex on different lines
  // (as dart format splits long ones); read whole files too.
  test('no hex colours split across lines either', () {
    final split = RegExp(r'Color\(\s*0x[0-9A-Fa-f]{6,8}', multiLine: true);
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (path == 'lib/app/design_tokens.dart') continue;
      final code = f
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      if (split.hasMatch(code)) offenders.add(path);
    }
    expect(offenders, isEmpty, reason: 'use an AppPalette token');
  });

  // UI-2.1 Batch B: Material shades (grey.shade300, red, black54 …) became
  // tokens. Plain white and transparent stay allowed.
  test('no Material Colors.* shades in lib/ outside the token file', () {
    expect(
      offendersIn(RegExp(r'(?<![A-Za-z])Colors\.(?!white|transparent)\w')),
      isEmpty,
      reason: 'use an AppPalette token (lib/app/design_tokens.dart)',
    );
  });

  // UI-2.1 Batch C: the old AppColors palette is gone; AppPalette is the
  // only one.
  test('no private colour palettes left in lib/', () {
    expect(File('lib/constants/app_colors.dart').existsSync(), isFalse);
    expect(
      offendersIn(RegExp(r'\bAppColors\b|class \w*Colou?rs\b')),
      isEmpty,
      reason: 'use AppPalette (lib/app/design_tokens.dart)',
    );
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

  test('AppTheme.lightTheme uses AppPalette and AppText tokens', () {
    final theme = AppTheme.lightTheme;
    expect(theme.colorScheme.primary, AppPalette.ink);
    expect(theme.colorScheme.secondary, AppPalette.brand);
    expect(theme.colorScheme.error, AppPalette.danger);
    expect(theme.scaffoldBackgroundColor, AppPalette.page);
    expect(theme.textTheme.titleLarge?.fontSize, AppText.heading.fontSize);
    expect(theme.textTheme.titleMedium?.fontSize, AppText.title.fontSize);
    expect(theme.textTheme.bodyMedium?.fontSize, AppText.body.fontSize);
    expect(theme.textTheme.bodySmall?.fontSize, AppText.small.fontSize);
    expect(theme.textTheme.labelSmall?.fontSize, AppText.caption.fontSize);
  });
}
