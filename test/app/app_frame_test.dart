import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/app_frame.dart';
import 'package:fog_gen_new/features/mqtt/screens/mqtt_control_screen.dart';
import 'package:fog_gen_new/presentation/screens/add_vendor.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/main/main_screen.dart';
import 'package:fog_gen_new/presentation/screens/notifications/notifications_screen.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';

import '../helpers/app_harness.dart';

void _screen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

/// What a screen inside the frame sees.
class _Probe extends StatelessWidget {
  const _Probe();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      body: Text(
        'w=${mq.size.width.round()} '
        't=${mq.textScaler.scale(10).toStringAsFixed(1)}',
      ),
    );
  }
}

/// UI-2.5: tablet column (500 px) and text scale clamp (0.9–1.15).
void main() {
  setUp(setUpHarness);

  group('text scale is clamped', () {
    for (final (system, seen) in [
      (0.5, '9.0'), // 0.9 × 10
      (1.0, '10.0'),
      (1.1, '11.0'),
      (2.0, '11.5'), // 1.15 × 10
    ]) {
      testWidgets('system $system → ${double.parse(seen) / 10}', (
        tester,
      ) async {
        _screen(tester, const Size(360, 800), textScale: system);
        await tester.pumpWidget(harness(const _Probe()));
        expect(find.text('w=360 t=$seen'), findsOneWidget);
      });
    }
  });

  testWidgets('phone: full width, no column', (tester) async {
    _screen(tester, const Size(412, 915));
    await tester.pumpWidget(harness(const _Probe()));
    expect(find.text('w=412 t=10.0'), findsOneWidget);
    expect(find.byKey(const ValueKey('app-frame-column')), findsNothing);
  });

  testWidgets('tablet: centred 500 px column; screens and ScreenUtil see 500', (
    tester,
  ) async {
    _screen(tester, const Size(1024, 768));
    await tester.pumpWidget(harness(const _Probe()));
    final column = find.byKey(const ValueKey('app-frame-column'));
    expect(tester.getSize(column).width, kMaxContentWidth);
    expect(tester.getCenter(column).dx, 512);
    expect(find.text('w=500 t=10.0'), findsOneWidget);
    expect(ScreenUtil().screenWidth, kMaxContentWidth);
  });

  // Main screens on tablets (portrait + landscape) with large system text.
  final screens = <String, Widget Function()>{
    'Login': () => const LoginScreen(),
    'Home': () => const PanelListPage(),
    'Notifications': () => const NotificationsScreen(panels: []),
    'Add vendor': () => const AddVendorPage(),
    'SR1 dashboard': () => MainScreen(panelData: testPanel()),
    'G4 dashboard': () => MqttControlScreen(
      panelName: 'FogShield Pro 4590 cu ft (MG4)',
      panelId: '1001',
      imei: '861919084418721',
      passcode: '1234',
      siteName: 'Test Site',
      panelData: testPanel(imei: '861919084418721', type: '4GCOM'),
    ),
  };
  for (final size in const [Size(800, 1280), Size(1280, 800)]) {
    screens.forEach((name, make) {
      testWidgets('$name on ${size.width.toInt()}x${size.height.toInt()} '
          'with large text', (tester) async {
        _screen(tester, size, textScale: 1.5);
        await tester.pumpWidget(
          harness(make(), panels: [testPanel(accNo: '1')]),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        final scaffold = find.byType(Scaffold).first;
        expect(tester.getSize(scaffold).width, kMaxContentWidth);
        await _leave(tester);
      });
    });
  }
}
