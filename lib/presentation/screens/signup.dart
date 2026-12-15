import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/utils/get_device_type.dart';
import 'package:fog_gen_new/utils/snackbar_helper.dart';
import 'package:go_router/go_router.dart';

import '../../constants/urls.dart';
import '../dialog/progress.dart';
import '../dialog/url_dialog.dart';
import 'login.dart';
import 'package:fog_gen_new/presentation/dialog/otp_code.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _rePasswordController = TextEditingController();

  bool _otpDialogOpen = false;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _rePasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignUp() async {
    final name = _nameController.text.trim();
    final mobile = _mobileController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _rePasswordController.text.trim();

    if (name.isEmpty || mobile.isEmpty || email.isEmpty || password.isEmpty) {
      SnackBarHelper.showSnackBar(context, 'Please fill in all fields.');
      return;
    }

    final digits = mobile.replaceAll(RegExp(r'\D+'), '');
    if (digits.length < 10 || digits.length > 15) {
      SnackBarHelper.showSnackBar(context, 'Enter a valid mobile number.');
      return;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      SnackBarHelper.showSnackBar(context, 'Enter a valid email address.');
      return;
    }

    if (password.length < 6) {
      SnackBarHelper.showSnackBar(
        context,
        'Password must be at least 6 characters.',
      );
      return;
    }

    if (password != confirmPassword) {
      SnackBarHelper.showSnackBar(context, 'Passwords do not match.');
      return;
    }

    await ref
        .read(authProvider.notifier)
        .sendSignupEmailCode(email: email, mobile: mobile);
  }

  Future<String> _getFcmTokenSafe() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        return (await messaging.getToken()) ?? '';
      }
    } catch (e) {
      AppLogger.w('Failed to get FCM token during signup: $e');
    }
    return '';
  }

  Future<void> _submitSignupWithOtp(String otp) async {
    final fcmToken = await _getFcmTokenSafe();
    if (!mounted) return;
    await ref
        .read(authProvider.notifier)
        .signUp(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          mobile: _mobileController.text.trim(),
          password: _passwordController.text.trim(),
          devInfo: getDeviceType(),
          deviceId: fcmToken,
          otp: otp,
        );
  }

  Future<void> _showOtpDialog() async {
    if (_otpDialogOpen) return;
    _otpDialogOpen = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _SignupOtpDialog(
        email: _emailController.text.trim(),
        onResend: () {
          ref
              .read(authProvider.notifier)
              .sendSignupEmailCode(
                email: _emailController.text.trim(),
                mobile: _mobileController.text.trim(),
              );
        },
        onVerify: _submitSignupWithOtp,
      ),
    );
    _otpDialogOpen = false;
  }

  Future<void> _handleSignupSuccess(AuthState state) async {
    if (_otpDialogOpen && mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      _otpDialogOpen = false;
    }

    if (state.user != null && state.token.isNotEmpty) {
      if (!mounted) return;
      SnackBarHelper.showSnackBar(context, state.message);
      context.go(state.vendorAdded ? AppRoutes.home : AppRoutes.addVendor);
      return;
    }

    if (!mounted) return;
    SnackBarHelper.showSnackBar(context, state.message);
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );

    ref.listen<AuthState>(authProvider, (prev, next) async {
      if (next.flow != AuthFlow.signup) return;

      final wasLoading =
          prev?.isLoading == true && prev?.flow == AuthFlow.signup;
      if (!wasLoading && next.isLoading) {
        ProgressDialog.show(context);
        return;
      }
      if (wasLoading && !next.isLoading) {
        await ProgressDialog.dismiss(context);
      }

      if (prev?.eventSeq == next.eventSeq) return;
      if (!context.mounted) return;

      if (next.event == AuthEvent.signupOtpSent) {
        SnackBarHelper.showSnackBar(context, next.message);
        _showOtpDialog();
      } else if (next.event == AuthEvent.signupOtpFailure) {
        SnackBarHelper.showSnackBar(context, next.message);
      } else if (next.event == AuthEvent.signupSuccess) {
        await _handleSignupSuccess(next);
      } else if (next.event == AuthEvent.signupFailure) {
        SnackBarHelper.showSnackBar(context, next.message);
      }
    });

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 50),
              Image.asset('assets/images/logo.png', width: 120),
              const SizedBox(height: 30),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "SignUp ",
                    style: AppText.title.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              buildTextField("Enter Name", Icons.person, _nameController),
              const SizedBox(height: 20),
              buildTextField(
                "Enter Mobile Number",
                Icons.phone,
                isNumber: true,
                _mobileController,
                maxLength: 10,
              ),
              const SizedBox(height: 20),
              buildTextField(
                "Enter Email",
                Icons.email,
                isEmail: true,
                _emailController,
              ),
              const SizedBox(height: 20),
              buildTextField(
                "Enter Password",
                Icons.password,
                isPassword: true,
                _passwordController,
              ),
              const SizedBox(height: 20),
              buildTextField(
                "Re-enter Password",
                Icons.password,
                isPassword: true,
                _rePasswordController,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Text(
                    "By continuing, you accept our ",
                    style: AppText.caption.copyWith(fontSize: 10),
                  ),
                  RichText(
                    text: TextSpan(
                      text: ' Terms & Privacy Policy',
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        color: AppPalette.ink,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () {
                          showUrlDialog(
                            context,
                            policyUrl,
                            'Terms & Privacy Policy',
                          );
                        },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              AppButton.primary(label: 'Sign up', onPressed: _handleSignUp),
              const SizedBox(height: 15),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "Existing User?",
                    style: AppText.caption.copyWith(color: AppPalette.ink),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                    },
                    child: Text(
                      "Login here!",
                      style: AppText.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildTextField(
    String hintText,
    IconData icon,
    TextEditingController controller, {
    bool isPassword = false,
    bool isNumber = false,
    bool isEmail = false,
    int? maxLength,
  }) {
    return TextField(
      obscureText: isPassword,
      controller: controller,
      keyboardType: isNumber
          ? TextInputType.phone
          : isEmail
          ? TextInputType.emailAddress
          : TextInputType.text,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: hintText,
        prefixIcon: Icon(icon, color: AppPalette.ink),
        labelStyle: AppText.body,
        border: const OutlineInputBorder(
          borderSide: BorderSide(color: AppPalette.ink),
        ),
        filled: true,
        fillColor: Colors.white,
        focusedBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: AppPalette.ink, width: 1.5),
        ),
      ),
    );
  }
}

class _SignupOtpDialog extends ConsumerStatefulWidget {
  const _SignupOtpDialog({
    required this.email,
    required this.onResend,
    required this.onVerify,
  });

  final String email;
  final VoidCallback onResend;
  final Future<void> Function(String otp) onVerify;

  @override
  ConsumerState<_SignupOtpDialog> createState() => _SignupOtpDialogState();
}

class _SignupOtpDialogState extends ConsumerState<_SignupOtpDialog> {
  final _otpController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _verifying = false;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Empty the code field when it can no longer work: a new code was sent
    // (the dialog is only open after the first one), or the server says the
    // code expired / had too many wrong tries.
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.flow != AuthFlow.signup || prev?.eventSeq == next.eventSeq) {
        return;
      }
      if (next.event == AuthEvent.signupOtpSent ||
          (next.event == AuthEvent.signupFailure &&
              otpNeedsNewCode(next.message))) {
        _otpController.clear();
      }
    });

    return AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('Verify Email'),
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.85,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Enter the 6-digit verification code sent to ${widget.email}.',
                  style: AppText.small,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const ValueKey('signup-otp'),
                  label: '6-digit Code',
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  showCounter: true,
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (!RegExp(r'^\d{6}$').hasMatch(v)) {
                      return 'Enter the 6-digit code';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _verifying ? null : widget.onResend,
                    child: const Text('Resend code', style: AppText.body),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.xs,
                  children: [
                    TextButton(
                      onPressed: _verifying
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancel', style: AppText.body),
                    ),
                    ElevatedButton(
                      key: const ValueKey('signup-verify-otp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppPalette.ink,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _verifying
                          ? null
                          : () async {
                              if (_formKey.currentState?.validate() != true) {
                                return;
                              }
                              setState(() => _verifying = true);
                              try {
                                await widget.onVerify(
                                  _otpController.text.trim(),
                                );
                              } finally {
                                if (mounted) {
                                  setState(() => _verifying = false);
                                }
                              }
                            },
                      child: const Text('Verify'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
