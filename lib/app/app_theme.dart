import 'package:flutter/material.dart';

import 'package:fog_gen_new/app/design_tokens.dart';

class AppTheme {
  static ThemeData get lightTheme {
    final baseTheme = ThemeData.light();

    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: AppPalette.ink,
        onPrimary: AppPalette.surface,
        secondary: AppPalette.brand,
        onSecondary: AppPalette.surface,
        surface: AppPalette.surface,
        onSurface: AppPalette.ink,
        surfaceContainerHighest: AppPalette.surfaceMuted,
        error: AppPalette.danger,
        onError: AppPalette.surface,
        outline: AppPalette.border,
        outlineVariant: AppPalette.borderStrong,
      ),
      fontFamily: 'Montserrat',
      // Grey page under the white floating app bar (see CustomAppBar).
      scaffoldBackgroundColor: AppPalette.page,
      dividerColor: AppPalette.border,
      textTheme: baseTheme.textTheme.copyWith(
        titleLarge: AppText.heading,
        titleMedium: AppText.title,
        bodyLarge: AppText.body.copyWith(fontSize: 16),
        bodyMedium: AppText.body,
        bodySmall: AppText.small,
        labelSmall: AppText.caption,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.ink,
        titleTextStyle: AppText.title.copyWith(fontSize: 20),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(textStyle: AppText.body),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w500),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w500),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w500),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.surface,
        titleTextStyle: AppText.title.copyWith(color: AppPalette.muted),
        contentTextStyle: AppText.body,
      ),
    );
  }
}
