import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/splash.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_video_player.dart';

/// The splash plays the whole 8 s video; a 9 s timer is the safety net for a
/// stalled video, and a video that can't load moves on at once.

/// A video platform whose player can't be created (missing codec, etc.).
class BrokenVideoPlayerPlatform extends FakeVideoPlayerPlatform {
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) =>
      Future.error(Exception('no video'));

  @override
  Future<int?> create(DataSource dataSource) =>
      Future.error(Exception('no video'));
}

Future<void> openSplash(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(harness(const SplashScreen()));
  await tester.pump();
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  setUp(() async {
    await setUpHarness();
    // The fake video stays at 0 s, so only the timer can move on.
    VideoPlayerPlatform.instance = FakeVideoPlayerPlatform();
  });

  test('safety net is just longer than the 8 s video', () {
    expect(maxSplashDuration, const Duration(seconds: 9));
  });

  testWidgets('logged in: video still playing at 8.9 s keeps the splash; '
      'Home after the 9 s safety net', (tester) async {
    await openSplash(tester);
    await tester.pump(const Duration(milliseconds: 8900));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(PanelListPage), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(PanelListPage), findsOneWidget);
    await leave(tester);
  });

  testWidgets('logged out: Login after the 9 s safety net', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', false);

    await openSplash(tester);
    await tester.pump(const Duration(seconds: 9));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    await leave(tester);
  });

  testWidgets('video can\'t load: moves on at once, no 9 s black screen', (
    tester,
  ) async {
    VideoPlayerPlatform.instance = BrokenVideoPlayerPlatform();
    await openSplash(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(PanelListPage), findsOneWidget);
    await leave(tester);
  });
}
