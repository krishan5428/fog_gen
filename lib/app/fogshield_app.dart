import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart' as legacy_provider;
import 'package:toastification/toastification.dart';

import 'package:fog_gen_new/app/app_frame.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/utils/push_notification.dart';

import '../core/api/api_client.dart';
import '../core/notifications/notification_manager.dart';
import '../core/notifications/push_tap.dart';
import '../core/repo/user_repo.dart';
import '../presentation/cubit/mappings/panel_sim_number_cubit.dart';
import '../presentation/cubit/mappings/site_cubit.dart';
import '../presentation/cubit/panel/panel_cubit.dart';
import '../presentation/cubit/user/user_cubit.dart';
import '../presentation/cubit/vendor/vendor_cubit.dart';
import '../utils/auth_helper.dart';
import 'app_theme.dart';
import 'router.dart';

class FogShieldApp extends ConsumerStatefulWidget {
  const FogShieldApp({super.key});

  @override
  ConsumerState<FogShieldApp> createState() => _FogShieldAppState();
}

class _FogShieldAppState extends ConsumerState<FogShieldApp> {
  // GlobalKey allows us to access Context from anywhere (even inside listeners)
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final GoRouter _router = createAppRouter(navigatorKey: _navigatorKey);

  final List<StreamSubscription<dynamic>> _notificationSubs = [];
  bool _handlingUnauthorized = false;

  @override
  void initState() {
    super.initState();
    ApiClient.onUnauthorized = _handleUnauthorized;
    final nm = NotificationManager.instance;
    _notificationSubs.addAll([
      nm.foregroundMessages.listen(_showForegroundToast),
      nm.hubChangedEvents.listen(
        (_) => unawaited(_refreshPanelsOnHubChanged()),
      ),
      nm.tokenRefreshes.listen(
        (token) => unawaited(_updateTokenOnServer(token)),
      ),
    ]);
  }

  @override
  void dispose() {
    for (final sub in _notificationSubs) {
      unawaited(sub.cancel());
    }
    _notificationSubs.clear();
    _router.dispose();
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
      ref.read(panelsProvider.notifier).reset();
      await SharedPreferenceHelper.clearLoginState();

      _router.go(AppRoutes.login);
    } finally {
      _handlingUnauthorized = false;
    }
  }

  Future<void> _updateTokenOnServer(String token) async {
    final platform = !kIsWeb && Platform.isIOS
        ? 'ios'
        : !kIsWeb && Platform.isAndroid
        ? 'android'
        : null;
    await NotificationManager.instance.refreshDeviceToken(
      ref.read(userRepoProvider),
      token,
      platform: platform,
    );
  }

  Future<void> _refreshPanelsOnHubChanged() async {
    final userId = await SharedPreferenceHelper.getUserId();
    final navContext = _navigatorKey.currentContext;
    if (userId == null || navContext == null || !navContext.mounted) return;
    navContext.read<PanelCubit>().getPanel(userId: userId.toString());
  }

  void _showForegroundToast(RemoteMessage message) {
    final String body = PushNotification.bodyOf(
      message.data,
      notificationBody: message.notification?.body,
    );
    final String title = PushNotification.titleOf(
      message.data,
      notificationTitle: message.notification?.title,
    );

    final navContext = _navigatorKey.currentContext;
    if (navContext != null && navContext.mounted) {
      toastification.show(
        context: navContext,
        type: ToastificationType.info,
        style: ToastificationStyle.flat,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        description: Text(body, maxLines: 4),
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
            PushTap.record(message.data);
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final userRepo = ref.watch(userRepoProvider);
    final panelRepo = ref.watch(panelRepoProvider);
    final fourGRepo = ref.watch(fourGRepositoryProvider);
    final vendorRepo = ref.watch(vendorRepoProvider);

    return legacy_provider.MultiProvider(
      providers: [
        legacy_provider.Provider<UserRepo>.value(value: userRepo),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<UserCubit>(
            create: (_) => UserCubit(userRepo),
          ),
          BlocProvider<PanelCubit>(
            create: (_) => PanelCubit(
              panelRepo,
              // G4 (4GCOM) provisioning during Add Device.
              fourGRepo,
            ),
          ),
          BlocProvider<VendorCubit>(
            create: (_) => VendorCubit(vendorRepo),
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
            builder: (context, _) => MaterialApp.router(
              routerConfig: _router,
              debugShowCheckedModeBanner: false,
              title: 'FogShield',
              theme: AppTheme.lightTheme,
              // UI-2.5: 500 px column on tablets, text scale 0.9–1.15.
              builder: (context, child) => AppFrame(child: child!),
            ),
          ),
        ),
      ),
    );
  }
}
