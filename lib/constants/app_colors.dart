import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// Older colour names. New code uses [AppPalette] (design_tokens.dart); the
/// names below that overlap it now point at the same tokens.

class AppColors {
  // static const Color colorPrimary = Color(0xFFA42E2F);
  static const Color colorPrimary = Colors.black87;

  // static const Color colorPrimaryDark = Color(0xFF732121);
  static const Color colorPrimaryDark = Color(0xFF292929);
  static const Color litePrimary = Colors.black26;

  // static const Color litePrimary = Color(0xFFFBE9E7);
  static const Color colorAccent = Color(0xFF151515);
  static const Color textGrey = Color(0xFF616161);
  static const Color greyDark = Color(0xFF303030);
  static const Color grey = Color(0xFF838383);
  static const Color connectionGreen = AppPalette.success;
  static const Color textGrey2 = Color(0xFF808080);
  static const Color textGrey3 = Color(0xFF8C8383);
  static const Color lightGrey = Color(0xFFE7E7E7);
  static const Color purple = Color(0xFF5523EE);
  static const Color blueish = Color(0xFF4682B4);
  static const Color purpleLite = Color(0x305523EE);
  static const Color white = Colors.white;
  static const Color suffleWhite = Color(0xFFF5F5F5);
  static const Color red = AppPalette.danger;
  static const Color black = Colors.black;
  static const Color drawerIconColor = Colors.white;

  static const Color dawn = Color(0xFFA4A296); // #a4a296
  static const Color dune = Color(0xFF32302C); // #32302c

  // ── Home (panel list) ──
  /// FogShield brand red (the app's original primary).
  static const Color brandRed = AppPalette.brand;

  /// Page background behind the white floating app bar and cards.
  static const Color pageBackground = AppPalette.page;

  /// Card actions besides TRIGGER FOGGER: one quiet neutral.
  static const Color actionNeutral = AppPalette.surfaceMuted;
  static const Color actionNeutralText = AppPalette.inkSoft;

  static const Color fuscousGray = Color(0xFF4D4A44);
}
