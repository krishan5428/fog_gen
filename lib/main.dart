import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/mqtt/certificate_store.dart';

import 'app/fogshield_app.dart';
import 'app/providers/theme_provider.dart';
import 'core/notifications/alert_inbox.dart';
import 'core/notifications/notification_manager.dart';
import 'utils/app_info.dart';
import 'utils/push_notification.dart';

// 1. Define Local Notifications Plugin
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

// 2. Background Handler — app in background or killed.
// Android pushes are data-only (common/fcm.php), so the app must show them
// itself or the alert never appears. Silent `hub_changed` pushes are ignored.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (NotificationManager.isHubChanged(message.data)) {
    return;
  }
  AppLogger.d("🌙 Background Message: ${message.messageId}");
  await PushNotification.showOnAndroid(
    flutterLocalNotificationsPlugin,
    message,
  );
  try {
    await AlertInbox.saveFromPush(message);
  } catch (e) {
    AppLogger.w("Alert inbox save failed: $e");
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await AppInfo.instance.init();
  // Open straight in the saved theme (dark if none), no flash.
  await ThemeModeNotifier.preload();

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Non-blocking startup (Phase 4.4): notification channels/listeners and MQTT
  // certificates initialize in parallel while the UI renders immediately.
  unawaited(
    NotificationManager.instance.init(
      localPlugin: flutterLocalNotificationsPlugin,
    ),
  );
  unawaited(CertificateStore.instance.initialize());

  runApp(const ProviderScope(child: FogShieldApp()));
}
