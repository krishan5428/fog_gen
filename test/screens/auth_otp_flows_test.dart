import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/data/pojo/user_data.dart';
import 'package:fog_gen_new/core/responses/forgot_pass_response.dart';
import 'package:fog_gen_new/core/responses/signup_response.dart';
import 'package:fog_gen_new/presentation/dialog/forgot_password_dialog.dart';
import 'package:fog_gen_new/presentation/screens/add_vendor.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/signup.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';

class _OtpFakeUserRepo extends NoUserRepo {
  _OtpFakeUserRepo({this.vendorAdded = false});

  final bool vendorAdded;
  bool otpSendOk = true;
  bool resetOk = true;
  bool signupOk = true;

  String? lastForgotIdentifier;
  String? lastResetIdentifier;
  String? lastResetOtp;
  String? lastResetNewPassword;
  String? lastSignupEmail;
  String? lastSignupOtp;

  @override
  Future<ForgotPassResponse> forgotPass(String mobileOrEmail) async {
    lastForgotIdentifier = mobileOrEmail;
    return ForgotPassResponse(
      status: otpSendOk,
      msg: otpSendOk ? 'Verification code sent' : 'Account not found',
      maskedEmail: otpSendOk ? 'j***@example.com' : '',
    );
  }

  @override
  Future<ForgotPassResponse> resetPassword({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    lastResetIdentifier = identifier;
    lastResetOtp = otp;
    lastResetNewPassword = newPassword;
    return ForgotPassResponse(
      status: resetOk,
      msg: resetOk ? 'Password reset successfully' : 'Invalid OTP',
    );
  }

  @override
  Future<ForgotPassResponse> sendSignupEmailCode({
    required String email,
    String mobile = '',
  }) async {
    lastSignupEmail = email;
    return ForgotPassResponse(
      status: otpSendOk,
      msg: otpSendOk ? 'Verification code sent' : 'Mobile already registered',
      maskedEmail: email,
    );
  }

  @override
  Future<SignupResponse> signUp(
    String name,
    String email,
    String mobile,
    String password,
    String devInfo,
    String deviceId, {
    String otp = '',
  }) async {
    lastSignupOtp = otp;
    if (!signupOk) {
      return SignupResponse(status: false, msg: 'Invalid code');
    }
    return SignupResponse(
      status: true,
      msg: 'Account created',
      token: 'jwt-signup-token',
      vendorAdded: vendorAdded,
      data: UserData.fromJson({
        'usr_id': 42,
        'name': name,
        'email': email,
        'mobile': mobile,
      }),
    );
  }
}

void main() {
  setUp(setUpHarness);

  testWidgets(
    'UI-3.2 forgotPasswordDialog: mobile/email → OTP → new password',
    (tester) async {
      final repo = _OtpFakeUserRepo();
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => forgotPasswordDialog(context),
                  child: const Text('Open Forgot'),
                ),
              ),
            ),
          ),
          userRepo: repo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Forgot'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot Password'), findsOneWidget);

      // Invalid identifier blocked locally.
      await tester.enterText(
        find.byKey(const ValueKey('forgot-identifier')),
        '123',
      );
      await tester.tap(find.byKey(const ValueKey('forgot-send-otp')));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a valid 10-digit mobile or email'),
        findsOneWidget,
      );
      expect(repo.lastForgotIdentifier, isNull);

      // Valid email transitions to step 2.
      await tester.enterText(
        find.byKey(const ValueKey('forgot-identifier')),
        'john@example.com',
      );
      await tester.tap(find.byKey(const ValueKey('forgot-send-otp')));
      await tester.pumpAndSettle();

      expect(repo.lastForgotIdentifier, 'john@example.com');
      expect(find.text('Reset Password'), findsOneWidget);
      expect(find.textContaining('j***@example.com'), findsOneWidget);

      // Fill OTP + mismatched confirm -> validation blocks submit.
      await tester.enterText(
        find.byKey(const ValueKey('forgot-otp')),
        '123456',
      );
      await tester.enterText(
        find.byKey(const ValueKey('forgot-new-password')),
        'NewPass123',
      );
      await tester.enterText(
        find.byKey(const ValueKey('forgot-confirm-password')),
        'Mismatch',
      );
      await tester.tap(find.byKey(const ValueKey('forgot-reset-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(repo.lastResetOtp, isNull);

      // Fix confirm password and submit -> closes dialog.
      await tester.enterText(
        find.byKey(const ValueKey('forgot-confirm-password')),
        'NewPass123',
      );
      await tester.tap(find.byKey(const ValueKey('forgot-reset-submit')));
      await tester.pumpAndSettle();

      expect(repo.lastResetIdentifier, 'john@example.com');
      expect(repo.lastResetOtp, '123456');
      expect(repo.lastResetNewPassword, 'NewPass123');
      expect(find.text('Reset Password'), findsNothing);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'UI-3.3 SignUpScreen: email OTP verification auto-logs in to AddVendorPage',
    (tester) async {
      SharedPreferences.setMockInitialValues({'is_logged_in': false});
      final repo = _OtpFakeUserRepo(vendorAdded: false);

      await tester.pumpWidget(harness(const SignUpScreen(), userRepo: repo));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Alice');
      await tester.enterText(fields.at(1), '9876543210');
      await tester.enterText(fields.at(2), 'alice@example.com');
      await tester.enterText(fields.at(3), 'secret123');
      await tester.enterText(fields.at(4), 'secret123');

      await tester.ensureVisible(find.text('SIGN UP'));
      await tester.tap(find.text('SIGN UP'));
      await tester.pumpAndSettle();

      expect(repo.lastSignupEmail, 'alice@example.com');
      expect(find.text('Verify Email'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('signup-otp')),
        '654321',
      );
      await tester.tap(find.byKey(const ValueKey('signup-verify-otp')));
      await tester.pumpAndSettle();

      expect(repo.lastSignupOtp, '654321');
      expect(await SharedPreferenceHelper.getLoginState(), isTrue);
      expect(await SharedPreferenceHelper.getToken(), 'jwt-signup-token');
      expect(find.byType(AddVendorPage), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'UI-3.3 SignUpScreen: auto-login navigates to home when vendor already added',
    (tester) async {
      SharedPreferences.setMockInitialValues({'is_logged_in': false});
      final repo = _OtpFakeUserRepo(vendorAdded: true);

      await tester.pumpWidget(harness(const SignUpScreen(), userRepo: repo));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Bob');
      await tester.enterText(fields.at(1), '9876543211');
      await tester.enterText(fields.at(2), 'bob@example.com');
      await tester.enterText(fields.at(3), 'secret123');
      await tester.enterText(fields.at(4), 'secret123');

      await tester.ensureVisible(find.text('SIGN UP'));
      await tester.tap(find.text('SIGN UP'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('signup-otp')),
        '112233',
      );
      await tester.tap(find.byKey(const ValueKey('signup-verify-otp')));
      await tester.pumpAndSettle();

      expect(find.byType(PanelListPage), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );
}
