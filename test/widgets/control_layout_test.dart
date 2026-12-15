import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/features/mqtt/screens/mqtt_control_screen.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/main_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_fragment.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/input_controls_widget.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/output_controls_widget.dart';
import 'package:fog_gen_new/presentation/screens/more_settings/more_settings.dart';
import 'package:fog_gen_new/presentation/widgets/control/control_layout.dart';

import '../helpers/app_harness.dart';

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

Widget _plain(Widget child) => MaterialApp(
  home: Scaffold(
    body: ListView(padding: const EdgeInsets.all(16), children: [child]),
  ),
);

/// UI-2.4: one control layout for the SR1 and G4 dashboards.
void main() {
  setUp(setUpHarness);

  group('ControlHeader', () {
    Future<List<String>> pumpHeader(
      WidgetTester tester,
      ControlLink link, {
      bool sounder = true,
    }) async {
      final calls = <String>[];
      await tester.pumpWidget(
        _plain(
          ControlHeader(
            siteName: 'Bank',
            panelName: 'FogShield Pro',
            link: link,
            onConnectToggle: () => calls.add('toggle'),
            onSounderOff: sounder ? () => calls.add('sounder') : null,
          ),
        ),
      );
      return calls;
    }

    testWidgets('connected: DISCONNECT, green badge, both buttons work', (
      tester,
    ) async {
      final calls = await pumpHeader(tester, ControlLink.connected);
      expect(find.text('BANK'), findsOneWidget);
      expect(find.text('FogShield Pro'), findsOneWidget);
      expect(find.text('CONNECTED'), findsOneWidget);
      await tester.tap(find.text('DISCONNECT'));
      await tester.tap(find.text('SOUNDER OFF'));
      expect(calls, ['toggle', 'sounder']);
    });

    testWidgets('disconnected: CONNECT', (tester) async {
      final calls = await pumpHeader(tester, ControlLink.disconnected);
      expect(find.text('DISCONNECTED'), findsOneWidget);
      await tester.tap(find.text('CONNECT'));
      expect(calls, ['toggle']);
    });

    testWidgets('connecting / reconnecting: spinner, no toggle', (
      tester,
    ) async {
      for (final link in [ControlLink.connecting, ControlLink.reconnecting]) {
        final calls = await pumpHeader(tester, link);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('connect-toggle')),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('connect-toggle')));
        expect(calls, isEmpty, reason: '$link');
      }
    });

    testWidgets('waiting (cooldown): disabled WAITING…', (tester) async {
      final calls = await pumpHeader(tester, ControlLink.waiting);
      expect(find.text('WAITING…'), findsOneWidget);
      await tester.tap(find.text('WAITING…'));
      expect(calls, isEmpty);
    });

    testWidgets('no sounder callback → no Sounder off button', (tester) async {
      await pumpHeader(tester, ControlLink.connected, sounder: false);
      expect(find.text('SOUNDER OFF'), findsNothing);
    });

    testWidgets('long names fit a 320 px phone', (tester) async {
      _size(tester, const Size(320, 568));
      await tester.pumpWidget(
        _plain(
          ControlHeader(
            siteName: 'A very long bank branch name for the main site',
            panelName: 'FogShield Pro 4590 cu ft (MG4) with a long name',
            link: ControlLink.reconnecting,
            onConnectToggle: () {},
            onSounderOff: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('SOUNDER OFF and DISCONNECT show in full on a small phone '
        'with big text (no "…")', (tester) async {
      _size(tester, const Size(320, 568));
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.3),
          ),
          child: _plain(
            ControlHeader(
              siteName: 'TEST',
              panelName: 'FogShield Edge',
              link: ControlLink.connected,
              onConnectToggle: () {},
              onSounderOff: () {},
            ),
          ),
        ),
      );
      for (final label in ['SOUNDER OFF', 'DISCONNECT']) {
        final p = tester.renderObject<RenderParagraph>(find.text(label));
        expect(p.didExceedMaxLines, isFalse, reason: label);
        expect(
          tester.getRect(find.text(label)).right,
          lessThanOrEqualTo(320),
          reason: label,
        );
      }
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('ControlSection and ControlFooter', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      _plain(
        Column(
          children: [
            const ControlSection(title: 'Outputs', child: Text('body')),
            ControlFooter(
              onLogs: () => calls.add('logs'),
              onSettings: () => calls.add('settings'),
            ),
          ],
        ),
      ),
    );
    expect(find.text('OUTPUTS'), findsOneWidget);
    expect(find.text('body'), findsOneWidget);
    await tester.tap(find.text('LOGS'));
    await tester.tap(find.text('SETTINGS'));
    expect(calls, ['logs', 'settings']);
  });

  group('SR1 dashboard', () {
    testWidgets('disconnected: header, offline card, LOGS and SETTINGS', (
      tester,
    ) async {
      _size(tester, const Size(360, 800));
      await tester.pumpWidget(harness(MainScreen(panelData: testPanel())));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ControlHeader), findsOneWidget);
      expect(find.text('TEST SITE'), findsOneWidget);
      expect(find.byType(ControlFooter), findsOneWidget);
      expect(find.byType(ControlOffline), findsOneWidget);
      await _leave(tester);
    });

    testWidgets('LOGS opens the panel logs', (tester) async {
      _size(tester, const Size(360, 800));
      await tester.pumpWidget(harness(MainScreen(panelData: testPanel())));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('LOGS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(LogsScreen), findsOneWidget);
      await _leave(tester);
    });

    testWidgets('SETTINGS (not connected) opens More settings directly', (
      tester,
    ) async {
      _size(tester, const Size(360, 800));
      await tester.pumpWidget(harness(MainScreen(panelData: testPanel())));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('SETTINGS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(MoreSettingsScreen), findsOneWidget);
      await _leave(tester);
    });

    for (final size in const [Size(320, 568), Size(360, 640)]) {
      testWidgets('STATUS / INPUTS / OUTPUTS fit ${size.width.toInt()} px', (
        tester,
      ) async {
        _size(tester, size);
        final repo = SocketRepository();
        addTearDown(repo.stopAllActivity);
        await tester.pumpWidget(
          harness(
            Scaffold(
              body: ProviderScope(
                overrides: [currentSr1SocketProvider.overrideWithValue(repo)],
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    ControlSection(
                      title: 'Status',
                      child: PanelSR1Fragment(isUserEvent: false),
                    ),
                    ControlSection(
                      title: 'Inputs',
                      child: InputControlsWidget(),
                    ),
                    ControlSection(
                      title: 'Outputs',
                      child: OutputControlsWidget(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('STATUS'), findsOneWidget);
        expect(find.text('OUTPUTS'), findsOneWidget);
        await _leave(tester);
      });
    }

    testWidgets('FLUID: LOW shows when input 3 is ARM ALERT (008 reply)', (
      tester,
    ) async {
      _size(tester, const Size(360, 640));
      final repo = SocketRepository();
      addTearDown(repo.stopAllActivity);
      await tester.pumpWidget(
        harness(
          Scaffold(
            body: ProviderScope(
              overrides: [currentSr1SocketProvider.overrideWithValue(repo)],
              child: const InputControlsWidget(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final notifier = ProviderScope.containerOf(
        tester.element(find.byType(InputControlsWidget)),
      ).read(panelSR1Provider(repo).notifier);

      notifier.processReadResponseForTesting('S*008#001001*E');
      await tester.pump();
      expect(find.text('FLUID: LOW'), findsOneWidget);

      notifier.processReadResponseForTesting('S*008#000001*E');
      await tester.pump();
      expect(find.text('FLUID: NORMAL'), findsOneWidget);
      await _leave(tester);
    });
  });

  group('G4 dashboard', () {
    Widget g4() => MqttControlScreen(
      panelName: 'FogShield Pro 4590 cu ft (MG4)',
      panelId: '1001',
      imei: '861919084418721',
      passcode: '1234',
      siteName: 'Test Site',
      panelData: testPanel(imei: '861919084418721', type: '4GCOM'),
    );

    for (final size in const [Size(320, 568), Size(360, 800)]) {
      testWidgets('same header and footer as SR1 (${size.width.toInt()} px)', (
        tester,
      ) async {
        _size(tester, size);
        await tester.pumpWidget(harness(g4()));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.byType(ControlHeader), findsOneWidget);
        expect(find.text('TEST SITE'), findsOneWidget);
        expect(find.byType(ControlFooter), findsOneWidget);
        expect(find.text('SOUNDER OFF'), findsOneWidget);
        await _leave(tester);
      });
    }
  });
}
