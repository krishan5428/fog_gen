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
  String resetFailMsg = 'Invalid OTP';
  String signupFailMsg = 'Invalid code';
  int forgotCalls = 0;
  int signupCodeCalls = 0;

  String? lastForgotIdentifier;
  String? lastResetIdentifier;
  String? lastResetOtp;
  String? lastResetNewPassword;
  String? lastSignupEmail;
  String? lastSignupOtp;

  @override
  Future<ForgotPassResponse> forgotPass(String mobileOrEmail) async {
    lastForgotIdentifier = mobileOrEmail;
    forgotCalls++;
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
      msg: resetOk ? 'Password reset successfully' : resetFailMsg,
    );
  }

  @override
  Future<ForgotPassResponse> sendSignupEmailCode({
    required String email,
    String mobile = '',
  }) async {
    lastSignupEmail = email;
    signupCodeCalls++;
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
      return SignupResponse(status: false, msg: signupFailMsg);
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
      // iPhone-sized screen (393 x 852 pt), where the old layout wrapped
      // Cancel + Verify onto a second line on the LEFT.
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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

      final otpRect = tester.getRect(find.byKey(const ValueKey('signup-otp')));
      final resendRect = tester.getRect(
        find.widgetWithText(TextButton, 'Resend code'),
      );
      final cancelRect = tester.getRect(
        find.widgetWithText(TextButton, 'Cancel'),
      );
      final verifyRect = tester.getRect(
        find.byKey(const ValueKey('signup-verify-otp')),
      );
      expect(resendRect.left, closeTo(otpRect.left, 1.0));
      expect(verifyRect.right, closeTo(otpRect.right, 1.0));
      expect(cancelRect.right, lessThanOrEqualTo(verifyRect.left));
      expect(cancelRect.center.dy, closeTo(verifyRect.center.dy, 2.0));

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

  group('dead OTP code is cleared', () {
    String fieldText(WidgetTester tester, String key) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;

    Future<_OtpFakeUserRepo> openForgotStep2(WidgetTester tester) async {
      // iPhone-sized screen (393 x 852 pt), where the old layout wrapped
      // Cancel + Verify onto a second line on the LEFT.
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _OtpFakeUserRepo()..resetOk = false;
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
      await tester.enterText(
        find.byKey(const ValueKey('forgot-identifier')),
        'john@example.com',
      );
      await tester.tap(find.byKey(const ValueKey('forgot-send-otp')));
      await tester.pumpAndSettle();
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
        'NewPass123',
      );
      return repo;
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    }

    testWidgets('forgot: Resend left under the fields; Cancel + Reset on the '
        'right, in one row', (tester) async {
      await openForgotStep2(tester);
      final field = tester.getRect(find.byKey(const ValueKey('forgot-otp')));
      final resend = tester.getRect(
        find.widgetWithText(TextButton, 'Resend code'),
      );
      final cancel = tester.getRect(find.widgetWithText(TextButton, 'Cancel'));
      final reset = tester.getRect(
        find.byKey(const ValueKey('forgot-reset-submit')),
      );
      expect(resend.left, closeTo(field.left, 1.0));
      expect(reset.right, closeTo(field.right, 1.0));
      expect(cancel.right, lessThanOrEqualTo(reset.left));
      expect(cancel.center.dy, closeTo(reset.center.dy, 2.0));
      expect(resend.bottom, lessThanOrEqualTo(reset.top));
      await finish(tester);
    });

    testWidgets('forgot: wrong code keeps it (user can fix a digit)', (
      tester,
    ) async {
      final repo = await openForgotStep2(tester);
      repo.resetFailMsg = 'Invalid verification code.';
      await tester.tap(find.byKey(const ValueKey('forgot-reset-submit')));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'forgot-otp'), '123456');
      await finish(tester);
    });

    for (final msg in [
      'Verification code has expired. Request a new one.',
      'Verification code is invalid or expired.',
      'Too many wrong codes. Please request a new one.',
    ]) {
      testWidgets('forgot: "$msg" → code field emptied', (tester) async {
        final repo = await openForgotStep2(tester);
        repo.resetFailMsg = msg;
        await tester.tap(find.byKey(const ValueKey('forgot-reset-submit')));
        await tester.pumpAndSettle();
        expect(fieldText(tester, 'forgot-otp'), isEmpty);
        expect(find.text('Reset Password'), findsOneWidget);
        await finish(tester);
      });
    }

    testWidgets('forgot: Resend sends a new code and empties the field', (
      tester,
    ) async {
      final repo = await openForgotStep2(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Resend code'));
      await tester.pumpAndSettle();
      expect(repo.forgotCalls, 2);
      expect(fieldText(tester, 'forgot-otp'), isEmpty);
      await finish(tester);
    });

    testWidgets('forgot: Resend refused (e.g. wait 60 s) keeps the code', (
      tester,
    ) async {
      final repo = await openForgotStep2(tester);
      repo.otpSendOk = false;
      await tester.tap(find.widgetWithText(TextButton, 'Resend code'));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'forgot-otp'), '123456');
      await finish(tester);
    });

    Future<_OtpFakeUserRepo> openSignupOtp(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'is_logged_in': false});
      final repo = _OtpFakeUserRepo()..signupOk = false;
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
      await tester.enterText(
        find.byKey(const ValueKey('signup-otp')),
        '654321',
      );
      return repo;
    }

    testWidgets('signup: wrong code keeps it', (tester) async {
      final repo = await openSignupOtp(tester);
      repo.signupFailMsg = 'Invalid verification code.';
      await tester.tap(find.byKey(const ValueKey('signup-verify-otp')));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'signup-otp'), '654321');
      await finish(tester);
    });

    testWidgets('signup: expired code → field emptied, dialog stays', (
      tester,
    ) async {
      final repo = await openSignupOtp(tester);
      repo.signupFailMsg = 'Verification code has expired. Request a new one.';
      await tester.tap(find.byKey(const ValueKey('signup-verify-otp')));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'signup-otp'), isEmpty);
      expect(find.text('Verify Email'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('signup: Resend sends a new code and empties the field '
        '(one dialog only)', (tester) async {
      final repo = await openSignupOtp(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Resend code'));
      await tester.pumpAndSettle();
      expect(repo.signupCodeCalls, 2);
      expect(fieldText(tester, 'signup-otp'), isEmpty);
      expect(find.text('Verify Email'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('signup: Resend refused keeps the code', (tester) async {
      final repo = await openSignupOtp(tester);
      repo.otpSendOk = false;
      await tester.tap(find.widgetWithText(TextButton, 'Resend code'));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'signup-otp'), '654321');
      await finish(tester);
    });
  });
}
