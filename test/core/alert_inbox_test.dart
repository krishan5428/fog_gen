import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

AlertItem alert(String id, {String title = 'Alert', String panel = '200358'}) =>
    AlertItem(
      id: id,
      title: title,
      body: 'Fogger triggered',
      panelId: panel,
      time: DateTime(2026, 12, 1, 10, 0),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'user_id': 3}));

  test('saved for the signed-in user, newest first', () async {
    await AlertInbox.save(alert('a'));
    await AlertInbox.save(alert('b'));
    final list = await AlertInbox.list();
    expect(list.map((e) => e.id), ['b', 'a']);
    expect(list.first.isRead, isFalse);
  });

  test('each user has their own list', () async {
    await AlertInbox.save(alert('mine'));
    await AlertInbox.save(alert('theirs'), userId: 7);
    expect((await AlertInbox.list()).map((e) => e.id), ['mine']);
    expect((await AlertInbox.list(userId: 7)).map((e) => e.id), ['theirs']);
  });

  test('the same push saved twice is kept once', () async {
    await AlertInbox.save(alert('a'));
    await AlertInbox.save(alert('a'));
    expect(await AlertInbox.list(), hasLength(1));
  });

  test('only the newest 100 are kept per user', () async {
    for (var i = 0; i < 105; i++) {
      await AlertInbox.save(alert('n$i'));
    }
    final list = await AlertInbox.list();
    expect(list, hasLength(AlertInbox.maxPerUser));
    expect(list.first.id, 'n104');
    expect(list.last.id, 'n5');
  });

  test('unread count, mark all read, clear', () async {
    await AlertInbox.save(alert('a'));
    await AlertInbox.save(alert('b'));
    expect(await AlertInbox.unreadCount(), 2);
    await AlertInbox.markAllRead();
    expect(await AlertInbox.unreadCount(), 0);
    expect((await AlertInbox.list()).every((e) => e.isRead), isTrue);
    await AlertInbox.clear();
    expect(await AlertInbox.list(), isEmpty);
  });

  test('nobody signed in → nothing saved', () async {
    SharedPreferences.setMockInitialValues({});
    await AlertInbox.save(alert('a'));
    expect(await AlertInbox.list(), isEmpty);
    expect(await AlertInbox.unreadCount(), 0);
  });

  test('a push becomes an item: server title/body, panel, id', () {
    final item = AlertInbox.itemFromPush(
      {
        'title': 'Alert — Lab',
        'body': 'Fogger triggered',
        'panel_id': '200358',
        'log_id': '21',
      },
      messageId: null,
      now: DateTime(2026, 12, 1),
    );
    expect(item.title, 'Alert — Lab');
    expect(item.body, 'Fogger triggered');
    expect(item.panelId, '200358');
    expect(item.id, 'log:21');

    final fromMsg = AlertInbox.itemFromPush({
      'site_name': 'Lab',
      'event_name': 'Panic',
    }, messageId: 'm-1');
    expect(fromMsg.id, 'm-1');
    expect(fromMsg.body, contains('Panic'));
  });

  test('items survive a save/load round trip', () async {
    await AlertInbox.save(alert('a', title: 'Alert — Lab'));
    final again = (await AlertInbox.list()).single;
    expect(again.title, 'Alert — Lab');
    expect(again.panelId, '200358');
    expect(again.time, DateTime(2026, 12, 1, 10, 0));
  });
}
