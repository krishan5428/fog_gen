import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../utils/auth_helper.dart';
import '../../utils/push_notification.dart';
import '../logging/app_logger.dart';
import '../repo/user_repo.dart';
import 'alert_inbox.dart';
import 'notification_repository.dart';
import 'push_tap.dart';

class NotificationsSnapshot {
  const NotificationsSnapshot({
    required this.items,
    required this.unreadCount,
    required this.fromServer,
  });

  final List<AlertItem> items;
  final int unreadCount;
  final bool fromServer;
}

/// Consolidated FCM + server notification inbox manager (Phase 4.2 / 4.3).
///
/// Owns foreground/tap/tokenRefresh listeners (eliminating duplicate
/// `FirebaseMessaging.onMessage` listeners), handles silent `hub_changed`
/// sync pushes without alerting the user, persists token refreshes via
/// [UserRepo.refreshDeviceToken], and backs the Bell badge +
/// NotificationsScreen with `get_notifications.php` (falling back to local
/// [AlertInbox] when offline).
class NotificationManager {
  NotificationManager._();

  static final NotificationManager instance = NotificationManager._();

  bool _initialized = false;
  NotificationRepository? _repoOverride;
  Future<NotificationsSnapshot>? _inFlightInbox;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final StreamController<RemoteMessage> _foregroundController =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<Map<String, dynamic>> _tapController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _hubChangedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<String> _tokenRefreshController =
      StreamController<String>.broadcast();

  /// Fires for non-silent foreground FCM pushes (to show toast alerts).
  Stream<RemoteMessage> get foregroundMessages => _foregroundController.stream;

  /// Fires whenever a notification tap arrives (cold start, background, or tray).
  Stream<Map<String, dynamic>> get taps => _tapController.stream;

  /// Fires when a silent `hub_changed` push arrives so Home refreshes panels.
  Stream<Map<String, dynamic>> get hubChangedEvents =>
      _hubChangedController.stream;

  /// Fires when Firebase rotates the device's FCM token.
  Stream<String> get tokenRefreshes => _tokenRefreshController.stream;

  NotificationRepository get repository =>
      _repoOverride ?? NotificationRepositoryImpl();

  NotificationRepository? get testingRepository => _repoOverride;

  @visibleForTesting
  void setRepositoryForTesting(NotificationRepository? repo) {
    _repoOverride = repo;
    _inFlightInbox = null;
  }

  /// True for silent panel-sync pushes emitted when panels are added/updated/deleted.
  static bool isHubChanged(Map<String, dynamic> data) {
    final category = data['category']?.toString().trim().toLowerCase() ?? '';
    final event = data['event']?.toString().trim().toLowerCase() ?? '';
    return category == 'hub_changed' || event == 'hub_changed';
  }

  /// Initializes local notification channels and binds FirebaseMessaging streams.
  /// Safe to call with `unawaited(...)` at startup; idempotent.
  Future<void> init({
    FlutterLocalNotificationsPlugin? localPlugin,
    FirebaseMessaging? messaging,
  }) async {
    if (_initialized) return;
    _initialized = true;

    final plugin = localPlugin ?? FlutterLocalNotificationsPlugin();
    final fcm = messaging ?? FirebaseMessaging.instance;

    const channel = AndroidNotificationChannel(
      PushNotification.channelId,
      PushNotification.channelName,
      description: 'This channel is used for important notifications.',
      importance: Importance.max,
    );

    try {
      await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);

      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (details) {
          AppLogger.d("Local Notification Tapped: ${details.payload}");
          final payload = details.payload;
          if (payload != null && payload.isNotEmpty) {
            try {
              final decoded = jsonDecode(payload);
              if (decoded is Map) {
                unawaited(
                  handleNotificationTap(Map<String, dynamic>.from(decoded)),
                );
                return;
              }
            } catch (_) {}
          }
          unawaited(handleNotificationTap(const {}));
        },
      );
    } catch (e) {
      AppLogger.w("Local notifications init skipped/failed: $e");
    }

    try {
      _subscriptions.add(
        FirebaseMessaging.onMessage.listen(
          (msg) => unawaited(handleForegroundMessage(msg)),
        ),
      );
      _subscriptions.add(
        FirebaseMessaging.onMessageOpenedApp.listen(
          (msg) => unawaited(
            handleNotificationTap(
              msg.data,
              messageId: msg.messageId,
              notificationTitle: msg.notification?.title,
              notificationBody: msg.notification?.body,
            ),
          ),
        ),
      );
      _subscriptions.add(fcm.onTokenRefresh.listen(handleTokenRefresh));

      final initialMessage = await fcm.getInitialMessage();
      if (initialMessage != null) {
        await handleNotificationTap(
          initialMessage.data,
          messageId: initialMessage.messageId,
          notificationTitle: initialMessage.notification?.title,
          notificationBody: initialMessage.notification?.body,
        );
      }
    } catch (e) {
      AppLogger.w("FirebaseMessaging listener setup failed: $e");
    }
  }

  /// Processes an incoming foreground push message.
  Future<void> handleForegroundMessage(RemoteMessage message) async {
    AppLogger.d("☀️ Foreground Notification Data: ${message.data}");
    if (isHubChanged(message.data)) {
      _hubChangedController.add(message.data);
      return;
    }

    await AlertInbox.saveFromPush(message);
    _foregroundController.add(message);
  }

  /// Processes a tapped push (initial message, background tap, or local tray tap).
  Future<void> handleNotificationTap(
    Map<String, dynamic> data, {
    String? messageId,
    String? notificationTitle,
    String? notificationBody,
  }) async {
    AppLogger.d("🔔 Notification Clicked: $data");
    if (isHubChanged(data)) {
      _hubChangedController.add(data);
      return;
    }

    if (data.isNotEmpty) {
      await AlertInbox.save(
        AlertInbox.itemFromPush(
          data,
          messageId: messageId,
          notificationTitle: notificationTitle,
          notificationBody: notificationBody,
        ),
      );
    }
    PushTap.record(data);
    _tapController.add(data);
  }

  void handleTokenRefresh(String newToken) {
    final trimmed = newToken.trim();
    if (trimmed.isEmpty) return;
    AppLogger.i("FCM token refreshed automatically");
    _tokenRefreshController.add(trimmed);
  }

  /// Syncs a rotated FCM token with `refresh_device_token.php` if logged in
  /// and saves the new token locally (replacing the old empty-string bug).
  Future<bool> refreshDeviceToken(
    UserRepo userRepo,
    String newToken, {
    String? platform,
  }) async {
    final trimmed = newToken.trim();
    if (trimmed.isEmpty) return false;

    final oldToken = await SharedPreferenceHelper.getDeviceToken();
    final isLoggedIn = await SharedPreferenceHelper.getLoginState();
    final authToken = await SharedPreferenceHelper.getToken();

    var synced = false;
    if (isLoggedIn || (authToken != null && authToken.isNotEmpty)) {
      synced = await userRepo.refreshDeviceToken(
        trimmed,
        platform: platform,
        oldToken: oldToken,
      );
    }
    await SharedPreferenceHelper.saveDeviceToken(trimmed);
    return synced;
  }

  /// Loads inbox from `get_notifications.php`, caching locally on success and
  /// falling back to local [AlertInbox] when offline or unconfigured.
  /// Deduplicates simultaneous calls so Bell badge + Home cards share one request.
  Future<NotificationsSnapshot> loadInbox() {
    final existing = _inFlightInbox;
    if (existing != null) return existing;

    final future = _performLoadInbox();
    _inFlightInbox = future;
    future.whenComplete(() {
      if (identical(_inFlightInbox, future)) {
        _inFlightInbox = null;
      }
    });
    return future;
  }

  Future<NotificationsSnapshot> _performLoadInbox() async {
    final res = await repository.fetchNotifications();
    if (res.ok) {
      // Cache silently so AlertInbox.changes listeners don't re-trigger loads.
      await AlertInbox.cacheServerItems(res.items, notify: false);
      return NotificationsSnapshot(
        items: res.items,
        unreadCount: res.unreadCount,
        fromServer: true,
      );
    }

    final local = await AlertInbox.list();
    return NotificationsSnapshot(
      items: local,
      unreadCount: local.where((e) => !e.isRead).length,
      fromServer: false,
    );
  }

  Future<void> markAllRead() async {
    await repository.markNotificationsRead();
    await AlertInbox.markAllRead();
  }

  Future<void> markItemRead(AlertItem item) async {
    if (item.serverId != null) {
      await repository.markNotificationsRead(id: item.serverId);
    }
    await AlertInbox.markOneRead(item.id);
  }

  @visibleForTesting
  void resetForTesting() {
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    _subscriptions.clear();
    _initialized = false;
    _repoOverride = null;
    _inFlightInbox = null;
  }
}
