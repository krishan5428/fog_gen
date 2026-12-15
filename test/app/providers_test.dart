import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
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
import 'package:fog_gen_new/core/responses/add_panel_response.dart';
import 'package:fog_gen_new/core/responses/add_vendor_response.dart';
import 'package:fog_gen_new/core/responses/del_user_response.dart';
import 'package:fog_gen_new/core/responses/del_vendor_response.dart';
import 'package:fog_gen_new/core/responses/delete_panel_response.dart';
import 'package:fog_gen_new/core/responses/forgot_pass_response.dart';
import 'package:fog_gen_new/core/responses/get_vendor_response.dart';
import 'package:fog_gen_new/core/responses/login_response.dart';
import 'package:fog_gen_new/core/responses/panel_response.dart';
import 'package:fog_gen_new/core/responses/signup_response.dart';
import 'package:fog_gen_new/core/responses/update_panel_response.dart';
import 'package:fog_gen_new/core/responses/update_user_response.dart';
import 'package:fog_gen_new/features/mqtt/repository/fourg_repository.dart';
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
      ForgotPassResponse(status: true, msg: 'Code sent', maskedEmail: email);

  @override
  Future<SignupResponse> signUp(
    String name,
    String email,
    String mobile,
    String pass,
    String devInfo,
    String deviceId, {
    String otp = '',
  }) async => SignupResponse(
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
  }) async => ForgotPassResponse(
    status: resetOk,
    msg: resetOk ? 'Password reset' : 'Invalid OTP',
  );

  @override
  Future<UpdateUserResponse> updateValue(
    String userId,
    String value,
    String key, {
    String? currentPassword,
  }) async => UpdateUserResponse(msg: 'Updated');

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
  Future<GetVendorResponse> getVendor(String userId) async => GetVendorResponse(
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
  bool throwOnMutate = false;
  bool throwServerUpdatedNoData = false;
  bool returnStatusTrueWithNullData = false;
  String? addedAccNo = 'ACC-101';
  int? addedPnlId = 42;
  int? lastDeletedId;
  bool lastDeletePermanent = false;

  @override
  Future<PanelResponse> getPanels(String userId) async {
    getCalls++;
    return PanelResponse(status: true, panelsData: panels, msg: '');
  }

  @override
  Future<AddPanelResponse> addPanel({
    required String userId,
    required String panelType,
    required String panelName,
    required String site,
    required String panelSimNumber,
    required String adminCode,
    required String adminMobileNumber,
    required String mobileNumberSubId,
    required String mobileNumber1,
    required String mobileNumber2,
    required String mobileNumber3,
    required String mobileNumber4,
    required String mobileNumber5,
    required String mobileNumber6,
    required String mobileNumber7,
    required String mobileNumber8,
    required String mobileNumber9,
    required String mobileNumber10,
    required String address,
    required String cOn,
    required String ip_address,
    required String port_no,
    required String static_ip_address,
    required String static_port_no,
    required String password,
    required bool is_ip_panel,
    required bool is_ip_gsm_panel,
    required String panel_acc_no,
    required String mac_id,
    required String version,
    String imei = '',
  }) async {
    if (throwOnMutate) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      );
    }
    final created = testPanel(
      id: addedPnlId ?? 42,
      name: panelName,
      type: panelType,
      site: site,
      accNo: addedAccNo ?? panel_acc_no,
      imei: imei,
    );
    panels = [created, ...panels];
    return AddPanelResponse(
      status: true,
      msg: 'Panel Added',
      panelAccNo: addedAccNo,
      pnlId: addedPnlId,
    );
  }

  @override
  Future<DeletePanelResponse> deletePanel(
    String userId,
    int panelId, {
    bool permanent = false,
  }) async {
    if (throwOnMutate) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      );
    }
    lastDeletedId = panelId;
    lastDeletePermanent = permanent;
    panels = panels.where((p) => p.pnlId != panelId).toList();
    return DeletePanelResponse(status: true, msg: 'Deleted');
  }

  @override
  Future<UpdatePanelResponse> updatePanelData(
    String userId,
    int panelId,
    String key,
    String value,
  ) async {
    if (throwServerUpdatedNoData) {
      throw Exception('SERVER_UPDATED_BUT_NO_DATA');
    }
    if (throwOnMutate) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      );
    }
    if (returnStatusTrueWithNullData) {
      return UpdatePanelResponse(status: true, msg: 'Updated', panelData: null);
    }
    final current = panels.firstWhere((p) => p.pnlId == panelId);
    final jsonMap = current.toJson()..[key] = value;
    final updated = PanelData.fromJson(jsonMap);
    panels = [
      for (final p in panels)
        if (p.pnlId == panelId) updated else p,
    ];
    return UpdatePanelResponse(
      status: true,
      msg: 'Updated',
      panelData: updated,
    );
  }

  @override
  Future<UpdatePanelResponse> updatePanelDataInList(
    String userId,
    int panelId,
    List<String> keys,
    List<dynamic> values,
  ) async {
    if (throwOnMutate) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      );
    }
    if (returnStatusTrueWithNullData) {
      return UpdatePanelResponse(
        status: true,
        msg: 'Updated List',
        panelData: null,
      );
    }
    final current = panels.firstWhere((p) => p.pnlId == panelId);
    final jsonMap = current.toJson();
    for (var i = 0; i < keys.length; i++) {
      jsonMap[keys[i]] = values[i];
    }
    final updated = PanelData.fromJson(jsonMap);
    panels = [
      for (final p in panels)
        if (p.pnlId == panelId) updated else p,
    ];
    return UpdatePanelResponse(
      status: true,
      msg: 'Updated List',
      panelData: updated,
    );
  }
}

class _FakeFourGRepository extends Fake implements FourGRepository {
  bool connectOk = true;
  String? panelIdReply = 'OK\$0\$0\$0\$0\$0\$ACC-101';
  String? telephoneReply = '9999999999';
  String? destinationReply = '182.73.129.27,05600';

  @override
  Future<bool> connectPanel({
    required String imei,
    required String passcode,
  }) async => connectOk;

  @override
  Future<void> assignPanelId({
    required String imei,
    required String passcode,
    required String panelId,
  }) async {}

  @override
  Future<String?> readPanelId({
    required String imei,
    required String passcode,
  }) async => panelIdReply;

  @override
  Future<void> assignAdminNumber({
    required String imei,
    required String passcode,
    required String adminNumber,
  }) async {}

  @override
  Future<String?> readTelephoneSettings({
    required String imei,
    required String passcode,
  }) async => telephoneReply;

  @override
  Future<bool> assignDestinationSettings({
    required String imei,
    required String passcode,
    String type = '1',
    String ip = '182.73.129.27',
    String port = '05600',
    String ip2 = '0.0.0.0',
    String port2 = '00000',
  }) async => true;

  @override
  Future<String?> readDestinationSettings({
    required String imei,
    required String passcode,
  }) async => destinationReply;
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
  _FakeFourGRepository? fourGRepo,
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
      if (fourGRepo != null)
        fourGRepositoryProvider.overrideWithValue(fourGRepo),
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

      final res = await container
          .read(authProvider.notifier)
          .login(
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

    test(
      'login failure and resetPassword flows update AuthState cleanly',
      () async {
        final userRepo = _FakeUserRepo()..loginOk = false;
        final container = _makeContainer(userRepo: userRepo);

        final fail = await container
            .read(authProvider.notifier)
            .login(mobile: '9876543210', password: 'bad');
        expect(fail.event, AuthEvent.loginFailure);
        expect(fail.message, 'Invalid mobile or password');
        expect(fail.isLoggedIn, isFalse);

        final otp = await container
            .read(authProvider.notifier)
            .forgotPassword(mobile: '9876543210');
        expect(otp.event, AuthEvent.forgotOtpSent);
        expect(otp.maskedEmail, 'r***@example.com');

        final reset = await container
            .read(authProvider.notifier)
            .resetPassword(
              identifier: '9876543210',
              otp: '123456',
              newPassword: 'newpassword',
            );
        expect(reset.event, AuthEvent.passwordResetSuccess);
      },
    );
  });

  group('vendorProvider', () {
    test('addVendor caches vendor and resets on auth logout', () async {
      final userRepo = _FakeUserRepo();
      final vendorRepo = _FakeVendorRepo();
      final container = _makeContainer(
        userRepo: userRepo,
        vendorRepo: vendorRepo,
      );

      await container
          .read(authProvider.notifier)
          .login(mobile: '9876543210', password: 'secret');

      final added = await container
          .read(vendorProvider.notifier)
          .addVendor(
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
    test(
      'loads panels, applies siteFilter, and reacts to hub_changed & logout',
      () async {
        final p1 = testPanel(id: 1, name: 'Main Gate', site: 'HQ');
        final p2 = testPanel(id: 2, name: 'Vault', site: 'Branch');
        final panelRepo = _FakePanelRepo([p1, p2]);
        final container = _makeContainer(panelRepo: panelRepo);

        await container
            .read(authProvider.notifier)
            .login(mobile: '9876543210', password: 'secret');

        await container.read(panelsProvider.notifier).getPanels(userId: '7');
        final state = container.read(panelsProvider);
        expect(state.panels.length, 2);
        expect(state.fromServer, isTrue);

        container.read(siteFilterProvider.notifier).setFilter('HQ');
        expect(
          state.filtered(container.read(siteFilterProvider)).single.panelName,
          'Main Gate',
        );

        container
            .read(panelSimMapProvider.notifier)
            .updateFromPanels(state.panels);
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
      },
    );

    test(
      'siteNames, panelSimNumbers, and panelTypeFilterProvider filter list',
      () async {
        final p1 = testPanel(
          id: 1,
          name: 'F1',
          type: 'FOGGER PANEL',
          site: 'HQ',
        );
        final p2 = testPanel(id: 2, name: 'G4', type: '4GCOM', site: 'Branch');
        final container = _makeContainer(panelRepo: _FakePanelRepo([p1, p2]));

        await container.read(panelsProvider.notifier).getPanels(userId: '7');
        final state = container.read(panelsProvider);
        expect(state.siteNames, ['Branch', 'HQ']);
        expect(state.panelSimNumbers, ['9876543210']);

        container.read(panelTypeFilterProvider.notifier).setFilter('4GCOM');
        expect(
          state
              .filtered(
                null,
                typeFilter: container.read(panelTypeFilterProvider),
              )
              .single
              .panelName,
          'G4',
        );

        container.read(panelTypeFilterProvider.notifier).clear();
        expect(container.read(panelTypeFilterProvider), 'ALL');
      },
    );

    test(
      'addPanel online/offline and deletePanel online/offline behave cleanly',
      () async {
        final existing = testPanel(id: 1, name: 'Existing', site: 'HQ');
        final panelRepo = _FakePanelRepo([existing]);
        final container = _makeContainer(panelRepo: panelRepo);
        final notifier = container.read(panelsProvider.notifier);

        await notifier.getPanels(userId: '7');

        await notifier.addPanel(
          userId: '7',
          panelType: 'FOGGER PANEL',
          panelName: 'New Fogger',
          site: 'HQ',
          panelSimNumber: '9876543211',
          adminCode: '1234',
          adminMobileNumber: '9999999999',
          mobileNumberSubId: '0',
          mobileNumber1: '9999999999',
          mobileNumber2: '',
          mobileNumber3: '',
          mobileNumber4: '',
          mobileNumber5: '',
          mobileNumber6: '',
          mobileNumber7: '',
          mobileNumber8: '',
          mobileNumber9: '',
          mobileNumber10: '',
          address: 'Addr',
          cOn: '2026-12-14',
          is_ip_gsm_panel: true,
          is_ip_panel: false,
          ip_address: '',
          port_no: '',
          static_ip_address: '',
          static_port_no: '',
          password: '1234',
          mac_id: '',
          version: '',
        );

        var state = container.read(panelsProvider);
        expect(state.event, PanelEvent.addSuccess);
        expect(state.addedPanelAccNo, 'ACC-101');

        // Offline addPanel queues into PENDING_ADDS_KEY.
        panelRepo.throwOnMutate = true;
        await notifier.addPanel(
          userId: '7',
          panelType: 'FOGGER PANEL',
          panelName: 'Offline Fogger',
          site: 'HQ',
          panelSimNumber: '9876543212',
          adminCode: '1234',
          adminMobileNumber: '9999999999',
          mobileNumberSubId: '0',
          mobileNumber1: '9999999999',
          mobileNumber2: '',
          mobileNumber3: '',
          mobileNumber4: '',
          mobileNumber5: '',
          mobileNumber6: '',
          mobileNumber7: '',
          mobileNumber8: '',
          mobileNumber9: '',
          mobileNumber10: '',
          address: 'Addr',
          cOn: '2026-12-14',
          is_ip_gsm_panel: true,
          is_ip_panel: false,
          ip_address: '',
          port_no: '',
          static_ip_address: '',
          static_port_no: '',
          password: '1234',
          mac_id: '',
          version: '',
        );
        state = container.read(panelsProvider);
        expect(state.event, PanelEvent.addSuccess);
        expect(state.eventMessage, 'Saved Offline.');
        expect(
          await SharedPreferenceHelper.getString(
            PanelsNotifier.PENDING_ADDS_KEY,
          ),
          contains('Offline Fogger'),
        );

        // Online deletePanel succeeds.
        panelRepo.throwOnMutate = false;
        await notifier.deletePanel(userId: '7', panelId: 1);
        state = container.read(panelsProvider);
        expect(state.event, PanelEvent.deleteSuccess);
        expect(panelRepo.lastDeletedId, 1);

        // Offline deletePanel queues into PENDING_DELETES_KEY.
        panelRepo.throwOnMutate = true;
        await notifier.deletePanel(userId: '7', panelId: 42);
        state = container.read(panelsProvider);
        expect(state.event, PanelEvent.deleteSuccess);
        expect(state.eventMessage, 'Deleted Offline');
        expect(
          await SharedPreferenceHelper.getString(
            PanelsNotifier.PENDING_DELETES_KEY,
          ),
          contains('42'),
        );
      },
    );

    test(
      'G4 provisioning succeeds and rolls back on read-back failure',
      () async {
        final panelRepo = _FakePanelRepo(const []);
        final fourGRepo = _FakeFourGRepository();
        final container = _makeContainer(
          panelRepo: panelRepo,
          fourGRepo: fourGRepo,
        );
        final notifier = container.read(panelsProvider.notifier)
          ..fourGWriteSettle = Duration.zero;

        await notifier.addPanel(
          userId: '7',
          panelType: '4GCOM',
          panelName: '4GCOM-PRO',
          site: 'Lab',
          panelSimNumber: '9876543210',
          adminCode: '1234',
          adminMobileNumber: '9999999999',
          mobileNumberSubId: '0',
          mobileNumber1: '',
          mobileNumber2: '',
          mobileNumber3: '',
          mobileNumber4: '',
          mobileNumber5: '',
          mobileNumber6: '',
          mobileNumber7: '',
          mobileNumber8: '',
          mobileNumber9: '',
          mobileNumber10: '',
          address: 'Addr',
          cOn: '2026-12-14',
          is_ip_gsm_panel: false,
          is_ip_panel: false,
          ip_address: '',
          port_no: '',
          static_ip_address: '',
          static_port_no: '',
          password: '1234',
          mac_id: '',
          version: '',
          imei: '123456789012345',
        );
        var state = container.read(panelsProvider);
        expect(state.event, PanelEvent.addSuccess);
        expect(state.addedPanelAccNo, 'ACC-101');

        // Rollback when destination verification fails.
        fourGRepo.destinationReply = 'WRONG';
        await notifier.addPanel(
          userId: '7',
          panelType: '4GCOM',
          panelName: '4GCOM-PRO',
          site: 'Lab',
          panelSimNumber: '9876543210',
          adminCode: '1234',
          adminMobileNumber: '9999999999',
          mobileNumberSubId: '0',
          mobileNumber1: '',
          mobileNumber2: '',
          mobileNumber3: '',
          mobileNumber4: '',
          mobileNumber5: '',
          mobileNumber6: '',
          mobileNumber7: '',
          mobileNumber8: '',
          mobileNumber9: '',
          mobileNumber10: '',
          address: 'Addr',
          cOn: '2026-12-14',
          is_ip_gsm_panel: false,
          is_ip_panel: false,
          ip_address: '',
          port_no: '',
          static_ip_address: '',
          static_port_no: '',
          password: '1234',
          mac_id: '',
          version: '',
          imei: '123456789012345',
        );
        state = container.read(panelsProvider);
        expect(state.event, PanelEvent.addFailure);
        expect(panelRepo.lastDeletedId, 42);
        expect(panelRepo.lastDeletePermanent, isTrue);
      },
    );

    test(
      'updatePanelData handles SERVER_UPDATED_BUT_NO_DATA & updatePanelDataList',
      () async {
        final p1 = testPanel(id: 1, name: 'Gate', site: 'OldSite');
        final panelRepo = _FakePanelRepo([p1]);
        final container = _makeContainer(panelRepo: panelRepo);
        final notifier = container.read(panelsProvider.notifier);

        await notifier.getPanels(userId: '7');

        await notifier.updatePanelDataList(
          userId: '7',
          panelId: 1,
          keys: ['site_name', 'site_address'],
          values: ['NewSite', 'NewAddr'],
          flow: PanelActionFlow.changeAddress,
        );
        var state = container.read(panelsProvider);
        expect(state.event, PanelEvent.updateSuccess);
        expect(state.actionFlow, PanelActionFlow.changeAddress);
        expect(state.updatedPanel?.siteName, 'NewSite');

        panelRepo.throwServerUpdatedNoData = true;
        await notifier.updatePanelData(
          userId: '7',
          panelId: 1,
          key: 'admin_mobile_number',
          value: '8888888888',
          flow: PanelActionFlow.changeAdminNumber,
        );
        state = container.read(panelsProvider);
        expect(state.event, PanelEvent.updateSuccess);
        expect(state.updatedPanel?.adminMobileNumber, '8888888888');

        panelRepo.throwServerUpdatedNoData = false;
        panelRepo.returnStatusTrueWithNullData = true;
        await notifier.updatePanelData(
          userId: '7',
          panelId: 1,
          key: 'site_name',
          value: 'NullDataSite',
          flow: PanelActionFlow.updateDetails,
        );
        state = container.read(panelsProvider);
        expect(state.isMutating, isFalse);
        expect(state.event, PanelEvent.updateSuccess);
        expect(state.updatedPanel?.siteName, 'NullDataSite');

        await notifier.updatePanelDataList(
          userId: '7',
          panelId: 1,
          keys: ['site_name', 'site_address'],
          values: ['ListNullSite', 'ListNullAddr'],
          flow: PanelActionFlow.updateDetails,
        );
        state = container.read(panelsProvider);
        expect(state.isMutating, isFalse);
        expect(state.event, PanelEvent.updateSuccess);
        expect(state.updatedPanel?.siteName, 'ListNullSite');
        expect(state.updatedPanel?.siteAddress, 'ListNullAddr');
      },
    );
  });

  group('notificationsProvider', () {
    test(
      'fetches server inbox, marks read, clears all, and falls back offline',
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

        // clearAll wipes state + local inbox.
        notifRepo.online = true;
        notifRepo.markedAll = false;
        await container.read(notificationsProvider.notifier).clearAll();
        state = container.read(notificationsProvider);
        expect(state.items, isEmpty);
        expect(state.unreadCount, 0);
        expect(notifRepo.markedAll, isTrue);
        expect(await AlertInbox.list(), isEmpty);
      },
    );
  });
}
