import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/notifications_provider.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/app/providers/session_reset.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/core/responses/login_response.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_vendor_providers_test.dart'
    show FakeUserRepo, FakeVendorRepo, user;

/// Logs user A in and fills everything kept per user.
Future<ProviderContainer> loggedInWithData() async {
  SharedPreferences.setMockInitialValues({});
  final repo = FakeUserRepo()
    ..login_ = LoginResponse(status: true, token: 't', msg: 'ok', data: user());
  final container = ProviderContainer(
    overrides: [
      userRepoProvider.overrideWithValue(repo),
      vendorRepoProvider.overrideWithValue(FakeVendorRepo()),
    ],
  );
  addTearDown(container.dispose);
  // Keep the per-user providers alive, as the open screens would.
  for (final p in [vendorProvider, notificationsProvider]) {
    container.listen(p, (_, _) {});
  }

  await container.read(authProvider.notifier).login(mobile: '9', password: 'p');
  await container.read(vendorProvider.notifier).fetchVendor(userId: '5');
  container.read(siteFilterProvider.notifier).setFilter('Site A');
  container.read(panelTypeFilterProvider.notifier).setFilter('G4');
  container.read(panelSimMapProvider.notifier).setMapping('10', '9999999999');

  expect(container.read(authProvider).isLoggedIn, isTrue);
  expect(container.read(vendorProvider).vendor, isNotNull);
  return container;
}

void expectNothingLeftOfUserA(ProviderContainer c) {
  final auth = c.read(authProvider);
  expect(auth.isLoggedIn, isFalse);
  expect(auth.user, isNull);
  expect(auth.token, '');
  expect(c.read(vendorProvider).vendor, isNull);
  expect(c.read(notificationsProvider).items, isEmpty);
  expect(c.read(siteFilterProvider), isNull);
  expect(c.read(panelTypeFilterProvider), 'ALL');
  expect(c.read(panelSimMapProvider), isEmpty);
  expect(c.read(panelsProvider).panels, isEmpty);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'logout clears every per-user state, not just auth and panels',
    () async {
      final c = await loggedInWithData();
      await endUserSession(c);
      expectNothingLeftOfUserA(c);
      expect(await SharedPreferenceHelper.getLoginState(), isFalse);
    },
  );

  test('expired token (401, no server call) clears the same and marks '
      'auth logged out', () async {
    final c = await loggedInWithData();
    await endUserSession(c, callServer: false);
    expectNothingLeftOfUserA(c);
    expect(c.read(authProvider).event, AuthEvent.loggedOut);
  });
}
