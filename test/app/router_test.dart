import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/presentation/screens/add_vendor.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/settings/account_actions.dart';
import 'package:fog_gen_new/presentation/screens/settings/settings_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';

/// UI-4.1: go_router with one guard (logged out → Login).

Future<void> setLoggedIn(bool value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('is_logged_in', value);
}

Future<void> open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(harness(const SizedBox(key: Key('start'))));
  await tester.pumpAndSettle();
}

Future<void> go(WidgetTester tester, String location) async {
  final router = GoRouter.of(tester.element(find.byType(Navigator).first));
  router.go(location);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  setUp(setUpHarness);

  test(
    'start on the splash; only splash, Login and update gate are open to all',
    () {
      expect(
        createAppRouter().routeInformationProvider.value.uri.path,
        AppRoutes.splash,
      );
      expect(AppRoutes.public, {
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.updateRequired,
      });
    },
  );

  for (final place in [AppRoutes.home, AppRoutes.addVendor]) {
    testWidgets('logged out: $place → Login', (tester) async {
      await setLoggedIn(false);
      await open(tester);
      await go(tester, place);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(PanelListPage), findsNothing);
      expect(find.byType(AddVendorPage), findsNothing);
      await leave(tester);
    });
  }

  testWidgets('logged in: Home opens, and it is the bottom page '
      '(back leaves the app)', (tester) async {
    await open(tester);
    await go(tester, AppRoutes.home);
    expect(find.byType(PanelListPage), findsOneWidget);
    final nav = Navigator.of(tester.element(find.byType(PanelListPage)));
    expect(nav.canPop(), isFalse);
    await leave(tester);
  });

  testWidgets('logged out: Login stays open (no redirect loop)', (
    tester,
  ) async {
    await setLoggedIn(false);
    await open(tester);
    await go(tester, AppRoutes.login);
    expect(find.byType(LoginScreen), findsOneWidget);
    await leave(tester);
  });

  testWidgets('log out from a pushed page (Home → Settings): Login is the '
      'only page left', (tester) async {
    await open(tester);
    await go(tester, AppRoutes.home);
    Navigator.of(
      tester.element(find.byType(PanelListPage)),
    ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    logOut(tester.element(find.byType(SettingsScreen)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(PanelListPage), findsNothing);
    final nav = Navigator.of(tester.element(find.byType(LoginScreen)));
    expect(nav.canPop(), isFalse);
    await leave(tester);
  });

  testWidgets('after log out, going to Home again is sent back to Login', (
    tester,
  ) async {
    await open(tester);
    await go(tester, AppRoutes.home);
    logOut(tester.element(find.byType(PanelListPage)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LoginScreen), findsOneWidget);

    await go(tester, AppRoutes.home);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(PanelListPage), findsNothing);
    await leave(tester);
  });
}
