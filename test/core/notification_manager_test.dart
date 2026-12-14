import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/core/notifications/notification_manager.dart';
import 'package:fog_gen_new/core/notifications/notification_repository.dart';
import 'package:fog_gen_new/core/notifications/push_tap.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';

import '../helpers/app_harness.dart';

class _FakeNotificationRepo implements NotificationRepository {
  NotificationsFetchResult result = const NotificationsFetchResult(
    ok: true,
    unreadCount: 0,
    items: [],
  );
  int fetchCalls = 0;
  final List<int?> markCalls = [];

  @override
  Future<NotificationsFetchResult> fetchNotifications() async {
    fetchCalls++;
    return result;
  }

  @override
  Future<bool> markNotificationsRead({int? id}) async {
    markCalls.add(id);
    return true;
  }
}

class _RecordingUserRepo extends NoUserRepo {
  String? refreshedToken;
  String? platform;
  String? oldToken;

  @override
  Future<bool> refreshDeviceToken(
    String deviceToken, {
    String? platform,
    String? oldToken,
  }) async {
    refreshedToken = deviceToken;
    this.platform = platform;
    this.oldToken = oldToken;
    return true;
  }
}

void main() {
  setUp(() async {
    await setUpHarness();
    PushTap.reset();
  });

  test('AlertItem.fromServerJson parses server payload safely', () {
    final item = AlertItem.fromServerJson({
      'id': 42,
      'panel_id': '100124',
      'site_name': 'Warehouse',
      'title': 'Alert!',
      'body': 'Fogger triggered',
      'event_code': 'FG1',
      'event_name': 'Fogger triggered',
      'category': 'alarm',
      'is_read': 0,
      'c_on': '2026-12-14 11:30:00',
    });

    expect(item.id, 'srv:42');
    expect(item.serverId, 42);
    expect(item.panelId, '100124');
    expect(item.siteName, 'Warehouse');
    expect(item.category, 'alarm');
    expect(item.isRead, isFalse);
    expect(item.time, DateTime(2026, 12, 14, 11, 30, 0));
  });

  test(
    'foreground alarm message saves to AlertInbox and emits on stream',
    () async {
      final nm = NotificationManager.instance;
      final received = <RemoteMessage>[];
      final sub = nm.foregroundMessages.listen(received.add);
      addTearDown(sub.cancel);

      await nm.handleForegroundMessage(
        const RemoteMessage(
          messageId: 'm-1',
          data: {
            'panel_id': '200351',
            'site_name': 'Lab',
            'event_name': 'Fog Triggered',
            'category': 'alarm',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(received, hasLength(1));
      final cached = await AlertInbox.list();
      expect(cached, hasLength(1));
      expect(cached.single.panelId, '200351');
    },
  );

  test(
    'silent hub_changed push does not save to AlertInbox or alert user',
    () async {
      final nm = NotificationManager.instance;
      final fg = <RemoteMessage>[];
      final hub = <Map<String, dynamic>>[];
      final s1 = nm.foregroundMessages.listen(fg.add);
      final s2 = nm.hubChangedEvents.listen(hub.add);
      addTearDown(() async {
        await s1.cancel();
        await s2.cancel();
      });

      await nm.handleForegroundMessage(
        const RemoteMessage(
          messageId: 'm-hub',
          data: {
            'category': 'hub_changed',
            'event': 'hub_changed',
            'reason': 'panel_added',
            'panel_id': '100124',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(fg, isEmpty);
      expect(hub, hasLength(1));
      expect(await AlertInbox.list(), isEmpty);
    },
  );

  test(
    'loadInbox uses server items and deduplicates concurrent loads',
    () async {
      final repo = _FakeNotificationRepo()
        ..result = NotificationsFetchResult(
          ok: true,
          unreadCount: 2,
          items: [
            AlertItem.fromServerJson({
              'id': 9,
              'panel_id': '100124',
              'title': 'Alert!',
              'body': 'Power Lost',
              'is_read': 0,
              'c_on': '2026-12-14 12:00:00',
            }),
          ],
        );
      final nm = NotificationManager.instance..setRepositoryForTesting(repo);

      final results = await Future.wait([nm.loadInbox(), nm.loadInbox()]);
      expect(repo.fetchCalls, 1);
      expect(results[0].fromServer, isTrue);
      expect(results[0].unreadCount, 2);
      expect(results[0].items.single.serverId, 9);

      await nm.markItemRead(results[0].items.single);
      expect(repo.markCalls, [9]);
      await nm.markAllRead();
      expect(repo.markCalls, [9, null]);
    },
  );

  test(
    'refreshDeviceToken sends old_token + platform and persists new token',
    () async {
      await SharedPreferenceHelper.saveDeviceToken('old-fcm-token');
      final userRepo = _RecordingUserRepo();

      final ok = await NotificationManager.instance.refreshDeviceToken(
        userRepo,
        'new-fcm-token-123',
        platform: 'android',
      );

      expect(ok, isTrue);
      expect(userRepo.refreshedToken, 'new-fcm-token-123');
      expect(userRepo.oldToken, 'old-fcm-token');
      expect(userRepo.platform, 'android');
      expect(
        await SharedPreferenceHelper.getDeviceToken(),
        'new-fcm-token-123',
      );
    },
  );
}
