import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/features/mqtt/widgets/g4_dashboard_sections.dart';
import 'package:fog_gen_new/presentation/screens/main/control_choice_dialog.dart';
import 'package:fog_gen_new/presentation/screens/main/main_viewmodel.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';
import 'package:fog_gen_new/presentation/screens/main/sr1_toasts.dart';
import 'package:toastification/toastification.dart';

import '../helpers/app_harness.dart';

/// UI-4.3: the parts split out of the G4 and SR1 dashboards.

Future<void> pumpPart(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    harness(
      Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [child]),
      ),
    ),
  );
  await tester.pump();
}

Color? textColor(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

void main() {
  setUp(setUpHarness);

  group('G4 status tiles', () {
    testWidgets('no signal: red text, no bar lit, red cross; mains off', (
      tester,
    ) async {
      await pumpPart(
        tester,
        const G4StatusTiles(
          signalStatus: 'NO SIGNAL',
          signalValue: 0,
          signalPercentage: 0,
          mainsOn: false,
        ),
      );
      expect(textColor(tester, 'NO SIGNAL'), AppPalette.danger);
      expect(find.byKey(const ValueKey('g4-bar-0-off')), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Mains OFF'), findsOneWidget);
      expect(textColor(tester, 'Mains OFF'), AppPalette.warning);
      expect(find.byIcon(Icons.battery_alert), findsWidgets);
    });

    testWidgets('3 bars: three lit, fourth not, no cross; mains on', (
      tester,
    ) async {
      await pumpPart(
        tester,
        const G4StatusTiles(
          signalStatus: 'GOOD',
          signalValue: 3,
          signalPercentage: 75,
          mainsOn: true,
        ),
      );
      for (final i in [0, 1, 2]) {
        expect(find.byKey(ValueKey('g4-bar-$i-on')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('g4-bar-3-off')), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      expect(textColor(tester, 'GOOD'), AppPalette.success);
      expect(find.text('Mains ON'), findsOneWidget);
      expect(find.byIcon(Icons.power), findsWidgets);
    });
  });

  testWidgets('G4 zones: four cards in order; FIRE badge is red', (
    tester,
  ) async {
    await pumpPart(
      tester,
      const G4ZoneGrid(
        names: ['Kitchen', 'Store', 'Office', 'Hall'],
        statuses: ['NORMAL', 'FIRE', 'NORMAL', 'NORMAL'],
      ),
    );
    final titles = tester
        .widgetList<G4ZoneCard>(find.byType(G4ZoneCard))
        .map((c) => '${c.title}:${c.status}')
        .toList();
    expect(titles, [
      'Kitchen:NORMAL',
      'Store:FIRE',
      'Office:NORMAL',
      'Hall:NORMAL',
    ]);
    expect(textColor(tester, 'FIRE'), Colors.white);
    final normal = tester.widgetList<Text>(find.text('NORMAL'));
    expect(normal.map((t) => t.style?.color).toSet(), {AppPalette.success});
  });

  testWidgets('G4 outputs: each button calls its own action', (tester) async {
    final taps = <String>[];
    await pumpPart(
      tester,
      G4OutputButtons(
        onAlarmReset: () => taps.add('reset'),
        onTriggerFogger: () => taps.add('fogger'),
      ),
    );
    await tester.tap(find.text('ALARM RESET'));
    await tester.tap(find.text('TRIGGER FOGGER'));
    expect(taps, ['reset', 'fogger']);
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('G4 parts fit a ${width.toInt()} px phone', (tester) async {
      await pumpPart(
        tester,
        Column(
          children: [
            const G4StatusTiles(
              signalStatus: 'NO SIGNAL',
              signalValue: 0,
              signalPercentage: 100,
              mainsOn: true,
            ),
            const G4ZoneGrid(
              names: ['A very long zone name here', 'Zone 2', 'Zone 3', 'Z4'],
              statuses: ['FIRE', 'NORMAL', 'NORMAL', 'NORMAL'],
            ),
            G4OutputButtons(onAlarmReset: () {}, onTriggerFogger: () {}),
          ],
        ),
        size: Size(width, 640),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ControlChoiceDialog: action closes it, then runs; Cancel '
      'only closes', (tester) async {
    var ran = 0;
    await pumpPart(tester, const SizedBox());
    final context = tester.element(find.byType(ListView));
    Future<void> open() async {
      showDialog(
        context: context,
        builder: (_) => ControlChoiceDialog(
          title: 'Session Timeout',
          message: 'Inactive',
          actionLabel: 'Stay Connected',
          onAction: () => ran++,
        ),
      );
      await tester.pumpAndSettle();
    }

    await open();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(ControlChoiceDialog), findsNothing);
    expect(ran, 0);

    await open();
    await tester.tap(find.text('Stay Connected'));
    await tester.pumpAndSettle();
    expect(find.byType(ControlChoiceDialog), findsNothing);
    expect(ran, 1);
  });

  group('SR1 toasts', () {
    test('main events: dialogs and none show no toast', () {
      for (final e in [
        MainViewEvent.none,
        MainViewEvent.showAlreadyConnectedDialog,
        MainViewEvent.showInactivityWarningDialog,
        MainViewEvent.dismissInactivityDialog,
      ]) {
        expect(toastForMainEvent(e), isNull, reason: e.name);
      }
      expect(
        toastForMainEvent(MainViewEvent.showConnectionFailedToast)!.title,
        'Connection Failed',
      );
      expect(
        toastForMainEvent(MainViewEvent.showDisconnectedToast)!.type,
        ToastificationType.warning,
      );
    });

    test('every panel event that showed a toast still does', () {
      const silent = {
        PanelSR1ViewEvent.none,
        PanelSR1ViewEvent.showInputStatusUpdatedToast,
        PanelSR1ViewEvent.showConnectionLostWarning,
        PanelSR1ViewEvent.showOutputStatusUpdatedToast,
      };
      final data = {
        'zoneNumber': 1,
        'enabled': true,
        'activated': true,
        'inputNumber': 1,
      };
      for (final e in PanelSR1ViewEvent.values) {
        final spec = toastForPanelEvent(e, data);
        if (silent.contains(e)) {
          expect(spec, isNull, reason: e.name);
        } else {
          expect(spec, isNotNull, reason: e.name);
        }
      }
    });

    test('zone toggle wording: zone 2 is the fogger', () {
      String d(int zone, bool on) => toastForPanelEvent(
        PanelSR1ViewEvent.showZoneToggleSuccessToast,
        {'zoneNumber': zone, 'enabled': on},
      )!.description;
      expect(d(2, false), 'Fogger (Zone 2) has been DISABLED.');
      expect(d(3, true), 'Fire Zone 3 has been ENABLED.');
      expect(
        toastForPanelEvent(PanelSR1ViewEvent.showZoneToggleSuccessToast, null),
        isNull,
      );
    });

    test('input pulse names inputs 1–4, others by number', () {
      String t(int n) => toastForPanelEvent(
        PanelSR1ViewEvent.showInputPulseSuccessToast,
        {'inputNumber': n},
      )!.title;
      expect([1, 2, 3, 4, 7].map(t).toList(), [
        'Panic Alarm Pulsed',
        'Fogger Status Pulsed',
        'Low Fluid Reset Pulsed',
        'System Error Reset Pulsed',
        'Input 7 Pulsed',
      ]);
    });

    test('admin status: activated vs deactivated', () {
      ToastSpec a(bool? on) => toastForPanelEvent(
        PanelSR1ViewEvent.showAdminStatusUpdatedToast,
        on == null ? null : {'activated': on},
      )!;
      expect(a(true).title, 'Panel Activated');
      expect(a(false).title, 'Panel Deactivated');
      expect(a(null).title, 'Panel Deactivated');
    });
  });
}
