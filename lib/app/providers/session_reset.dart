import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_provider.dart';
import 'panels_provider.dart';

/// Ends the user's session and clears everything kept for that user, so a
/// different user logging in on the same phone starts clean.
///
/// Used by every way out: logout, account changes and an expired token (401,
/// with [callServer] false). Vendor and notifications clear themselves when
/// [authProvider] goes to logged out; the rest is cleared here.
Future<void> endUserSession(
  ProviderContainer container, {
  bool callServer = true,
}) async {
  await container.read(authProvider.notifier).logout(callServer: callServer);
  container.read(panelsProvider.notifier).reset();
  container.read(siteFilterProvider.notifier).clear();
  container.read(panelTypeFilterProvider.notifier).clear();
  container.read(panelSimMapProvider.notifier).clear();
}
