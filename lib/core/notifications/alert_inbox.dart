import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../utils/push_notification.dart';

/// One alert item (from server inbox or local push), shown in Notifications.
class AlertItem {
  const AlertItem({
    required this.id,
    required this.title,
    required this.body,
    required this.panelId,
    required this.time,
    this.isRead = false,
    this.category = 'alarm',
    this.siteName = '',
    this.eventCode = '',
    this.eventName = '',
    this.serverId,
  });

  final String id;
  final String title;
  final String body;

  /// The panel's account number (`panel_id` in the push/server row), '' if unknown.
  final String panelId;
  final DateTime time;
  final bool isRead;
  final String category;
  final String siteName;
  final String eventCode;
  final String eventName;
  final int? serverId;

  AlertItem read() => AlertItem(
    id: id,
    title: title,
    body: body,
    panelId: panelId,
    time: time,
    isRead: true,
    category: category,
    siteName: siteName,
    eventCode: eventCode,
    eventName: eventName,
    serverId: serverId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'panel_id': panelId,
    'time': time.toIso8601String(),
    'is_read': isRead,
    if (category != 'alarm') 'category': category,
    if (siteName.isNotEmpty) 'site_name': siteName,
    if (eventCode.isNotEmpty) 'event_code': eventCode,
    if (eventName.isNotEmpty) 'event_name': eventName,
    if (serverId != null) 'server_id': serverId,
  };

  factory AlertItem.fromJson(Map<String, dynamic> j) => AlertItem(
    id: j['id']?.toString() ?? '',
    title: j['title']?.toString() ?? '',
    body: j['body']?.toString() ?? '',
    panelId: j['panel_id']?.toString() ?? '',
    time: DateTime.tryParse(j['time']?.toString() ?? '') ?? DateTime(2000),
    isRead: j['is_read'] == true || j['is_read'] == 1 || j['is_read'] == '1',
    category: j['category']?.toString() ?? 'alarm',
    siteName: j['site_name']?.toString() ?? '',
    eventCode: j['event_code']?.toString() ?? '',
    eventName: j['event_name']?.toString() ?? '',
    serverId: j['server_id'] is int
        ? j['server_id'] as int
        : int.tryParse(j['server_id']?.toString() ?? ''),
  );

  factory AlertItem.fromServerJson(Map<String, dynamic> j) {
    final srvId = j['id'] is int
        ? j['id'] as int
        : int.tryParse(j['id']?.toString() ?? '');
    final rawTime = j['c_on']?.toString() ?? j['time']?.toString() ?? '';
    return AlertItem(
      id: srvId != null ? 'srv:$srvId' : (j['id']?.toString() ?? ''),
      title: (j['title']?.toString().trim().isNotEmpty == true)
          ? j['title'].toString().trim()
          : 'Alert',
      body: j['body']?.toString() ?? '',
      panelId: j['panel_id']?.toString().trim() ?? '',
      time: DateTime.tryParse(rawTime) ?? DateTime(2000),
      isRead: j['is_read'] == true || j['is_read'] == 1 || j['is_read'] == '1',
      category: (j['category']?.toString().trim().isNotEmpty == true)
          ? j['category'].toString().trim()
          : 'alarm',
      siteName: j['site_name']?.toString() ?? '',
      eventCode: j['event_code']?.toString() ?? '',
      eventName: j['event_name']?.toString() ?? '',
      serverId: srvId,
    );
  }
}

/// Local fallback/cache for alerts per signed-in user (newest [maxPerUser]).
/// Stored in SharedPreferences under `alert_inbox_<userId>`; the background
/// push handler writes here too, so reads reload from disk first.
class AlertInbox {
  AlertInbox._();

  static const int maxPerUser = 100;

  /// Bumped on every change, so the bell badge can refresh.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static String _key(int userId) => 'alert_inbox_$userId';

  static Future<int?> _user(int? userId) async {
    if (userId != null) return userId;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('user_id');
  }

  /// Item for a push: the server's title/body (see [PushNotification]),
  /// the panel number, and an id that stays the same if the push is seen
  /// twice (message id, else the log id).
  static AlertItem itemFromPush(
    Map<String, dynamic> data, {
    String? messageId,
    String? notificationTitle,
    String? notificationBody,
    DateTime? now,
  }) {
    final logId = data['log_id']?.toString() ?? '';
    final id = (messageId != null && messageId.isNotEmpty)
        ? messageId
        : logId.isNotEmpty
        ? 'log:$logId'
        : 'push:${PushNotification.idOf(data)}';
    return AlertItem(
      id: id,
      title: PushNotification.titleOf(
        data,
        notificationTitle: notificationTitle,
      ),
      body: PushNotification.bodyOf(data, notificationBody: notificationBody),
      panelId: data['panel_id']?.toString() ?? '',
      time: now ?? DateTime.now(),
      category: data['category']?.toString() ?? 'alarm',
      siteName: data['site_name']?.toString() ?? '',
      eventCode:
          data['event_code']?.toString() ?? data['event']?.toString() ?? '',
      eventName: data['event_name']?.toString() ?? '',
    );
  }

  /// Save a received push for the signed-in user (no-op when signed out).
  static Future<void> saveFromPush(RemoteMessage message) => save(
    itemFromPush(
      message.data,
      messageId: message.messageId,
      notificationTitle: message.notification?.title,
      notificationBody: message.notification?.body,
    ),
  );

  static Future<void> save(AlertItem item, {int? userId}) async {
    final user = await _user(userId);
    if (user == null) return;
    final items = await list(userId: user);
    if (items.any((e) => e.id == item.id)) return;
    items.insert(0, item);
    await _write(user, items.take(maxPerUser).toList());
  }

  /// Replaces cached local list with freshly fetched server notifications.
  /// Pass [notify] = false when called from a listener of [changes] to avoid
  /// re-triggering the same listener loop.
  static Future<void> cacheServerItems(
    List<AlertItem> serverItems, {
    int? userId,
    bool notify = false,
  }) async {
    final user = await _user(userId);
    if (user == null) return;
    await _write(user, serverItems.take(maxPerUser).toList(), notify: notify);
  }

  static Future<List<AlertItem>> list({
    int? userId,
    bool reload = false,
  }) async {
    final user = await _user(userId);
    if (user == null) return [];
    final prefs = await SharedPreferences.getInstance();
    if (reload) {
      await prefs.reload(); // the background isolate may have written
    }
    final raw = prefs.getString(_key(user));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => AlertItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Newest alert per panel account number (alerts without a panel are
  /// left out). Used for the "Last alert" line on Home cards.
  static Map<String, AlertItem> latestByPanel(Iterable<AlertItem> items) {
    final latest = <String, AlertItem>{};
    for (final item in items) {
      final id = item.panelId.trim();
      if (id.isEmpty) continue;
      final seen = latest[id];
      if (seen == null || item.time.isAfter(seen.time)) latest[id] = item;
    }
    return latest;
  }

  static Future<int> unreadCount({int? userId}) async =>
      (await list(userId: userId)).where((e) => !e.isRead).length;

  static Future<void> markAllRead({int? userId}) async {
    final user = await _user(userId);
    if (user == null) return;
    final items = await list(userId: user);
    if (items.every((e) => e.isRead)) return;
    await _write(user, items.map((e) => e.read()).toList());
  }

  static Future<void> markOneRead(String id, {int? userId}) async {
    final user = await _user(userId);
    if (user == null) return;
    final items = await list(userId: user);
    var changed = false;
    final updated = items.map((item) {
      if (item.id == id && !item.isRead) {
        changed = true;
        return item.read();
      }
      return item;
    }).toList();
    if (changed) {
      await _write(user, updated);
    }
  }

  static Future<void> clear({int? userId}) async {
    final user = await _user(userId);
    if (user == null) return;
    await _write(user, const []);
  }

  static Future<void> _write(
    int user,
    List<AlertItem> items, {
    bool notify = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(user),
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
    if (notify) {
      changes.value++;
    }
  }
}
