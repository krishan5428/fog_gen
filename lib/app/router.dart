import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../presentation/screens/add_vendor.dart';
import '../presentation/screens/login.dart';
import '../presentation/screens/panel_list/panel_list.dart';
import '../presentation/screens/splash.dart';
import '../utils/auth_helper.dart';

/// The app's top-level places (UI-4.1). Screens opened from these (panel
/// control, logs, settings, ...) are still pushed with `Navigator` until
/// UI-4.2 moves them here too.
abstract final class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const addVendor = '/add-vendor';
  static const home = '/home';

  /// Open without a login.
  static const public = {splash, login};
}

final List<RouteBase> appRoutes = [
  GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
  GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
  GoRoute(path: AppRoutes.addVendor, builder: (_, _) => const AddVendorPage()),
  GoRoute(path: AppRoutes.home, builder: (_, _) => const PanelListPage()),
];

/// The one guard: a place that needs a login sends a logged-out user to
/// Login. The splash decides where to start, so it is never redirected.
///
/// The update check (UI-3.4, server `min_version`) goes first here once the
/// server has it.
Future<String?> authRedirect(BuildContext context, GoRouterState state) async {
  if (AppRoutes.public.contains(state.matchedLocation)) return null;
  final loggedIn = await SharedPreferenceHelper.getLoginState();
  return loggedIn ? null : AppRoutes.login;
}

GoRouter createAppRouter({GlobalKey<NavigatorState>? navigatorKey}) => GoRouter(
  navigatorKey: navigatorKey,
  initialLocation: AppRoutes.splash,
  routes: appRoutes,
  redirect: authRedirect,
);
