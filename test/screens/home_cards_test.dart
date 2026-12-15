import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/core/utils/time_ago.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/widgets/panel_item.dart';

import '../helpers/app_harness.dart';

Future<void> _open(
  WidgetTester tester,
  List<PanelData> panels, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(harness(const PanelListPage(), panels: panels));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

Future<void> _alert(
  String id,
  String panelId,
  String body,
  DateTime time, {
  bool read = false,
}) => AlertInbox.save(
  AlertItem(
    id: id,
    title: 'Alert',
    body: body,
    panelId: panelId,
    time: time,
    isRead: read,
  ),
  userId: 3,
);

/// Home: cards show site + model and 4 buttons; one Filter button opens a
/// sheet (site + connection); filtered empty state.
void main() {
  setUp(setUpHarness);

  group('timeAgo', () {
    final now = DateTime(2026, 12, 10, 15, 0);
    final cases = {
      DateTime(2026, 12, 10, 14, 59, 30): 'just now',
      DateTime(2026, 12, 10, 14, 55): '5 min ago',
      DateTime(2026, 12, 10, 12, 0): '3 h ago',
      DateTime(2026, 12, 9, 23, 0): 'yesterday',
      DateTime(2026, 12, 6, 9, 0): '4 days ago',
      DateTime(2026, 11, 2, 9, 0): '2 Nov',
      DateTime(2025, 11, 2, 9, 0): '2 Nov 2025',
    };
    cases.forEach((time, text) {
      test(text, () => expect(timeAgo(time, now: now), text));
    });
  });

  test('latestByPanel keeps the newest per panel, skips blank ids', () {
    AlertItem item(String id, String panel, int hour) => AlertItem(
      id: id,
      title: 't',
      body: id,
      panelId: panel,
      time: DateTime(2026, 12, 10, hour),
    );
    final latest = AlertInbox.latestByPanel([
      item('a-old', 'A', 9),
      item('a-new', 'A', 11),
      item('b', 'B', 10),
      item('none', '', 12),
    ]);
    expect(latest.keys, unorderedEquals(['A', 'B']));
    expect(latest['A']!.body, 'a-new');
  });

  testWidgets('card: site name, then only the model; no alert line, no '
      'type tag; notifications bell in top-right header', (tester) async {
    // Even with an alert on this phone, the card shows no alert line yet.
    await _alert('1', '1001', 'Fogger triggered', DateTime.now());
    await _open(tester, [
      testPanel(accNo: '1001'),
      testPanel(accNo: '1002', id: 2),
    ]);
    final cards = find.byType(PanelCard);
    expect(cards, findsNWidgets(2));
    final model = tester.widget<Text>(
      find.descendant(
        of: cards.at(0),
        matching: find.byKey(const ValueKey('panel-model')),
      ),
    );
    expect(model.data, testPanel().panelName);
    for (final gone in ['No alerts yet', 'IP/GSM', '4G']) {
      expect(
        find.descendant(of: cards, matching: find.text(gone)),
        findsNothing,
      );
    }
    expect(find.textContaining('Last alert'), findsNothing);
    final header = find.byKey(const ValueKey('home-header'));
    final bell = find.byKey(const ValueKey('notifications-btn'));
    expect(find.descendant(of: header, matching: bell), findsOneWidget);
    expect(tester.getCenter(bell).dx, greaterThan(180));
    for (final label in [
      'ALARM RESET',
      'TRIGGER FOGGER',
      'SOUNDER OFF',
      'CONNECT',
    ]) {
      expect(find.text(label), findsNWidgets(2));
    }
    await _leave(tester);
  });

  testWidgets('one site, one type → no filter button', (tester) async {
    await _open(tester, [testPanel(), testPanel(id: 2)]);
    expect(find.byKey(const ValueKey('filter-btn')), findsNothing);
    expect(find.byKey(const ValueKey('active-filter')), findsNothing);
    await _leave(tester);
  });

  testWidgets('filter sheet: pick a site → Apply filters the list, shows '
      'the active line and badge; Clear shows all', (tester) async {
    await _open(tester, [
      testPanel(site: 'Bank', accNo: '1'),
      testPanel(site: 'Office', accNo: '2', id: 2),
    ]);
    expect(find.byType(PanelCard), findsNWidgets(2));

    // Filter lives below the header (not inside home-header).
    final filterBtn = find.byKey(const ValueKey('filter-btn'));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-header')),
        matching: filterBtn,
      ),
      findsNothing,
    );
    expect(
      tester.getTopLeft(filterBtn).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.byKey(const ValueKey('home-header'))).dy,
      ),
    );

    await tester.tap(filterBtn);
    await tester.pumpAndSettle();
    expect(find.text('Filter panels'), findsOneWidget);
    // Only one panel type → no connection choice.
    expect(find.byKey(const ValueKey('filter-type')), findsNothing);
    // A line between site rows (none above "All sites").
    Finder keyed(String prefix) => find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(prefix),
    );
    final rows = keyed('filter-site-').evaluate().length;
    expect(rows, greaterThan(1));
    expect(keyed('filter-divider-'), findsNWidgets(rows - 1));
    await tester.tap(find.byKey(const ValueKey('filter-site-Office')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('filter-apply')));
    await tester.pumpAndSettle();

    expect(find.byType(PanelCard), findsOneWidget);
    expect(find.text('OFFICE'), findsOneWidget);
    expect(find.text('BANK'), findsNothing);
    expect(find.text('Showing: Office'), findsOneWidget);
    final badge = tester.widget<Badge>(
      find.byKey(const ValueKey('filter-badge')),
    );
    expect(badge.isLabelVisible, isTrue);

    await tester.tap(find.byKey(const ValueKey('filter-clear')));
    await tester.pump();
    expect(find.byType(PanelCard), findsNWidgets(2));
    expect(find.byKey(const ValueKey('active-filter')), findsNothing);
    await _leave(tester);
  });

  testWidgets('filter sheet: connection type + Reset', (tester) async {
    await _open(tester, [
      testPanel(site: 'Bank', accNo: '1'),
      testPanel(
        site: 'Bank',
        accNo: '2',
        id: 2,
        type: '4GCOM',
        imei: '861919084418721',
      ),
    ]);
    await tester.tap(find.byKey(const ValueKey('filter-btn')));
    await tester.pumpAndSettle();
    // One site → no site list, only the connection choice.
    expect(find.byKey(const ValueKey('filter-site-all')), findsNothing);
    await tester.tap(find.text('4G'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('filter-apply')));
    await tester.pumpAndSettle();
    expect(find.byType(PanelCard), findsOneWidget);
    expect(find.text('Showing: 4G'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('filter-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('IP / GSM'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('filter-apply')));
    await tester.pumpAndSettle();
    expect(find.byType(PanelCard), findsOneWidget);
    expect(find.text('Showing: IP / GSM'), findsOneWidget);
    expect(find.text('FogShield Pro'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('filter-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-reset')));
    await tester.pumpAndSettle();
    expect(find.byType(PanelCard), findsNWidgets(2));
    await _leave(tester);
  });

  testWidgets('closing the sheet without Apply keeps the list', (tester) async {
    await _open(tester, [
      testPanel(site: 'Bank', accNo: '1'),
      testPanel(site: 'Office', accNo: '2', id: 2),
    ]);
    await tester.tap(find.byKey(const ValueKey('filter-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-site-Office')));
    await tester.pump();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(PanelCard), findsNWidgets(2));
    await _leave(tester);
  });

  testWidgets('filter that hides every panel → "No panels here" + Show all', (
    tester,
  ) async {
    await _open(tester, [
      testPanel(site: 'Bank', accNo: '1'),
      testPanel(site: 'Office', accNo: '2', id: 2, type: '4GCOM'),
    ]);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PanelListUI)),
      listen: false,
    );
    container.read(siteFilterProvider.notifier).setFilter('Bank');
    container.read(panelTypeFilterProvider.notifier).setFilter('4GCOM');
    await tester.pump();
    expect(find.text('No panels here'), findsOneWidget);
    expect(find.text('No panels yet'), findsNothing);

    await tester.tap(find.text('SHOW ALL'));
    await tester.pump();
    expect(find.byType(PanelCard), findsNWidgets(2));
    expect(container.read(siteFilterProvider), isNull);
    expect(container.read(panelTypeFilterProvider), 'ALL');
    await _leave(tester);
  });

  testWidgets('alert for a panel on another site still opens its logs', (
    tester,
  ) async {
    await _alert('1', '2', 'Fogger triggered', DateTime.now());
    await _open(tester, [
      testPanel(site: 'Bank', accNo: '1'),
      testPanel(site: 'Office', accNo: '2', id: 2),
    ]);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PanelListUI)),
      listen: false,
    );
    container.read(siteFilterProvider.notifier).setFilter('Bank');
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('notifications-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fogger triggered'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(LogsScreen), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('long alert text and site names fit a 320 px phone', (
    tester,
  ) async {
    await _alert(
      '1',
      '1',
      'Fogger triggered at the main entrance of the north building',
      DateTime.now(),
    );
    await _open(tester, [
      testPanel(site: 'Very Long Bank Branch Name Number One', accNo: '1'),
      testPanel(site: 'Another Long Office Site', accNo: '2', id: 2),
      testPanel(site: 'Warehouse', accNo: '3', id: 3),
    ], size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    expect(find.byType(PanelCard), findsWidgets);
    await _leave(tester);
  });

  testWidgets('G4 card confirm dialogs omit SEND SMS wording', (tester) async {
    await _open(tester, [
      testPanel(
        site: 'G4 Site',
        accNo: '1001',
        type: '4GCOM',
        imei: '861919084418721',
      ),
    ]);

    await tester.tap(find.text('ALARM RESET'));
    await tester.pumpAndSettle();
    expect(
      find.text('Are you sure you want to reset the alarm?'),
      findsOneWidget,
    );
    expect(find.textContaining('SEND SMS'), findsNothing);
    await tester.tap(find.text('NO'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SOUNDER OFF'));
    await tester.pumpAndSettle();
    expect(
      find.text('Are you sure you want to turn off the sounder?'),
      findsOneWidget,
    );
    expect(find.textContaining('SEND SMS'), findsNothing);
    await tester.tap(find.text('NO'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await _leave(tester);
  });
}
