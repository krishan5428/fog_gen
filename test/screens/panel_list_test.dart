import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/theme_provider.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/presentation/screens/account/account_hub_screen.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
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
    'header shows FogShield brand and device count; Add new device white card '
    'sits fixed at the bottom',
    (tester) async {
      await openList(tester);
      expect(find.text('FogShield'), findsOneWidget);
      expect(find.text('2 devices monitored'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      final header = tester.getRect(find.byKey(const ValueKey('home-header')));
      expect(header.left, 0);
      expect(header.right, 360);
      expect(find.byType(FloatingActionButton), findsNothing);
      for (final card in tester.widgetList(find.byType(PanelCard))) {
        expect(
          tester.getTopLeft(find.byWidget(card)).dy,
          greaterThan(header.bottom),
        );
      }
      expect(find.byType(PanelCard), findsNWidgets(2));

      final add = find.byKey(const ValueKey('add-panel-btn'));
      expect(add, findsOneWidget);
      expect(find.text('Add new device'), findsOneWidget);
      final addMaterial = tester.widget<Material>(
        find.descendant(of: add, matching: find.byType(Material)).first,
      );
      expect(addMaterial.color, AppPalette.surface);
      expect(tester.getRect(add).top, greaterThan(680));
      await leave(tester);
    },
  );

  testWidgets(
    'no bottom NavigationBar; top-right Account avatar opens AccountHubScreen',
    (tester) async {
      await openList(tester);
      expect(find.byType(NavigationBar), findsNothing);

      final header = find.byKey(const ValueKey('home-header'));
      final bell = find.byKey(const ValueKey('notifications-btn'));
      final account = find.byKey(const ValueKey('account-btn'));
      expect(find.descendant(of: header, matching: account), findsOneWidget);
      expect(
        tester.getCenter(account).dx,
        greaterThan(tester.getCenter(bell).dx),
      );

      await tester.tap(account);
      await tester.pumpAndSettle();
      expect(find.byType(AccountHubScreen), findsOneWidget);
      expect(find.text('Theme Mode'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountHubScreen), findsNothing);
      expect(find.byType(PanelCard), findsNWidgets(2));
      await leave(tester);
    },
  );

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

  testWidgets('Notification bell sits top-right in header with unread badge; '
      'opening clears it', (tester) async {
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
    final header = find.byKey(const ValueKey('home-header'));
    final bell = find.byKey(const ValueKey('notifications-btn'));
    final account = find.byKey(const ValueKey('account-btn'));
    expect(find.descendant(of: header, matching: bell), findsOneWidget);
    expect(tester.getCenter(bell).dx, greaterThan(240));
    expect(
      tester.getCenter(account).dx,
      greaterThan(tester.getCenter(bell).dx),
    );
    expect(
      find.descendant(of: header, matching: find.text('2')),
      findsOneWidget,
    );

    await tester.tap(bell);
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('Fogger triggered'), findsOneWidget);
    expect(find.text('Panic'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: header, matching: find.text('2')), findsNothing);
    await leave(tester);
  });

  testWidgets('Account screen theme selector switches light and dark mode', (
    tester,
  ) async {
    await openList(tester);
    await tester.tap(find.byKey(const ValueKey('account-btn')));
    await tester.pumpAndSettle();

    final accountScaffold = find.descendant(
      of: find.byType(AccountHubScreen),
      matching: find.byType(Scaffold),
    );

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Scaffold>(accountScaffold).backgroundColor,
      AppDarkPalette.page,
    );

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Scaffold>(accountScaffold).backgroundColor,
      AppPalette.page,
    );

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
    expect(bg('LOGS'), AppPalette.surfaceMuted);
    await leave(tester);
  });

  testWidgets('dark: CONNECT is a blue tint, not a white block; header sits '
      'on the page', (tester) async {
    ThemeModeNotifier.defaultOverride = ThemeMode.dark;
    await openList(tester);
    final card = find.byType(PanelCard).first;
    final connect = tester.widget<FilledButton>(
      find.ancestor(
        of: find.descendant(of: card, matching: find.text('CONNECT')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(
      connect.style!.backgroundColor!.resolve({}),
      AppDarkPalette.infoTint,
    );
    expect(connect.style!.foregroundColor!.resolve({}), AppDarkPalette.info);
    final band = tester.widget<Container>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('home-header')),
            matching: find.byType(Container),
          )
          .last,
    );
    expect((band.decoration! as BoxDecoration).color, AppDarkPalette.page);
    await leave(tester);
  });

  testWidgets('card LOGS shortcut opens LogsScreen', (tester) async {
    await openList(tester);
    await tester.tap(find.byKey(const ValueKey('panel-logs-btn')).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(LogsScreen), findsOneWidget);
    await leave(tester);
  });

  testWidgets(
    'search bar appears when panels exist, filters by query, and clears',
    (tester) async {
      await openList(tester, panels: 0);
      expect(find.byKey(const ValueKey('panel-search-field')), findsNothing);
      await leave(tester);

      await openList(tester, panels: 2);
      final searchBox = find.byKey(const ValueKey('panel-search-field'));
      final filterBtn = find.byKey(const ValueKey('filter-btn'));
      expect(searchBox, findsOneWidget);
      expect(filterBtn, findsOneWidget);
      final searchRect = tester.getRect(searchBox);
      final filterRect = tester.getRect(filterBtn);
      expect((searchRect.center.dy - filterRect.center.dy).abs(), lessThan(4));
      expect(filterRect.left, greaterThan(searchRect.right));
      expect(searchRect.width, greaterThan(filterRect.width * 5));
      await leave(tester);

      await tester.pumpWidget(
        harness(
          const PanelListPage(),
          panels: [
            testPanel(site: 'Alpha Bank', accNo: '1'),
            testPanel(site: 'Beta Office', accNo: '2', id: 2),
            testPanel(site: 'Gamma Store', accNo: '3', id: 3),
            testPanel(
              site: 'Delta Vault',
              accNo: '4',
              id: 4,
              name: 'FogShield Pro 4590 cu ft (MG4)',
              type: '4GCOM',
              imei: '861919084418721',
            ),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      final searchField = find.byKey(const ValueKey('panel-search-field'));
      expect(searchField, findsOneWidget);

      await tester.enterText(searchField, 'Delta');
      await tester.pump();
      expect(find.byType(PanelCard), findsOneWidget);
      expect(find.text('DELTA VAULT'), findsOneWidget);

      await tester.enterText(searchField, 'Nonexistent');
      await tester.pump();
      expect(find.text('No panels here'), findsOneWidget);

      await tester.tap(find.text('SHOW ALL'));
      await tester.pump();
      expect(find.text('ALPHA BANK'), findsOneWidget);
      expect(tester.widget<TextField>(searchField).controller!.text, isEmpty);
      await tester.scrollUntilVisible(
        find.text('DELTA VAULT'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('DELTA VAULT'), findsOneWidget);
      await leave(tester);
    },
  );

  testWidgets(
    'header stays put; Add new device hides while scrolling down and comes '
    'back on scroll up',
    (tester) async {
      await openList(tester, panels: 6);
      final header = find.byKey(const ValueKey('home-header'));
      final add = find.byKey(const ValueKey('add-panel-btn'));
      final beforeHeader = tester.getRect(header);
      final beforeAdd = tester.getRect(add);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getRect(header), beforeHeader);
      expect(add, findsNothing);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(add, findsOneWidget);
      expect(tester.getRect(add), beforeAdd);
      await leave(tester);
    },
  );

  testWidgets('scrolling the list closes the search keyboard', (tester) async {
    await openList(tester, panels: 2);
    final list = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
    expect(
      list.keyboardDismissBehavior,
      ScrollViewKeyboardDismissBehavior.onDrag,
    );
    await leave(tester);
  });
}
