import 'package:flutter/material.dart';

/// FogShield design tokens. Every screen takes its colours, spacing,
/// corner radii, and text styles from here instead of hardcoding hex values.
///
/// Flagship aesthetic: Crisp obsidian-slate ink, cool airy slate surfaces,
/// security crimson reserved for critical actions (fogger, alarm, unread),
/// and full Light + Dark adaptive token support via [AppTokens].
abstract final class AppPalette {
  // ── Neutrals (Light) ──
  /// Main text, primary buttons, deep slate-obsidian accents.
  static const Color ink = Color(0xFF0F172A);

  /// Secondary text that still needs weight (labels, list subtitles).
  static const Color inkSoft = Color(0xFF334155);

  /// Hints, captions, inactive icons (6.9:1 on white).
  static const Color muted = Color(0xFF475569);

  /// Cool slate page background behind cards and headers.
  static const Color page = Color(0xFFF4F6FA);

  /// Cards, sheets, elevated surfaces.
  static const Color surface = Colors.white;

  /// Read-only fields, quiet buttons, tonal chips.
  static const Color surfaceMuted = Color(0xFFEEF2F6);

  /// Hairline dividers and card outlines.
  static const Color border = Color(0xFFE2E8F0);

  /// Outlines that must stand out (inputs, handles).
  static const Color borderStrong = Color(0xFFCBD5E1);

  // ── Brand & Accent ──
  /// FogShield crimson: fogger trigger, alarm emphasis, unread dot.
  static const Color brand = Color(0xFFB91C1C);
  static const Color brandTint = Color(0xFFFEE2E2);
  static const Color brandDark = Color(0xFF7F1D1D);

  /// Cool indigo-blue for 4G / telemetry highlights.
  static const Color info = Color(0xFF1D4ED8);
  static const Color infoTint = Color(0xFFDBEAFE);

  /// Hero header gradient stops.
  static const Color heroStart = Color(0xFF0F172A);
  static const Color heroEnd = Color(0xFF1E293B);

  // ── Status ──
  // Status colours carry white text (buttons) and sit as text on their tint
  // (badges), keeping >= 4.5:1 contrast for both.
  static const Color success = Color(0xFF15803D);
  static const Color successTint = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFB45309);
  static const Color warningTint = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFD32F2F);
  static const Color dangerTint = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);

  // ── Effects ──
  /// Soft card shadow.
  static const Color shadow = Color(0x0D0F172A);

  /// Ambient elevated card shadow.
  static const Color shadowAmbient = Color(0x140F172A);

  /// Shadow under floating cards, snackbars and round buttons.
  static const Color shadowStrong = Color(0x330F172A);

  /// Dims the screen behind a modal / spinner.
  static const Color scrim = Color(0x4D0F172A);

  /// Deep obsidian behind camera preview and splash video.
  static const Color media = Color(0xFF090D16);

  /// Glow under a danger icon.
  static const Color dangerGlow = Color(0x40D32F2F);

  /// Secondary text on a dark (ink / hero) background.
  static const Color onInkMuted = Color(0xB8FFFFFF);
}

/// Adaptive dark-mode tokens used by [AppTheme.darkTheme] and [AppTokens].
/// Dark mode is a soft charcoal (#121212, the Material dark base), not pure
/// black: neutral greys (no blue cast), cards a step lighter than the page.
/// Text is off-white and accents are muted, so nothing glares.
abstract final class AppDarkPalette {
  static const Color page = Color(0xFF121212);
  static const Color surface = Color(0xFF1E1E1E);
  static const Color surfaceElevated = Color(0xFF2A2A2A);
  static const Color surfaceMuted = Color(0xFF262626);
  static const Color ink = Color(0xFFE6E6E6);
  static const Color inkSoft = Color(0xFFC4C4C4);
  static const Color muted = Color(0xFF999999);
  static const Color border = Color(0xFF333333);
  static const Color borderStrong = Color(0xFF4A4A4A);

  static const Color brand = Color(0xFFD9534F);
  static const Color brandTint = Color(0x33EF4444);
  static const Color info = Color(0xFF7FA8DC);
  static const Color infoTint = Color(0x1F7FA8DC);

  static const Color success = Color(0xFF5DB87A);
  static const Color successTint = Color(0x1F5DB87A);
  static const Color warning = Color(0xFFD9A54A);
  static const Color warningTint = Color(0x1FD9A54A);
  static const Color danger = Color(0xFFE07A7A);
  static const Color dangerTint = Color(0x26EF4444);

  static const Color heroStart = Color(0xFF1A1A1A);
  static const Color heroEnd = Color(0xFF2C2C2C);
}

/// Theme-aware surface & semantic palette accessed via `context.tokens`.
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.isDark,
    required this.page,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.ink,
    required this.onInk,
    required this.inkSoft,
    required this.muted,
    required this.border,
    required this.borderStrong,
    required this.brand,
    required this.brandTint,
    required this.info,
    required this.infoTint,
    required this.success,
    required this.successTint,
    required this.warning,
    required this.warningTint,
    required this.danger,
    required this.dangerTint,
    required this.heroStart,
    required this.heroEnd,
  });

  final bool isDark;
  final Color page;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceMuted;
  final Color ink;

  /// Text and icons on an [ink] fill (primary buttons): white in light
  /// mode, deep slate in dark mode where ink turns near-white.
  final Color onInk;
  final Color inkSoft;
  final Color muted;
  final Color border;
  final Color borderStrong;
  final Color brand;
  final Color brandTint;
  final Color info;
  final Color infoTint;
  final Color success;
  final Color successTint;
  final Color warning;
  final Color warningTint;
  final Color danger;
  final Color dangerTint;
  final Color heroStart;
  final Color heroEnd;

  static const light = AppTokens(
    isDark: false,
    page: AppPalette.page,
    surface: AppPalette.surface,
    surfaceElevated: AppPalette.surface,
    surfaceMuted: AppPalette.surfaceMuted,
    ink: AppPalette.ink,
    onInk: AppPalette.surface,
    inkSoft: AppPalette.inkSoft,
    muted: AppPalette.muted,
    border: AppPalette.border,
    borderStrong: AppPalette.borderStrong,
    brand: AppPalette.brand,
    brandTint: AppPalette.brandTint,
    info: AppPalette.info,
    infoTint: AppPalette.infoTint,
    success: AppPalette.success,
    successTint: AppPalette.successTint,
    warning: AppPalette.warning,
    warningTint: AppPalette.warningTint,
    danger: AppPalette.danger,
    dangerTint: AppPalette.dangerTint,
    heroStart: AppPalette.heroStart,
    heroEnd: AppPalette.heroEnd,
  );

  static const dark = AppTokens(
    isDark: true,
    page: AppDarkPalette.page,
    surface: AppDarkPalette.surface,
    surfaceElevated: AppDarkPalette.surfaceElevated,
    surfaceMuted: AppDarkPalette.surfaceMuted,
    ink: AppDarkPalette.ink,
    onInk: AppDarkPalette.page,
    inkSoft: AppDarkPalette.inkSoft,
    muted: AppDarkPalette.muted,
    border: AppDarkPalette.border,
    borderStrong: AppDarkPalette.borderStrong,
    brand: AppDarkPalette.brand,
    brandTint: AppDarkPalette.brandTint,
    info: AppDarkPalette.info,
    infoTint: AppDarkPalette.infoTint,
    success: AppDarkPalette.success,
    successTint: AppDarkPalette.successTint,
    warning: AppDarkPalette.warning,
    warningTint: AppDarkPalette.warningTint,
    danger: AppDarkPalette.danger,
    dangerTint: AppDarkPalette.dangerTint,
    heroStart: AppDarkPalette.heroStart,
    heroEnd: AppDarkPalette.heroEnd,
  );

  @override
  AppTokens copyWith({
    bool? isDark,
    Color? page,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceMuted,
    Color? ink,
    Color? onInk,
    Color? inkSoft,
    Color? muted,
    Color? border,
    Color? borderStrong,
    Color? brand,
    Color? brandTint,
    Color? info,
    Color? infoTint,
    Color? success,
    Color? successTint,
    Color? warning,
    Color? warningTint,
    Color? danger,
    Color? dangerTint,
    Color? heroStart,
    Color? heroEnd,
  }) {
    return AppTokens(
      isDark: isDark ?? this.isDark,
      page: page ?? this.page,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      ink: ink ?? this.ink,
      onInk: onInk ?? this.onInk,
      inkSoft: inkSoft ?? this.inkSoft,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      brand: brand ?? this.brand,
      brandTint: brandTint ?? this.brandTint,
      info: info ?? this.info,
      infoTint: infoTint ?? this.infoTint,
      success: success ?? this.success,
      successTint: successTint ?? this.successTint,
      warning: warning ?? this.warning,
      warningTint: warningTint ?? this.warningTint,
      danger: danger ?? this.danger,
      dangerTint: dangerTint ?? this.dangerTint,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      page: Color.lerp(page, other.page, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      onInk: Color.lerp(onInk, other.onInk, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandTint: Color.lerp(brandTint, other.brandTint, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoTint: Color.lerp(infoTint, other.infoTint, t)!,
      success: Color.lerp(success, other.success, t)!,
      successTint: Color.lerp(successTint, other.successTint, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningTint: Color.lerp(warningTint, other.warningTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
    );
  }
}

extension AppTokensContext on BuildContext {
  AppTokens get tokens =>
      Theme.of(this).extension<AppTokens>() ?? AppTokens.light;
}

/// Spacing scale (logical pixels).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Corner radii.
abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double pill = 999;
}

/// Text styles (Montserrat). They carry no colour, so text takes the
/// theme's colour (light or dark); add `copyWith(color: context.tokens.x)`
/// for anything else.
abstract final class AppText {
  static const String _font = 'Montserrat';

  static const TextStyle caption = TextStyle(
    fontFamily: _font,
    fontSize: 11,
    fontWeight: FontWeight.w500,
  );
  static const TextStyle small = TextStyle(
    fontFamily: _font,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle body = TextStyle(
    fontFamily: _font,
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: _font,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle title = TextStyle(
    fontFamily: _font,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle heading = TextStyle(
    fontFamily: _font,
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle display = TextStyle(
    fontFamily: _font,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
  );
}
