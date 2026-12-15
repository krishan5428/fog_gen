import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/theme_provider.dart';
import 'package:fog_gen_new/presentation/screens/account/account_hub_screen.dart';
import 'package:fog_gen_new/presentation/screens/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';

/// The theme is chosen in one place: the Account tab.
void main() {
  setUp(setUpHarness);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  Brightness brightness(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(AccountHubScreen))).brightness;

  testWidgets('Account: Dark switches the app to dark and is saved', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(harness(const Scaffold(body: AccountHubScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    expect(brightness(tester), Brightness.light);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_theme_mode'), 'dark');

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.light);
    expect(prefs.getString('app_theme_mode'), 'light');
    await leave(tester);
  });

  testWidgets('no saved choice: the app opens dark', (tester) async {
    expect(ThemeModeNotifier.appDefault, ThemeMode.dark);
    ThemeModeNotifier.defaultOverride = null;
    addTearDown(() => ThemeModeNotifier.defaultOverride = ThemeMode.light);
    phone(tester);
    await tester.pumpWidget(harness(const Scaffold(body: AccountHubScreen())));
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_theme_mode'), isNull);
    await leave(tester);
  });

  testWidgets('a saved Light choice stays light (dark is only the default)', (
    tester,
  ) async {
    ThemeModeNotifier.defaultOverride = null;
    addTearDown(() => ThemeModeNotifier.defaultOverride = ThemeMode.light);
    phone(tester);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme_mode', 'light');
    await tester.pumpWidget(harness(const Scaffold(body: AccountHubScreen())));
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.light);
    await leave(tester);
  });

  testWidgets('a saved Dark choice is back after a restart', (tester) async {
    phone(tester);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme_mode', 'dark');
    await tester.pumpWidget(harness(const Scaffold(body: AccountHubScreen())));
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);
    await leave(tester);
  });

  testWidgets('Settings has no second theme switch', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      harness(
        SettingsScreen(
          notificationStatus: () async => true,
          openNotificationSettings: () async {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('APPEARANCE'), findsNothing);
    expect(find.byKey(const ValueKey('settings-theme')), findsNothing);
    await leave(tester);
  });
}
