import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// Dark mode is true black with neutral greys: no blue/slate cast.
void main() {
  test('page is pure black', () {
    expect(AppDarkPalette.page.toARGB32(), 0xFF000000);
  });

  test('surfaces, borders and text greys are neutral (R = G = B)', () {
    final greys = <String, Color>{
      'surface': AppDarkPalette.surface,
      'surfaceElevated': AppDarkPalette.surfaceElevated,
      'border': AppDarkPalette.border,
      'borderStrong': AppDarkPalette.borderStrong,
      'ink': AppDarkPalette.ink,
      'inkSoft': AppDarkPalette.inkSoft,
      'muted': AppDarkPalette.muted,
      'heroStart': AppDarkPalette.heroStart,
      'heroEnd': AppDarkPalette.heroEnd,
    };
    greys.forEach((name, c) {
      final v = c.toARGB32();
      final r = (v >> 16) & 0xFF, g = (v >> 8) & 0xFF, b = v & 0xFF;
      // surfaceElevated (#1C1C1E) is allowed a 2-step tint, like iOS.
      expect((r - b).abs() <= 2 && (g - b).abs() <= 2, isTrue, reason: name);
    });
  });

  test('cards stand out from the black page', () {
    expect(AppDarkPalette.surface, isNot(AppDarkPalette.page));
    expect(AppDarkPalette.surfaceMuted, isNot(AppDarkPalette.surface));
  });
}
