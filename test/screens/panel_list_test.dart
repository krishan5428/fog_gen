import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/constants/app_colors.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/presentation/screens/notifications/notifications_screen.dart';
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

  testWidgets('header shows Home only, no panel count', (tester) async {
    await openList(tester);
    expect(find.text('Home'), findsOneWidget);
    expect(find.textContaining('panels'), findsNothing);
    // The dark FogShield bar, full width, with the logo once.
    expect(find.byType(Image), findsOneWidget);
    final header = tester.getRect(find.byKey(const ValueKey('app-bar')));
    expect(header.left, 0);
    expect(header.right, 360);
    expect(
      tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
      AppColors.colorPrimary,
    );
    for (final card in tester.widgetList(find.byType(PanelCard))) {
      expect(
        tester.getTopLeft(find.byWidget(card)).dy,
        greaterThan(header.bottom),
      );
    }
    expect(find.byType(PanelCard), findsNWidgets(2));
    await leave(tester);
  });

  testWidgets('Add new panel is pinned at the bottom, below the list', (
    tester,
  ) async {
    await openList(tester);
    final add = find.text('Add new panel');
    expect(add, findsOneWidget);
    // Bottom bar: lower than every card, and inside the bottom area.
    final addY = tester.getCenter(add).dy;
    for (final card in tester.widgetList(find.byType(PanelCard))) {
      expect(addY, greaterThan(tester.getBottomLeft(find.byWidget(card)).dy));
    }
    expect(addY, greaterThan(800 - 100));
    await leave(tester);
  });

  testWidgets('no panels → "No panels yet" and the bottom add button', (
    tester,
  ) async {
    await openList(tester, panels: 0);
    expect(find.text('No panels yet'), findsOneWidget);
    expect(find.text('Add new panel'), findsOneWidget);
    expect(find.textContaining('0 panel'), findsNothing);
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

  testWidgets('cards show site and model only, no IP / 4G tag', (tester) async {
    await openList(tester);
    final cards = find.byType(PanelCard);
    expect(find.descendant(of: cards, matching: find.text('IP')), findsNothing);
    expect(find.descendant(of: cards, matching: find.text('4G')), findsNothing);
    expect(
      find.descendant(of: cards.at(0), matching: find.text('FogShield Pro')),
      findsOneWidget,
    );
    await leave(tester);
  });

  testWidgets('header: one AppBar, menu opens the drawer', (tester) async {
    await openList(tester);
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byType(Drawer), findsNothing);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Drawer), findsOneWidget);
    await leave(tester);
  });

  testWidgets('bell (top right): unread count, opens Notifications, '
      'which marks them read', (tester) async {
    for (final (id, body) in [('a', 'Fogger triggered'), ('b', 'Panic')]) {
      await AlertInbox.save(
        AlertItem(
          id: id,
          title: 'Alert — Test Site',
          body: body,
          panelId: '',
          time: DateTime(2026, 12, 1, 10),
        ),
        userId: 3,
      );
    }
    await openList(tester);
    final bell = find.byTooltip('Notifications');
    expect(bell, findsOneWidget);
    final bar = tester.getRect(find.byKey(const ValueKey('app-bar')));
    expect(tester.getCenter(bell).dx, greaterThan(bar.center.dx));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('bell-badge')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    await tester.tap(bell);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('Fogger triggered'), findsOneWidget);
    expect(find.text('Panic'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('bell-badge')), findsNothing);
    await leave(tester);
  });

  testWidgets('card buttons: one accent only — TRIGGER FOGGER in brand red, '
      'the other three the same neutral', (tester) async {
    await openList(tester);
    final card = find.byType(PanelCard).first;
    Color bg(String label) {
      final b = tester.widget<FilledButton>(
        find.ancestor(
          of: find.descendant(of: card, matching: find.text(label)),
          matching: find.byType(FilledButton),
        ),
      );
      return b.style!.backgroundColor!.resolve({})!;
    }

    expect(bg('TRIGGER FOGGER'), AppColors.brandRed);
    final neutral = bg('ALARM RESET');
    expect(bg('SOUNDER OFF'), neutral);
    expect(bg('CONNECT'), neutral);
    expect(neutral, isNot(AppColors.brandRed));
    await leave(tester);
  });
}
