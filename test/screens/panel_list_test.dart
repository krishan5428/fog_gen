import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/presentation/screens/account/account_hub_screen.dart';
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

  testWidgets(
    'header shows FogShield brand and device count; Add device floats '
    'bottom-right',
    (tester) async {
      await openList(tester);
      expect(find.text('FogShield'), findsOneWidget);
      expect(find.text('2 devices monitored'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      final header = tester.getRect(find.byKey(const ValueKey('home-header')));
      expect(header.left, 0);
      expect(header.right, 360);
      // Add device sits bottom-right (not in the header) and opens the type
      // picker.
      final add = find.byKey(const ValueKey('add-panel-btn'));
      expect(add, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-header')),
          matching: add,
        ),
        findsNothing,
      );
      expect(tester.getCenter(add).dx, greaterThan(180));
      expect(tester.getCenter(add).dy, greaterThan(header.bottom + 300));
      expect(find.text('Add device'), findsOneWidget);
      for (final card in tester.widgetList(find.byType(PanelCard))) {
        expect(
          tester.getTopLeft(find.byWidget(card)).dy,
          greaterThan(header.bottom),
        );
      }
      expect(find.byType(PanelCard), findsNWidgets(2));
      await leave(tester);
    },
  );

  testWidgets('bottom NavigationBar has Panels, Alerts, and Account tabs', (
    tester,
  ) async {
    await openList(tester);
    final nav = find.byType(NavigationBar);
    expect(nav, findsOneWidget);
    expect(
      find.descendant(of: nav, matching: find.text('Panels')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: nav, matching: find.text('Alerts')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: nav, matching: find.text('Account')),
      findsOneWidget,
    );

    await tester.tap(find.descendant(of: nav, matching: find.text('Account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AccountHubScreen), findsOneWidget);
    expect(find.text('Theme Mode'), findsOneWidget);

    await tester.tap(find.descendant(of: nav, matching: find.text('Panels')));
    await tester.pump();
    expect(find.byType(PanelCard), findsNWidgets(2));
    await leave(tester);
  });

  testWidgets('no panels → "No panels yet" and Add new panel CTA', (
    tester,
  ) async {
    await openList(tester, panels: 0);
    expect(find.text('No panels yet'), findsOneWidget);
    expect(find.text('ADD NEW PANEL'), findsOneWidget);
    expect(find.text('Security Command'), findsOneWidget);
    // Empty list: only the big empty-state button, no floating one.
    expect(find.byKey(const ValueKey('add-panel-btn')), findsNothing);
    await leave(tester);
  });

  testWidgets('cards carry icons, DETAILS pill and the model, no type tag', (
    tester,
  ) async {
    await openList(tester);
    final cards = find.byType(PanelCard);
    expect(
      find.descendant(of: cards, matching: find.text('IP/GSM')),
      findsNothing,
    );
    expect(find.descendant(of: cards, matching: find.text('4G')), findsNothing);
    expect(
      find.descendant(of: cards.at(0), matching: find.text('FogShield Pro')),
      findsOneWidget,
    );
    expect(find.text('DETAILS'), findsNWidgets(2));
    expect(
      find.descendant(of: cards, matching: find.byType(Icon)),
      findsWidgets,
    );
    await leave(tester);
  });

  testWidgets('Alerts tab badge: unread count, Mark read clears it; no '
      'second bell in the header', (tester) async {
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
    expect(find.byTooltip('Notifications'), findsNothing);
    final nav = find.byType(NavigationBar);
    expect(find.descendant(of: nav, matching: find.text('2')), findsOneWidget);

    await tester.tap(find.descendant(of: nav, matching: find.text('Alerts')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('Fogger triggered'), findsOneWidget);
    expect(find.text('Panic'), findsOneWidget);

    await tester.tap(find.text('Mark read'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Panels'),
      ),
    );
    await tester.pump();
    expect(find.descendant(of: nav, matching: find.text('2')), findsNothing);
    await leave(tester);
  });

  testWidgets('Account tab theme selector switches light and dark mode', (
    tester,
  ) async {
    await openList(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Account'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final darkScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(darkScaffold.backgroundColor, AppDarkPalette.page);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    final lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(lightScaffold.backgroundColor, AppPalette.page);

    await leave(tester);
  });

  testWidgets('card buttons: TRIGGER FOGGER in brand red, CONNECT in ink, '
      'ALARM RESET in green tint, SOUNDER OFF in amber tint', (tester) async {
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

    expect(bg('TRIGGER FOGGER'), AppPalette.brand);
    expect(bg('CONNECT'), AppPalette.ink);
    expect(bg('ALARM RESET'), AppPalette.successTint);
    expect(bg('SOUNDER OFF'), AppPalette.warningTint);
    await leave(tester);
  });
}
