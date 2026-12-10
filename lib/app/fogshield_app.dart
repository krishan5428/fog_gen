import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/utils/push_notification.dart';
import 'package:fog_gen_new/core/repo/mqtt_repository.dart';
import 'package:fog_gen_new/features/mqtt/repository/fourg_repository.dart';
import 'package:fog_gen_new/features/mqtt/services/fourg_mqtt_service.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';
import '../core/notifications/alert_inbox.dart'; // 1. Import this
import '../core/notifications/push_tap.dart';

import '../core/api/api_client.dart';
import '../core/repo/user_repo.dart';
import '../presentation/screens/login.dart';
import '../presentation/screens/splash.dart';
import '../presentation/cubit/user/user_cubit.dart';
import '../presentation/cubit/panel/panel_cubit.dart';
import '../presentation/cubit/vendor/vendor_cubit.dart';
import '../presentation/cubit/mappings/site_cubit.dart';
import '../presentation/cubit/mappings/panel_sim_number_cubit.dart';
import '../core/data/repo_impl/user_repository_impl.dart';
import '../core/data/repo_impl/panel_repository_impl.dart';
import '../core/data/repo_impl/vendor_repo_impl.dart';

import '../utils/auth_helper.dart';
import 'app_theme.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/app/app_frame.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

class FogShieldApp extends StatefulWidget {
  const FogShieldApp({super.key});

  @override
  State<FogShieldApp> createState() => _FogShieldAppState();
}

class _FogShieldAppState extends State<FogShieldApp> {
  // GlobalKey allows us to access Context from anywhere (even inside listeners)
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  bool _handlingUnauthorized = false;

  @override
  void initState() {
    super.initState();
    ApiClient.onUnauthorized = _handleUnauthorized;
    _setupInteractedMessage();
    _setupForegroundToast(); // 2. Call the new setup method

    // Listen for Token Refreshes
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      AppLogger.i("FCM token refreshed automatically");
      _updateTokenOnServer(newToken);
    });
  }

  @override
  void dispose() {
    if (ApiClient.onUnauthorized == _handleUnauthorized) {
      ApiClient.onUnauthorized = null;
    }
    super.dispose();
  }

  Future<void> _handleUnauthorized() async {
    if (_handlingUnauthorized) return;
    _handlingUnauthorized = true;
    try {
      final hasToken =
          (await SharedPreferenceHelper.getToken())?.isNotEmpty == true;
      final isLoggedIn = await SharedPreferenceHelper.getLoginState();
      if (!hasToken && !isLoggedIn) return;

      final navContext = _navigatorKey.currentContext;
      if (navContext != null && navContext.mounted) {
        navContext.read<PanelCubit>().resetState();
      }
      await SharedPreferenceHelper.clearLoginState();

      final nav = _navigatorKey.currentState;
      if (nav != null && nav.mounted) {
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      }
    } finally {
      _handlingUnauthorized = false;
    }
  }

  void _updateTokenOnServer(String token) async {
    await SharedPreferenceHelper.saveDeviceToken("");
  }

  // 3. LISTEN FOR NOTIFICATIONS WHILE APP IS OPEN
  // 3. LISTEN FOR NOTIFICATIONS WHILE APP IS OPEN
  void _setupForegroundToast() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      AppLogger.d("☀️ Foreground Notification Data: ${message.data}");
      // Keep it for the bell / Notifications screen.
      unawaited(AlertInbox.saveFromPush(message));

      // The server puts the final title/body in the data payload (SR1 and
      // G4 alike); fall back to the SR1 fields / notification block.
      final String body = PushNotification.bodyOf(
        message.data,
        notificationBody: message.notification?.body,
      );
      final String title = PushNotification.titleOf(
        message.data,
        notificationTitle: message.notification?.title,
      );

      // We use the Navigator Key to get the current context safely
      final navContext = _navigatorKey.currentContext;

      if (navContext != null && navContext.mounted) {
        toastification.show(
          context: navContext,
          type: ToastificationType.info,
          style: ToastificationStyle.flat,
          // 2. Use the formatted variables here
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          description: Text(
            body,
            maxLines: 4,
          ), // Allow more lines for the details
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 5),
          animationDuration: const Duration(milliseconds: 300),
          icon: const Icon(Icons.info_outline, color: AppPalette.ink),
          primaryColor: AppPalette.ink,
          backgroundColor: Colors.white,
          foregroundColor: AppPalette.ink,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          borderRadius: BorderRadius.circular(12),
          showProgressBar: true,
          closeButton: const ToastCloseButton(
            showType: CloseButtonShowType.onHover,
          ),
          callbacks: ToastificationCallbacks(
            onTap: (toastItem) {
              AppLogger.d("Toast clicked!");
              // Add navigation logic here if needed
            },
          ),
        );
      }
    });
  }

  Future<void> _setupInteractedMessage() async {
    RemoteMessage? initialMessage = await FirebaseMessaging.instance
        .getInitialMessage();
    if (initialMessage != null) {
      _handleMessage(initialMessage);
    }
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
  }

  void _handleMessage(RemoteMessage message) {
    AppLogger.d("🔔 Notification Clicked: ${message.data}");
    // iOS shows pushes itself, so a tapped one may not be saved yet.
    unawaited(AlertInbox.saveFromPush(message));
    // Home opens the panel's logs once its list is loaded (UI-1.2).
    PushTap.record(message.data);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [Provider<UserRepo>(create: (_) => UserRepoImpl())],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<UserCubit>(
            create: (context) => UserCubit(context.read<UserRepo>()),
          ),
          BlocProvider<PanelCubit>(
            create: (_) => PanelCubit(
              PanelRepositoryImpl(),
              // G4 (4GCOM) provisioning during Add Device.
              FourGRepository(FourGMqttService(MqttRepository())),
            ),
          ),
          BlocProvider<VendorCubit>(
            create: (_) => VendorCubit(VendorRepoImpl()),
          ),
          BlocProvider<SiteCubit>(create: (_) => SiteCubit()),
          BlocProvider<PanelSimNumberCubit>(
            create: (_) => PanelSimNumberCubit(),
          ),
        ],
        // 4. Wrap MaterialApp with ToastificationWrapper
        child: ToastificationWrapper(
          // Required by the G4 (4GCOM) screens, which size with .sp/.w/.h.
          // Same design size as FireNex; other screens are unaffected.
          child: ScreenUtilInit(
            designSize: kDesignSize,
            minTextAdapt: true,
            builder: (context, _) => MaterialApp(
              navigatorKey: _navigatorKey,
              debugShowCheckedModeBanner: false,
              title: 'FogShield',
              theme: AppTheme.lightTheme,
              // UI-2.5: 500 px column on tablets, text scale 0.9–1.15.
              builder: (context, child) => AppFrame(child: child!),
              home: const SplashScreen(),
            ),
          ),
        ),
      ),
    );
  }
}
