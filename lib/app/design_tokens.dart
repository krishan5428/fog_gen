import 'package:flutter/material.dart';

/// FogShield design tokens (UI-2). Every screen takes its colours, spacing,
/// corner radii and text sizes from here instead of writing hex codes.
///
/// Look: minimal ink/grey on a light page; brand red only where it matters
/// (fogger, alarm, unread). One colour per job: one danger red, one success
/// green, one warning amber.
abstract final class AppPalette {
  // ── Neutrals ──
  /// Main text, primary buttons, dark surfaces.
  static const Color ink = Color(0xFF17171A);

  /// Secondary text that still needs weight (labels, list subtitles).
  static const Color inkSoft = Color(0xFF374151);

  /// Hints, captions, inactive icons.
  static const Color muted = Color(0xFF6B7280);

  /// Page background behind cards and the white app bar.
  static const Color page = Color(0xFFF7F7F8);

  /// Cards, sheets, app bar.
  static const Color surface = Colors.white;

  /// Read-only fields, quiet buttons, chips.
  static const Color surfaceMuted = Color(0xFFF1F2F4);

  /// Dividers and card outlines.
  static const Color border = Color(0xFFE5E7EB);

  /// Outlines that must stand out (inputs, handles).
  static const Color borderStrong = Color(0xFFD1D5DB);

  // ── Brand ──
  /// FogShield red: fogger trigger, alarm emphasis, unread dot.
  static const Color brand = Color(0xFFA42E2F);

  // ── Status ──
  // Status colours carry white text (buttons) and sit as text on their tint
  // (badges), so each keeps 4.5:1 contrast for both (tested).
  static const Color success = Color(0xFF15803D);
  static const Color successTint = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFB45309);
  static const Color warningTint = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFD32F2F);
  static const Color dangerTint = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);

  // ── Effects ──
  /// Soft card shadow.
  static const Color shadow = Color(0x0D000000);

  /// Shadow under floating dark cards, snackbars and round buttons.
  static const Color shadowStrong = Color(0x33000000);

  /// Dims the screen behind a busy spinner.
  static const Color scrim = Color(0x33000000);

  /// Pure black behind the camera preview and the splash video, so the
  /// edges of the picture don't show a seam.
  static const Color media = Color(0xFF000000);

  /// Glow under a danger icon.
  static const Color dangerGlow = Color(0x40D32F2F);

  /// Secondary text on a dark (ink) background.
  static const Color onInkMuted = Color(0xB3FFFFFF);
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
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;
}

/// Text styles (Montserrat). Colour defaults to [AppPalette.ink]; use
/// `copyWith(color: ...)` for others.
abstract final class AppText {
  static const String _font = 'Montserrat';

  static const TextStyle caption = TextStyle(
    fontFamily: _font,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: AppPalette.muted,
  );
  static const TextStyle small = TextStyle(
    fontFamily: _font,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppPalette.ink,
  );
  static const TextStyle body = TextStyle(
    fontFamily: _font,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppPalette.ink,
  );
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: _font,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppPalette.ink,
  );
  static const TextStyle title = TextStyle(
    fontFamily: _font,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppPalette.ink,
  );
  static const TextStyle heading = TextStyle(
    fontFamily: _font,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppPalette.ink,
  );
}
