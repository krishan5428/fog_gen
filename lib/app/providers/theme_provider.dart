import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kThemeModeKey = 'app_theme_mode';

/// Persisted Light / Dark / System theme mode selector.
///
/// The app is dark until the user picks something else in Account.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  /// What the app uses before the user picks a theme.
  static const ThemeMode appDefault = ThemeMode.dark;

  /// Tests written for the light colours set this to [ThemeMode.light].
  @visibleForTesting
  static ThemeMode? defaultOverride;

  /// The saved choice, read in `main()` before the first frame so the app
  /// opens in the right theme with no light/dark flash.
  static ThemeMode? _preloaded;

  static Future<void> preload() async {
    _preloaded = await _readSaved();
  }

  @override
  ThemeMode build() {
    final preloaded = _preloaded;
    if (preloaded != null) return preloaded;
    unawaited(_loadSaved());
    return defaultOverride ?? appDefault;
  }

  static Future<ThemeMode?> _readSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return switch (prefs.getString(_kThemeModeKey)) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        'light' => ThemeMode.light,
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadSaved() async {
    final parsed = await _readSaved();
    if (parsed != null && parsed != state) {
      state = parsed;
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (state == mode) return;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = switch (mode) {
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
      };
      await prefs.setString(_kThemeModeKey, value);
    } catch (_) {}
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
