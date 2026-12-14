import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/notifications_provider.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/data/pojo/user_data.dart';
import 'package:fog_gen_new/core/data/pojo/vendor_data.dart';
import 'package:fog_gen_new/core/notifications/alert_inbox.dart';
import 'package:fog_gen_new/core/notifications/notification_manager.dart';
import 'package:fog_gen_new/core/notifications/notification_repository.dart';
import 'package:fog_gen_new/core/repo/panel_repo.dart';
import 'package:fog_gen_new/core/repo/user_repo.dart';
import 'package:fog_gen_new/core/repo/vendor_repo.dart';
import 'package:fog_gen_new/core/responses/add_vendor_response.dart';
import 'package:fog_gen_new/core/responses/del_user_response.dart';
import 'package:fog_gen_new/core/responses/del_vendor_response.dart';
import 'package:fog_gen_new/core/responses/forgot_pass_response.dart';
import 'package:fog_gen_new/core/responses/get_vendor_response.dart';
import 'package:fog_gen_new/core/responses/login_response.dart';
import 'package:fog_gen_new/core/responses/panel_response.dart';
import 'package:fog_gen_new/core/responses/signup_response.dart';
import 'package:fog_gen_new/core/responses/update_user_response.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';

class _FakeUserRepo extends Fake implements UserRepo {
  bool loginOk = true;
  bool resetOk = true;
  bool deleteOk = true;
  int logoutCalls = 0;

  @override
  Future<LoginResponse> login(
    String mobile,
    String password,
    String fcmToken,
  ) async {
    if (!loginOk) {
      return LoginResponse(
        status: false,
        token: '',
        msg: 'Invalid mobile or password',
      );
    }
    return LoginResponse(
      status: true,
      msg: 'Login successful',
      token: 'jwt-123',
      vendorAdded: true,
      data: UserData.fromJson({
        'usr_id': 7,
        'name': 'Riya',
        'email': 'riya@example.com',
        'mobile': mobile,
      }),
    );
  }

  @override
  Future<ForgotPassResponse> sendSignupEmailCode({
    required String email,
    String mobile = '',
  }) async =>
      ForgotPassResponse(
        status: true,
        msg: 'Code sent',
        maskedEmail: email,
      );

  @override
  Future<SignupResponse> signUp(
    String name,
    String email,
    String mobile,
    String pass,
    String devInfo,
    String deviceId, {
    String otp = '',
  }) async =>
      SignupResponse(
        status: true,
        msg: 'Signed up',
        token: 'jwt-signup',
        vendorAdded: false,
        data: UserData.fromJson({
          'usr_id': 8,
          'name': name,
          'email': email,
          'mobile': mobile,
        }),
      );

  @override
  Future<ForgotPassResponse> forgotPass(String mobile) async =>
      ForgotPassResponse(
        status: true,
        msg: 'OTP sent',
        maskedEmail: 'r***@example.com',
      );

  @override
  Future<ForgotPassResponse> resetPassword({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async =>
      ForgotPassResponse(
        status: resetOk,
        msg: resetOk ? 'Password reset' : 'Invalid OTP',
      );

  @override
  Future<UpdateUserResponse> updateValue(
    String userId,
    String value,
    String key, {
    String? currentPassword,
  }) async =>
      UpdateUserResponse(msg: 'Updated');

  @override
  Future<DeleteUserResponse> deleteUser(String mobile, String password) async =>
      DeleteUserResponse(
        status: deleteOk,
        msg: deleteOk ? 'Deleted' : 'Wrong password',
      );

  @override
  Future<void> logout({String? userId, String? deviceToken}) async {
    logoutCalls++;
  }
}

class _FakeVendorRepo extends Fake implements VendorRepo {
  VendorData? stored;

  @override
  Future<GetVendorResponse> getVendor(String userId) async =>
      GetVendorResponse(
        status: stored != null,
        vendorData: stored != null ? [stored!] : const [],
      );

  @override
  Future<AddVendorResponse> addVendor(
    String userId,
    String vendorName,
    String vendorEmail,
    String vendorMobile,
    String vendorAddress,
    String createdAt,
  ) async {
    stored = VendorData(
      user_id: userId,
      vendor_name: vendorName,
      vendor_email: vendorEmail,
      vendor_mobile: vendorMobile,
      vendor_address: vendorAddress,
    );
    return AddVendorResponse(status: true, msg: 'Vendor added', vendorId: 11);
  }

  @override
  Future<DeleteVendorResponse> deleteVendor(String vendorMobile) async {
    stored = null;
    return DeleteVendorResponse(status: true, msg: 'Vendor deleted');
  }
}

class _FakePanelRepo extends Fake implements PanelRepo {
  _FakePanelRepo(this.panels);
  List<PanelData> panels;
  int getCalls = 0;

  @override
  Future<PanelResponse> getPanels(String userId) async {
    getCalls++;
    return PanelResponse(status: true, panelsData: panels, msg: '');
  }
}

class _FakeNotificationRepo implements NotificationRepository {
  bool online = true;
  List<AlertItem> serverItems = [];
  int? lastMarkedId;
  bool markedAll = false;

  @override
  Future<NotificationsFetchResult> fetchNotifications() async {
    if (!online) {
      return const NotificationsFetchResult(
        ok: false,
        unreadCount: 0,
        items: [],
        msg: 'Offline',
      );
    }
    return NotificationsFetchResult(
      ok: true,
      unreadCount: serverItems.where((e) => !e.isRead).length,
      items: serverItems,
    );
  }

  @override
  Future<bool> markNotificationsRead({int? id}) async {
    if (id != null) {
      lastMarkedId = id;
    } else {
      markedAll = true;
    }
    return online;
  }
}

ProviderContainer _makeContainer({
  _FakeUserRepo? userRepo,
  _FakeVendorRepo? vendorRepo,
  _FakePanelRepo? panelRepo,
  _FakeNotificationRepo? notificationRepo,
}) {
  final container = ProviderContainer(
    overrides: [
      userRepoProvider.overrideWithValue(userRepo ?? _FakeUserRepo()),
      vendorRepoProvider.overrideWithValue(vendorRepo ?? _FakeVendorRepo()),
      panelRepoProvider.overrideWithValue(
        panelRepo ?? _FakePanelRepo(const []),
      ),
      notificationRepoProvider.overrideWithValue(
        notificationRepo ?? _FakeNotificationRepo(),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  setUp(setUpHarness);

  group('authProvider', () {
    test('login success persists token/user and logout resets state', () async {
      SharedPreferences.setMockInitialValues({});
      final userRepo = _FakeUserRepo();
      final container = _makeContainer(userRepo: userRepo);

      final res = await container.read(authProvider.notifier).login(
            mobile: '9876543210',
            password: 'secret',
            deviceToken: 'fcm-1',
            deviceType: 'android',
          );

      expect(res.event, AuthEvent.loginSuccess);
      expect(res.isLoggedIn, isTrue);
      expect(res.vendorAdded, isTrue);
      expect(res.user?.usrId, 7);
      expect(await SharedPreferenceHelper.getToken(), 'jwt-123');
      expect(await SharedPreferenceHelper.getLoginState(), isTrue);

      await container.read(authProvider.notifier).logout();
      final afterLogout = container.read(authProvider);
      expect(userRepo.logoutCalls, 1);
      expect(afterLogout.isLoggedIn, isFalse);
      expect(afterLogout.user, isNull);
      expect(await SharedPreferenceHelper.getLoginState(), isFalse);
    });

    test('login failure and resetPassword flows update AuthState cleanly',
        () async {
      final userRepo = _FakeUserRepo()..loginOk = false;
      final container = _makeContainer(userRepo: userRepo);

      final fail = await container.read(authProvider.notifier).login(
            mobile: '9876543210',
            password: 'bad',
          );
      expect(fail.event, AuthEvent.loginFailure);
      expect(fail.message, 'Invalid mobile or password');
      expect(fail.isLoggedIn, isFalse);

      final otp = await container
          .read(authProvider.notifier)
          .forgotPassword(mobile: '9876543210');
      expect(otp.event, AuthEvent.forgotOtpSent);
      expect(otp.maskedEmail, 'r***@example.com');

      final reset = await container.read(authProvider.notifier).resetPassword(
            identifier: '9876543210',
            otp: '123456',
            newPassword: 'newpassword',
          );
      expect(reset.event, AuthEvent.passwordResetSuccess);
    });
  });

  group('vendorProvider', () {
    test('addVendor caches vendor and resets on auth logout', () async {
      final userRepo = _FakeUserRepo();
      final vendorRepo = _FakeVendorRepo();
      final container = _makeContainer(
        userRepo: userRepo,
        vendorRepo: vendorRepo,
      );

      await container.read(authProvider.notifier).login(
            mobile: '9876543210',
            password: 'secret',
          );

      final added = await container.read(vendorProvider.notifier).addVendor(
            userId: '7',
            vendorName: 'Securico Partner',
            vendorEmail: 'p@securico.in',
            vendorMobile: '9000000001',
            vendorAddress: 'Gurugram',
            createdAt: '2026-12-14 12:00:00',
          );

      expect(added.event, VendorEvent.addSuccess);
      expect(added.vendor?.vendor_name, 'Securico Partner');
      expect(
        (await SharedPreferenceHelper.getVendorData())?.vendor_mobile,
        '9000000001',
      );

      await container.read(authProvider.notifier).logout();
      expect(container.read(vendorProvider).vendor, isNull);
    });
  });

  group('panelsProvider & siteFilterProvider & panelSimMapProvider', () {
    test('loads panels, applies siteFilter, and reacts to hub_changed & logout',
        () async {
      final p1 = testPanel(id: 1, name: 'Main Gate', site: 'HQ');
      final p2 = testPanel(id: 2, name: 'Vault', site: 'Branch');
      final panelRepo = _FakePanelRepo([p1, p2]);
      final container = _makeContainer(panelRepo: panelRepo);

      await container.read(authProvider.notifier).login(
            mobile: '9876543210',
            password: 'secret',
          );

      await container.read(panelsProvider.notifier).getPanels(userId: '7');
      final state = container.read(panelsProvider);
      expect(state.panels.length, 2);
      expect(state.fromServer, isTrue);

      container.read(siteFilterProvider.notifier).setFilter('HQ');
      expect(
        state.filtered(container.read(siteFilterProvider)).single.panelName,
        'Main Gate',
      );

      container.read(panelSimMapProvider.notifier).updateFromPanels(state.panels);
      expect(container.read(panelSimMapProvider)['1'], '9876543210');

      container.read(panelsProvider.notifier).pausePolling();
      expect(container.read(panelsProvider).isPollingPaused, isTrue);
      container.read(panelsProvider.notifier).resumePolling();
      expect(container.read(panelsProvider).isPollingPaused, isFalse);

      // Silent hub_changed push triggers refresh through PanelsNotifier.
      panelRepo.panels = [p1, p2, testPanel(id: 3, name: 'Server Room')];
      await NotificationManager.instance.handleForegroundMessage(
        const RemoteMessage(data: {'category': 'hub_changed'}),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(panelsProvider).panels.length, 3);

      // Logout resets panelsProvider.
      await container.read(authProvider.notifier).logout();
      expect(container.read(panelsProvider).panels, isEmpty);
    });
  });

  group('notificationsProvider', () {
    test('fetches server inbox, marks read, and falls back offline',
        () async {
      final notifRepo = _FakeNotificationRepo()
        ..serverItems = [
          AlertItem(
            id: 'srv:10',
            serverId: 10,
            title: 'Intrusion',
            body: 'Zone 1',
            panelId: '1001',
            time: DateTime(2026, 12, 14, 10, 0),
          ),
          AlertItem(
            id: 'srv:11',
            serverId: 11,
            title: 'Battery Low',
            body: 'System',
            panelId: '1002',
            time: DateTime(2026, 12, 14, 10, 5),
            isRead: true,
          ),
        ];

      final container = _makeContainer(notificationRepo: notifRepo);
      await container.read(notificationsProvider.notifier).loadInbox();

      var state = container.read(notificationsProvider);
      expect(state.fromServer, isTrue);
      expect(state.items.length, 2);
      expect(state.unreadCount, 1);

      await container
          .read(notificationsProvider.notifier)
          .markItemRead(state.items.first);
      state = container.read(notificationsProvider);
      expect(notifRepo.lastMarkedId, 10);
      expect(state.unreadCount, 0);

      // Offline fallback reads cached items from AlertInbox.
      notifRepo.online = false;
      await container.read(notificationsProvider.notifier).loadInbox();
      state = container.read(notificationsProvider);
      expect(state.fromServer, isFalse);
      expect(state.items.length, 2);
    });
  });
}
