import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/update/app_update_checker.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/update_app_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';

class _ConfigAdapter implements HttpClientAdapter {
  _ConfigAdapter(this.payload);

  final Map<String, dynamic> payload;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(setUpHarness);

  group('Version comparison', () {
    test('compareVersions compares dotted numeric parts accurately', () {
      expect(compareVersions('1.1.0', '2.0.0'), lessThan(0));
      expect(compareVersions('2.0.0', '2.0.0'), 0);
      expect(compareVersions('2.1.0+16', '2.0.9'), greaterThan(0));
      expect(compareVersions('2.0', '2.0.0'), 0);
      expect(compareVersions('1.9.10', '1.9.2'), greaterThan(0));
    });

    test('isVersionOutdated returns true only when installed < min', () {
      expect(isVersionOutdated('1.1.0', '2.0.0'), isTrue);
      expect(isVersionOutdated('2.0.0', '2.0.0'), isFalse);
      expect(isVersionOutdated('2.1.0', '2.0.0'), isFalse);
      expect(isVersionOutdated('1.1.0', ''), isFalse);
    });

    test(
      'AppUpdateChecker parses server response and skips offline failure',
      () async {
        final checker = AppUpdateChecker.instance;
        checker.reset();

        // Default NoNetworkAdapter fails open
        expect(await checker.check(currentVersion: '1.1.0'), isFalse);
        expect(checker.isUpdateRequired, isFalse);

        final dio = Dio(BaseOptions(baseUrl: 'https://example.com/'))
          ..httpClientAdapter = _ConfigAdapter({
            'status': true,
            'min_version': '2.0.0',
            'latest_version': '2.1.0',
            'android_url': 'https://play.google.com/store/apps/details?id=app',
            'ios_url': 'https://apps.apple.com/app/id1',
            'force_update_msg': 'Upgrade required now.',
          });

        expect(await checker.check(dio: dio, currentVersion: '1.1.0'), isTrue);
        expect(checker.isUpdateRequired, isTrue);
        expect(checker.config?.message, 'Upgrade required now.');

        expect(await checker.check(dio: dio, currentVersion: '2.0.0'), isFalse);
        expect(checker.isUpdateRequired, isFalse);
      },
    );
  });

  group('UI-3.4 & UI-4.1 UpdateAppScreen & router guard', () {
    testWidgets('blocks home and login routes when min_version > installed', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      AppUpdateChecker.instance.setUpdateRequiredForTest(required: true);

      await tester.pumpWidget(harness(const SizedBox(key: Key('start'))));
      await tester.pumpAndSettle();

      final router = GoRouter.of(tester.element(find.byType(Navigator).first));
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();
      expect(find.byType(UpdateAppScreen), findsOneWidget);
      expect(find.byType(PanelListPage), findsNothing);

      router.go(AppRoutes.login);
      await tester.pumpAndSettle();
      expect(find.byType(UpdateAppScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);

      // Once update requirement clears, router leaves UpdateAppScreen for home.
      AppUpdateChecker.instance.setUpdateRequiredForTest(required: false);
      await tester.pumpAndSettle();
      expect(find.byType(PanelListPage), findsOneWidget);
      expect(find.byType(UpdateAppScreen), findsNothing);
    });

    testWidgets('logged out user also gets gated before Login', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_logged_in', false);
      AppUpdateChecker.instance.setUpdateRequiredForTest(required: true);

      await tester.pumpWidget(harness(const SizedBox(key: Key('start'))));
      await tester.pumpAndSettle();

      final router = GoRouter.of(tester.element(find.byType(Navigator).first));
      router.go(AppRoutes.login);
      await tester.pumpAndSettle();
      expect(find.byType(UpdateAppScreen), findsOneWidget);

      AppUpdateChecker.instance.setUpdateRequiredForTest(required: false);
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('UpdateAppScreen launches store URL and fits 320px phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Uri? launched;
      var rechecked = 0;
      AppUpdateChecker.instance.setUpdateRequiredForTest(
        required: true,
        config: const AppConfigData(
          minVersion: '2.0.0',
          latestVersion: '2.1.0',
          androidUrl:
              'https://play.google.com/store/apps/details?id=com.securico.fog_gen_new',
          iosUrl: 'https://apps.apple.com/app/fogshield',
          message: 'Please update to continue.',
        ),
      );

      await tester.pumpWidget(
        harness(
          UpdateAppScreen(
            launchStoreOverride: (uri) async {
              launched = uri;
              return true;
            },
            recheckOverride: () async {
              rechecked++;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('Please update to continue.'), findsOneWidget);
      expect(find.textContaining('Installed: 1.1.0'), findsOneWidget);
      expect(find.textContaining('Required: 2.0.0+'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('update-now-button')));
      await tester.pumpAndSettle();
      expect(launched.toString(), contains('securico'));

      await tester.tap(find.byKey(const ValueKey('update-recheck-button')));
      await tester.pumpAndSettle();
      expect(rechecked, 1);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });
  });
}
