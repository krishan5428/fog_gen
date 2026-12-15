import 'package:flutter/material.dart';

import 'package:fog_gen_new/app/design_tokens.dart';

class AppTheme {
  static ThemeData get lightTheme {
    final baseTheme = ThemeData.light();

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      extensions: const [AppTokens.light],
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
      scaffoldBackgroundColor: AppPalette.page,
      dividerColor: AppPalette.border,
      dividerTheme: const DividerThemeData(
        color: AppPalette.border,
        thickness: 1,
        space: 1,
      ),
      textTheme: baseTheme.textTheme.copyWith(
        headlineSmall: AppText.display.copyWith(color: AppPalette.ink),
        titleLarge: AppText.heading.copyWith(color: AppPalette.ink),
        titleMedium: AppText.title.copyWith(color: AppPalette.ink),
        bodyLarge: AppText.body.copyWith(fontSize: 16, color: AppPalette.ink),
        bodyMedium: AppText.body.copyWith(color: AppPalette.ink),
        bodySmall: AppText.small.copyWith(color: AppPalette.ink),
        labelSmall: AppText.caption.copyWith(color: AppPalette.muted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: AppText.title.copyWith(
          fontSize: 18,
          color: AppPalette.ink,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppPalette.surfaceMuted,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppText.caption.copyWith(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppPalette.ink : AppPalette.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? AppPalette.ink : AppPalette.muted,
          );
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: AppText.body.copyWith(color: AppPalette.ink),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        titleTextStyle: AppText.title.copyWith(color: AppPalette.ink),
        contentTextStyle: AppText.body.copyWith(color: AppPalette.inkSoft),
      ),
    );
  }

  static ThemeData get darkTheme {
    final baseTheme = ThemeData.dark();

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      extensions: const [AppTokens.dark],
      colorScheme: const ColorScheme.dark(
        primary: AppDarkPalette.ink,
        onPrimary: AppDarkPalette.page,
        secondary: AppDarkPalette.brand,
        onSecondary: Colors.white,
        surface: AppDarkPalette.surface,
        onSurface: AppDarkPalette.ink,
        surfaceContainerHighest: AppDarkPalette.surfaceMuted,
        error: AppDarkPalette.danger,
        onError: AppDarkPalette.page,
        outline: AppDarkPalette.border,
        outlineVariant: AppDarkPalette.borderStrong,
      ),
      fontFamily: 'Montserrat',
      scaffoldBackgroundColor: AppDarkPalette.page,
      dividerColor: AppDarkPalette.border,
      dividerTheme: const DividerThemeData(
        color: AppDarkPalette.border,
        thickness: 1,
        space: 1,
      ),
      textTheme: baseTheme.textTheme.copyWith(
        headlineSmall: AppText.display.copyWith(color: AppDarkPalette.ink),
        titleLarge: AppText.heading.copyWith(color: AppDarkPalette.ink),
        titleMedium: AppText.title.copyWith(color: AppDarkPalette.ink),
        bodyLarge: AppText.body.copyWith(
          fontSize: 16,
          color: AppDarkPalette.ink,
        ),
        bodyMedium: AppText.body.copyWith(color: AppDarkPalette.ink),
        bodySmall: AppText.small.copyWith(color: AppDarkPalette.inkSoft),
        labelSmall: AppText.caption.copyWith(color: AppDarkPalette.muted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppDarkPalette.surface,
        foregroundColor: AppDarkPalette.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: AppText.title.copyWith(
          fontSize: 18,
          color: AppDarkPalette.ink,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppDarkPalette.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppDarkPalette.surfaceElevated,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppText.caption.copyWith(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppDarkPalette.ink : AppDarkPalette.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? AppDarkPalette.ink : AppDarkPalette.muted,
          );
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppDarkPalette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: AppText.body.copyWith(color: AppDarkPalette.ink),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppDarkPalette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        titleTextStyle: AppText.title.copyWith(color: AppDarkPalette.ink),
        contentTextStyle: AppText.body.copyWith(color: AppDarkPalette.inkSoft),
      ),
    );
  }
}
