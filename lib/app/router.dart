import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/update/app_update_checker.dart';
import '../presentation/screens/add_vendor.dart';
import '../presentation/screens/login.dart';
import '../presentation/screens/panel_list/panel_list.dart';
import '../presentation/screens/splash.dart';
import '../presentation/screens/update_app_screen.dart';
import '../utils/auth_helper.dart';

/// The app's top-level places (UI-4.1). Screens opened from these (panel
/// control, logs, settings, ...) are still pushed with `Navigator` until
/// UI-4.2 moves them here too.
abstract final class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const addVendor = '/add-vendor';
  static const home = '/home';
  static const updateRequired = '/update-required';

  /// Open without a login.
  static const public = {splash, login, updateRequired};
}

final List<RouteBase> appRoutes = [
  GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
  GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
  GoRoute(path: AppRoutes.addVendor, builder: (_, _) => const AddVendorPage()),
  GoRoute(path: AppRoutes.home, builder: (_, _) => const PanelListPage()),
  GoRoute(
    path: AppRoutes.updateRequired,
    builder: (_, _) => const UpdateAppScreen(),
  ),
];

/// The one guard (UI-4.1):
/// 1) Force update (`AppUpdateChecker`) wins over every route.
/// 2) Protected routes send a logged-out user to Login.
/// 3) Splash decides where to start, so it is never redirected unless update-locked.
Future<String?> authRedirect(BuildContext context, GoRouterState state) async {
  final location = state.matchedLocation;
  if (AppUpdateChecker.instance.isUpdateRequired) {
    return location == AppRoutes.updateRequired
        ? null
        : AppRoutes.updateRequired;
  }
  if (location == AppRoutes.updateRequired) {
    final loggedIn = await SharedPreferenceHelper.getLoginState();
    return loggedIn ? AppRoutes.home : AppRoutes.login;
  }
  if (AppRoutes.public.contains(location)) return null;
  final loggedIn = await SharedPreferenceHelper.getLoginState();
  return loggedIn ? null : AppRoutes.login;
}

GoRouter createAppRouter({GlobalKey<NavigatorState>? navigatorKey}) => GoRouter(
  navigatorKey: navigatorKey,
  initialLocation: AppRoutes.splash,
  routes: appRoutes,
  redirect: authRedirect,
  refreshListenable: AppUpdateChecker.instance,
);
