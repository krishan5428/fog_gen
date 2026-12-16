// ignore_for_file: non_constant_identifier_names
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/core/data/pojo/user_data.dart';
import 'package:fog_gen_new/core/data/pojo/vendor_data.dart';
import 'package:fog_gen_new/core/repo/user_repo.dart';
import 'package:fog_gen_new/core/repo/vendor_repo.dart';
import 'package:fog_gen_new/core/responses/add_vendor_response.dart';
import 'package:fog_gen_new/core/responses/del_user_response.dart';
import 'package:fog_gen_new/core/responses/del_vendor_response.dart';
import 'package:fog_gen_new/core/responses/forgot_pass_response.dart';
import 'package:fog_gen_new/core/responses/get_vendor_response.dart';
import 'package:fog_gen_new/core/responses/login_response.dart';
import 'package:fog_gen_new/core/responses/signup_response.dart';
import 'package:fog_gen_new/core/responses/update_user_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

UserData user() => UserData.fromJson({'usr_id': 5, 'name': 'A'});

class FakeUserRepo extends Fake implements UserRepo {
  LoginResponse login_ = LoginResponse(status: true, token: 't', msg: 'ok');
  bool fail = false;
  String? lastFcm;
  String? lastCurrentPassword;
  String? lastOtp;
  UpdateUserResponse updateUser_ = UpdateUserResponse(msg: 'updated');

  Never _boom() => throw Exception('network down');

  @override
  Future<LoginResponse> login(String m, String p, String fcm) async {
    if (fail) _boom();
    lastFcm = fcm;
    return login_;
  }

  @override
  Future<ForgotPassResponse> sendSignupEmailCode({
    required String email,
    String mobile = '',
  }) async {
    if (fail) _boom();
    return ForgotPassResponse(status: email.contains('@'), msg: 'sent-$email');
  }

  @override
  Future<SignupResponse> signUp(a, b, c, d, e, f, {String otp = ''}) async {
    if (fail) _boom();
    lastOtp = otp;
    return SignupResponse(status: a != 'dup', msg: a == 'dup' ? '' : 'Done');
  }

  @override
  Future<ForgotPassResponse> forgotPass(String mobile) async {
    if (fail) _boom();
    return ForgotPassResponse(
      status: mobile == '1',
      msg: 'm$mobile',
      maskedEmail: mobile == '1' ? 'a***@e.com' : '',
    );
  }

  @override
  Future<ForgotPassResponse> resetPassword({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    if (fail) _boom();
    return ForgotPassResponse(status: otp == '123456', msg: 'reset-$otp');
  }

  @override
  Future<UpdateUserResponse> updateValue(
    a,
    b,
    c, {
    String? currentPassword,
  }) async {
    if (fail) _boom();
    lastCurrentPassword = currentPassword;
    return updateUser_;
  }

  @override
  Future<DeleteUserResponse> deleteUser(a, b) async {
    if (fail) _boom();
    return DeleteUserResponse(status: true, msg: 'deleted');
  }
}

class FakeVendorRepo extends Fake implements VendorRepo {
  bool fail = false;
  bool ok = true;

  @override
  Future<GetVendorResponse> getVendor(String userId) async {
    if (fail) throw Exception('x');
    return GetVendorResponse(
      status: ok,
      vendorData: [
        VendorData(
          user_id: userId,
          vendor_name: 'V',
          vendor_email: '',
          vendor_mobile: '1',
          vendor_address: '',
        ),
      ],
    );
  }

  @override
  Future<AddVendorResponse> addVendor(a, b, c, d, e, f) async {
    if (fail) throw Exception('x');
    return AddVendorResponse(
      status: ok,
      msg: ok ? 'added' : 'dup',
      vendorId: 1,
    );
  }

  @override
  Future<AddVendorResponse> updateVendor(a, b, c, d, e) async {
    if (fail) throw Exception('x');
    return AddVendorResponse(
      status: ok,
      msg: ok ? 'updated' : 'bad vendor',
      vendorId: 1,
    );
  }

  @override
  Future<DeleteVendorResponse> deleteVendor(String m) async {
    if (fail) throw Exception('x');
    return DeleteVendorResponse(status: ok, msg: ok ? 'gone' : 'missing');
  }
}

void main() {
  group('AuthNotifier', () {
    late FakeUserRepo repo;
    late ProviderContainer container;
    late List<AuthState> recorded;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repo = FakeUserRepo();
      recorded = [];
      container = ProviderContainer(
        overrides: [userRepoProvider.overrideWithValue(repo)],
      );
      container.listen<AuthState>(
        authProvider,
        (_, next) => recorded.add(next),
      );
    });

    tearDown(() => container.dispose());

    AuthNotifier auth() => container.read(authProvider.notifier);

    test(
      'login success carries the user; empty FCM token sent as ""',
      () async {
        repo.login_ = LoginResponse(
          status: true,
          token: 't',
          msg: 'ok',
          data: user(),
        );
        final s = await auth().login(mobile: '9', password: 'p');
        expect(recorded.first.isLoading, isTrue);
        expect(s.event, AuthEvent.loginSuccess);
        expect(s.user?.usrId, 5);
        expect(s.vendorAdded, isFalse);
        expect(repo.lastFcm, '');
      },
    );

    test('login passes vendor_added on to the screen', () async {
      repo.login_ = LoginResponse(
        status: true,
        token: 't',
        msg: 'ok',
        data: user(),
        vendorAdded: true,
      );
      final s = await auth().login(
        mobile: '9',
        password: 'p',
        deviceToken: 'x',
      );
      expect(s.vendorAdded, isTrue);
    });

    test('login: status true but no user data → failure', () async {
      final s = await auth().login(
        mobile: '9',
        password: 'p',
        deviceToken: 'x',
      );
      expect(s.event, AuthEvent.loginFailure);
      expect(s.message, 'ok');
    });

    test('login rejected with empty msg → "Login failed"', () async {
      repo.login_ = LoginResponse(status: false, token: '', msg: '');
      final s = await auth().login(
        mobile: '9',
        password: 'p',
        deviceToken: 'x',
      );
      expect(s.event, AuthEvent.loginFailure);
      expect(s.message, 'Login failed');
    });

    test('login network error → failure', () async {
      repo.fail = true;
      final s = await auth().login(
        mobile: '9',
        password: 'p',
        deviceToken: 'x',
      );
      expect(s.event, AuthEvent.loginFailure);
    });

    test('signup success / rejected with empty msg', () async {
      var s = await auth().signUp(
        name: 'a',
        email: '',
        mobile: '',
        password: '',
        devInfo: '',
        deviceId: '',
      );
      expect(s.event, AuthEvent.signupSuccess);
      expect(s.message, 'Done');

      s = await auth().signUp(
        name: 'dup',
        email: '',
        mobile: '',
        password: '',
        devInfo: '',
        deviceId: '',
      );
      expect(s.event, AuthEvent.signupFailure);
      expect(s.message, 'Signup failed');
    });

    test(
      'forgot password empty mobile → error without calling server',
      () async {
        repo.fail = true;
        final s = await auth().forgotPassword(mobile: '');
        expect(s.event, AuthEvent.forgotOtpFailure);
        expect(s.message, 'Mobile cannot be empty');
      },
    );

    test(
      'forgot password and reset password success, rejection & error',
      () async {
        var s = await auth().forgotPassword(mobile: '1');
        expect(s.event, AuthEvent.forgotOtpSent);
        expect(s.message, 'm1');
        expect(s.maskedEmail, 'a***@e.com');

        s = await auth().resetPassword(
          identifier: '1',
          otp: '123456',
          newPassword: 'newpass',
        );
        expect(s.event, AuthEvent.passwordResetSuccess);
        expect(s.message, 'reset-123456');

        s = await auth().resetPassword(
          identifier: '1',
          otp: '000000',
          newPassword: 'newpass',
        );
        expect(s.event, AuthEvent.passwordResetFailure);
        expect(s.message, 'reset-000000');

        s = await auth().forgotPassword(mobile: '2');
        expect(s.event, AuthEvent.forgotOtpFailure);
        expect(s.message, 'm2');

        repo.fail = true;
        s = await auth().forgotPassword(mobile: '1');
        expect(s.event, AuthEvent.forgotOtpFailure);
        expect(s.message, 'Something went wrong. Please try again.');
      },
    );

    test('sendSignupEmailCode and signUp pass otp', () async {
      var s = await auth().sendSignupEmailCode(
        email: 'a@b.com',
        mobile: '9999999999',
      );
      expect(s.event, AuthEvent.signupOtpSent);
      expect(s.message, 'sent-a@b.com');

      s = await auth().sendSignupEmailCode(email: 'bad', mobile: '9999999999');
      expect(s.event, AuthEvent.signupOtpFailure);

      s = await auth().signUp(
        name: 'a',
        email: 'a@b.com',
        mobile: '9999999999',
        password: 'pw',
        devInfo: 'android',
        deviceId: 'fcm',
        otp: '654321',
      );
      expect(s.event, AuthEvent.signupSuccess);
      expect(s.message, 'Done');
      expect(repo.lastOtp, '654321');
    });

    test('update and delete user, and their network errors', () async {
      var s = await auth().updateUser(
        userId: '5',
        value: 'v',
        key: 'password',
        currentPassword: 'old',
      );
      expect(s.event, AuthEvent.updateSuccess);
      expect(s.message, 'updated');
      expect(repo.lastCurrentPassword, 'old');

      s = await auth().deleteUser(mobile: '9', password: 'p');
      expect(s.event, AuthEvent.deleteSuccess);
      expect(s.message, 'deleted');

      repo.updateUser_ = UpdateUserResponse(
        status: false,
        msg: 'Current password is incorrect',
      );
      s = await auth().updateUser(
        userId: '5',
        value: 'v',
        key: 'password',
        currentPassword: 'wrong',
      );
      expect(s.event, AuthEvent.updateFailure);
      expect(s.message, 'Current password is incorrect');

      repo.fail = true;
      s = await auth().updateUser(userId: '5', value: 'v', key: 'k');
      expect(s.event, AuthEvent.updateFailure);
      s = await auth().deleteUser(mobile: '9', password: 'p');
      expect(s.event, AuthEvent.deleteFailure);
    });
  });

  group('VendorNotifier', () {
    late FakeVendorRepo repo;
    late ProviderContainer container;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repo = FakeVendorRepo();
      container = ProviderContainer(
        overrides: [vendorRepoProvider.overrideWithValue(repo)],
      );
      container.listen<VendorViewState>(vendorProvider, (_, _) {});
    });

    tearDown(() => container.dispose());

    VendorNotifier vendor() => container.read(vendorProvider.notifier);

    test('fetchVendor: success / "No Data Found" / error', () async {
      var v = await vendor().fetchVendor(userId: '3');
      expect(v?.user_id, '3');
      expect(container.read(vendorProvider).event, VendorEvent.loaded);

      repo.ok = false;
      v = await vendor().fetchVendor(userId: '3');
      expect(v, isNull);
      expect(container.read(vendorProvider).event, VendorEvent.loadFailure);
      expect(container.read(vendorProvider).message, 'No Data Found');

      repo.fail = true;
      v = await vendor().fetchVendor(userId: '3');
      expect(v, isNull);
      expect(container.read(vendorProvider).event, VendorEvent.loadFailure);
    });

    test('add and delete vendor: success and rejection', () async {
      Future<VendorViewState> add() => vendor().addVendor(
        userId: '3',
        vendorName: 'V',
        vendorEmail: '',
        vendorMobile: '1',
        vendorAddress: '',
        createdAt: '',
      );

      var s = await add();
      expect(s.event, VendorEvent.addSuccess);
      expect(s.message, 'added');

      s = await vendor().deleteVendor(mobile: '1');
      expect(s.event, VendorEvent.deleteSuccess);
      expect(s.message, 'gone');

      repo.ok = false;
      s = await add();
      expect(s.event, VendorEvent.addFailure);
      expect(s.message, 'dup');

      s = await vendor().deleteVendor(mobile: '1');
      expect(s.event, VendorEvent.deleteFailure);
      expect(s.message, 'missing');
    });

    test('updateVendor: success, rejection and network error', () async {
      var s = await vendor().updateVendor(
        userId: '3',
        vendorName: 'New V',
        vendorEmail: 'new@v.in',
        vendorMobile: '9888888888',
        vendorAddress: 'Mumbai',
      );
      expect(s.event, VendorEvent.updateSuccess);
      expect(s.message, 'updated');
      expect(s.vendor?.vendor_name, 'New V');
      expect(s.vendor?.vendor_mobile, '9888888888');

      repo.ok = false;
      s = await vendor().updateVendor(
        userId: '3',
        vendorName: 'Bad V',
        vendorEmail: 'bad@v.in',
        vendorMobile: '9777777777',
        vendorAddress: 'Pune',
      );
      expect(s.event, VendorEvent.updateFailure);
      expect(s.message, 'bad vendor');
      expect(s.vendor?.vendor_name, 'New V');

      repo.fail = true;
      s = await vendor().updateVendor(
        userId: '3',
        vendorName: 'Err V',
        vendorEmail: 'err@v.in',
        vendorMobile: '9666666666',
        vendorAddress: 'Noida',
      );
      expect(s.event, VendorEvent.updateFailure);
    });
  });

  test('SiteFilterNotifier / PanelSimMapNotifier hold what they are given', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(siteFilterProvider.notifier).setFilter('A');
    expect(container.read(siteFilterProvider), 'A');
    container.read(siteFilterProvider.notifier).setFilter('All');
    expect(container.read(siteFilterProvider), isNull);

    container.read(panelSimMapProvider.notifier).setMapping('10', '9999999999');
    expect(container.read(panelSimMapProvider), {'10': '9999999999'});
  });
}
