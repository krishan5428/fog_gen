import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/widgets/panel_item.dart';

import '../helpers/app_harness.dart';

Future<void> openList(WidgetTester tester, {int panels = 2}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    harness(
      const PanelListPage(),
      panels: [
        for (var i = 0; i < panels; i++)
          i.isEven
              ? testPanel()
              : testPanel(
                  name: 'FogShield Pro 4590 cu ft (MG4)',
                  type: '4GCOM',
                  imei: '861919084418721',
                ),
      ],
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  setUp(setUpHarness);

  testWidgets('app bar shows Home and how many panels there are', (
    tester,
  ) async {
    await openList(tester);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Your Panels'), findsOneWidget);
    expect(find.text('2 panels'), findsOneWidget);
    expect(find.byType(PanelCard), findsNWidgets(2));
    await leave(tester);
  });

  testWidgets('one panel → "1 panel"', (tester) async {
    await openList(tester, panels: 1);
    expect(find.text('1 panel'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('ADD NEW PANEL is pinned at the bottom, below the list', (
    tester,
  ) async {
    await openList(tester);
    final add = find.text('ADD NEW PANEL');
    expect(add, findsOneWidget);
    // Bottom bar: lower than every card, and inside the bottom area.
    final addY = tester.getCenter(add).dy;
    for (final card in tester.widgetList(find.byType(PanelCard))) {
      expect(addY, greaterThan(tester.getBottomLeft(find.byWidget(card)).dy));
    }
    expect(addY, greaterThan(800 - 100));
    await leave(tester);
  });

  testWidgets('no panels → "No panels yet" and the bottom ADD button', (
    tester,
  ) async {
    await openList(tester, panels: 0);
    expect(find.text('No panels yet'), findsOneWidget);
    expect(find.text('ADD NEW PANEL'), findsOneWidget);
    expect(find.text('0 panels'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('cards and buttons carry no icons; DETAILS is text only', (
    tester,
  ) async {
    await openList(tester);
    for (final card in tester.widgetList(find.byType(PanelCard))) {
      expect(
        find.descendant(of: find.byWidget(card), matching: find.byType(Icon)),
        findsNothing,
      );
    }
    expect(find.text('DETAILS'), findsNWidgets(2));
    await leave(tester);
  });

  testWidgets('each card has a text tag: IP for IP panels, 4G for G4', (
    tester,
  ) async {
    await openList(tester);
    final cards = find.byType(PanelCard);
    expect(
      find.descendant(of: cards.at(0), matching: find.text('IP')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: cards.at(1), matching: find.text('4G')),
      findsOneWidget,
    );
    await leave(tester);
  });

  testWidgets('modern header: no separate app bar strip, menu opens the drawer', (
    tester,
  ) async {
    await openList(tester);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(Drawer), findsNothing);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Drawer), findsOneWidget);
    await leave(tester);
  });
}
