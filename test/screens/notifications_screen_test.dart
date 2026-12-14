import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/core/notifications/notification_manager.dart';
import 'package:fog_gen_new/core/notifications/notification_repository.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/notifications/notifications_screen.dart';

import '../helpers/app_harness.dart';

class _ServerNotificationRepo implements NotificationRepository {
  _ServerNotificationRepo(this.result);
  final NotificationsFetchResult result;
  final List<int?> markCalls = [];

  @override
  Future<NotificationsFetchResult> fetchNotifications() async => result;

  @override
  Future<bool> markNotificationsRead({int? id}) async {
    markCalls.add(id);
    return true;
  }
}

final panelWithNumber = PanelData.fromJson({
  ...testPanel().toJson(),
  'pnl_acc_no': '200358',
});

Future<void> open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    harness(NotificationsScreen(panels: [panelWithNumber])),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  setUp(setUpHarness);

  testWidgets('empty → a clear message, no Clear all', (tester) async {
    await open(tester);
    expect(find.text('No notifications yet'), findsOneWidget);
    expect(find.text('Clear all'), findsNothing);
    await leave(tester);
  });

  testWidgets('lists alerts newest first; opening marks them read', (
    tester,
  ) async {
    await AlertInbox.save(
      AlertItem(
        id: 'old',
        title: 'Alert — A',
        body: 'Old one',
        panelId: '',
        time: DateTime(2026, 12, 1, 9),
      ),
    );
    await AlertInbox.save(
      AlertItem(
        id: 'new',
        title: 'Alert — B',
        body: 'New one',
        panelId: '',
        time: DateTime(2026, 12, 1, 10),
      ),
    );
    await open(tester);
    expect(
      tester.getTopLeft(find.text('New one')).dy,
      lessThan(tester.getTopLeft(find.text('Old one')).dy),
    );
    expect(await AlertInbox.unreadCount(), 0);
    await leave(tester);
  });

  testWidgets('loads server notifications and marks read via API', (
    tester,
  ) async {
    final repo = _ServerNotificationRepo(
      NotificationsFetchResult(
        ok: true,
        unreadCount: 1,
        items: [
          AlertItem.fromServerJson({
            'id': 77,
            'panel_id': panelWithNumber.pnlAccNo,
            'site_name': 'Warehouse',
            'title': 'Alert!',
            'body': 'Mains Off On 14-12-2026 11:00:00',
            'is_read': 0,
            'c_on': '2026-12-14 11:00:00',
          }),
        ],
      ),
    );
    NotificationManager.instance.setRepositoryForTesting(repo);

    await open(tester);
    expect(find.text('Mains Off On 14-12-2026 11:00:00'), findsOneWidget);
    expect(repo.markCalls, [null]);

    await tester.tap(find.text('Mains Off On 14-12-2026 11:00:00'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(LogsScreen), findsOneWidget);
    await leave(tester);
  });

  testWidgets('tap an alert → that panel\'s event history', (tester) async {
    final panel = panelWithNumber;
    await AlertInbox.save(
      AlertItem(
        id: 'x',
        title: 'Alert — Test Site',
        body: 'Fogger triggered',
        panelId: panel.pnlAccNo,
        time: DateTime(2026, 12, 1, 10),
      ),
    );
    await open(tester);
    await tester.tap(find.text('Fogger triggered'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(LogsScreen), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Clear all empties the list', (tester) async {
    await AlertInbox.save(
      AlertItem(
        id: 'x',
        title: 'T',
        body: 'B',
        panelId: '',
        time: DateTime(2026, 12, 1),
      ),
    );
    await open(tester);
    await tester.tap(find.text('Clear all'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('No notifications yet'), findsOneWidget);
    expect(await AlertInbox.list(), isEmpty);
    await leave(tester);
  });
}
