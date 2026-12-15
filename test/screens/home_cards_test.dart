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

/// UI-2.3 Home: "Last alert" line on cards, site chips, filtered empty
/// state. Cards keep their 4 buttons, no icons, no type tag.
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

  testWidgets('card shows the newest alert for its panel, others "No alerts '
      'yet"; unread gets a dot', (tester) async {
    final now = DateTime.now();
    await _alert('1', '1001', 'Old one', now.subtract(const Duration(days: 2)));
    await _alert(
      '2',
      '1001',
      'Fogger triggered',
      now.subtract(const Duration(hours: 2)),
    );
    await _open(tester, [
      testPanel(accNo: '1001'),
      testPanel(accNo: '1002', id: 2),
    ]);

    final cards = find.byType(PanelCard);
    expect(
      find.descendant(
        of: cards.at(0),
        matching: find.text('Last alert · 2 h ago · Fogger triggered'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: cards.at(0),
        matching: find.byKey(const ValueKey('unread-dot')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: cards.at(1), matching: find.text('No alerts yet')),
      findsOneWidget,
    );
    // Still the 4 action buttons + flagship type pills and icons.
    for (final label in [
      'ALARM RESET',
      'TRIGGER FOGGER',
      'SOUNDER OFF',
      'CONNECT',
    ]) {
      expect(find.text(label), findsNWidgets(2));
    }
    expect(
      find.descendant(of: cards, matching: find.text('IP/GSM')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: cards, matching: find.byType(Icon)),
      findsWidgets,
    );
    await _leave(tester);
  });

  testWidgets('read alert: no dot', (tester) async {
    await _alert(
      '1',
      '1001',
      'Panic',
      DateTime.now().subtract(const Duration(minutes: 5)),
      read: true,
    );
    await _open(tester, [testPanel(accNo: '1001')]);
    expect(find.text('Last alert · 5 min ago · Panic'), findsOneWidget);
    expect(find.byKey(const ValueKey('unread-dot')), findsNothing);
    await _leave(tester);
  });

  testWidgets('a new alert updates the card without reopening Home', (
    tester,
  ) async {
    await _open(tester, [testPanel(accNo: '1001')]);
    expect(find.text('No alerts yet'), findsOneWidget);
    await tester.runAsync(
      () => _alert('9', '1001', 'Low fluid', DateTime.now()),
    );
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.text('Last alert · just now · Low fluid'), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('one site → no chips', (tester) async {
    await _open(tester, [testPanel(), testPanel(id: 2)]);
    expect(find.byKey(const ValueKey('site-chips')), findsNothing);
    await _leave(tester);
  });

  testWidgets('two sites → chips filter the list; All shows both', (
    tester,
  ) async {
    await _open(tester, [
      testPanel(site: 'Bank', accNo: '1'),
      testPanel(site: 'Office', accNo: '2', id: 2),
    ]);
    final chips = find.byKey(const ValueKey('site-chips'));
    expect(chips, findsOneWidget);
    expect(find.byType(PanelCard), findsNWidgets(2));

    await tester.tap(find.descendant(of: chips, matching: find.text('Office')));
    await tester.pump();
    expect(find.byType(PanelCard), findsOneWidget);
    expect(find.text('OFFICE'), findsOneWidget);
    expect(find.text('BANK'), findsNothing);

    await tester.tap(find.descendant(of: chips, matching: find.text('All')));
    await tester.pump();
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

  testWidgets('bell alert for a panel on another site still opens its logs', (
    tester,
  ) async {
    await _alert('1', '2', 'Fogger triggered', DateTime.now());
    await _open(tester, [
      testPanel(site: 'Bank', accNo: '1'),
      testPanel(site: 'Office', accNo: '2', id: 2),
    ]);
    final chips = find.byKey(const ValueKey('site-chips'));
    await tester.tap(find.descendant(of: chips, matching: find.text('Bank')));
    await tester.pump();

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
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
