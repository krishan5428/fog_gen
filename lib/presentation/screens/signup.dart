import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/field_validators.dart';
import 'package:fog_gen_new/core/utils/password_rules.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/dialog/otp_code.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/utils/get_device_type.dart';
import 'package:go_router/go_router.dart';

import '../../constants/urls.dart';
import '../dialog/progress.dart';
import '../dialog/url_dialog.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _rePasswordController = TextEditingController();

  bool _otpDialogOpen = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;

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
    FocusManager.instance.primaryFocus?.unfocus();
    if (_formKey.currentState?.validate() != true) return;

    final mobile = _mobileController.text.trim();
    final email = _emailController.text.trim();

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
      ToastHelper.show(context, state.message);
      context.go(state.vendorAdded ? AppRoutes.home : AppRoutes.addVendor);
      return;
    }

    if (!mounted) return;
    ToastHelper.show(context, state.message);
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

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
        ToastHelper.show(context, next.message);
        _showOtpDialog();
      } else if (next.event == AuthEvent.signupOtpFailure) {
        ToastHelper.show(context, next.message);
      } else if (next.event == AuthEvent.signupSuccess) {
        await _handleSignupSuccess(next);
      } else if (next.event == AuthEvent.signupFailure) {
        ToastHelper.show(context, next.message);
      }
    });

    final canPop = Navigator.of(context).canPop();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: t.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: t.isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: t.page,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final minHeight = (constraints.maxHeight - AppSpacing.xl * 2)
                  .clamp(0.0, double.infinity);
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xl,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (canPop) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).pop(),
                            style: IconButton.styleFrom(
                              backgroundColor: t.surface,
                              foregroundColor: t.ink,
                              fixedSize: const Size(38, 38),
                              padding: EdgeInsets.zero,
                              side: BorderSide(color: t.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                            ),
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 17,
                              color: t.ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      Center(
                        child: Container(
                          width: 52,
                          height: 52,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: t.border),
                          ),
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Create FogShield account',
                        textAlign: TextAlign.center,
                        style: AppText.display.copyWith(color: t.ink),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Set up your monitoring profile in a minute.',
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(
                          color: t.muted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppTextField(
                                label: 'Full Name',
                                controller: _nameController,
                                keyboardType: TextInputType.name,
                                maxLength: kNameMaxLength,
                                prefixIcon: Icons.person_outline_rounded,
                                textInputAction: TextInputAction.next,
                                validator: nameError,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                label: 'Mobile Number',
                                controller: _mobileController,
                                prefixIcon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                maxLength: 10,
                                textInputAction: TextInputAction.next,
                                validator: mobileError,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                label: 'Email',
                                controller: _emailController,
                                prefixIcon: Icons.email_outlined,
                                keyboardType: TextInputType.emailAddress,
                                maxLength: kEmailMaxLength,
                                textInputAction: TextInputAction.next,
                                validator: emailError,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                label: 'Password ($kPasswordHint)',
                                controller: _passwordController,
                                prefixIcon: Icons.lock_outline_rounded,
                                maxLength: kPasswordMaxLength,
                                obscureText: _obscurePass,
                                textInputAction: TextInputAction.next,
                                validator: newPasswordError,
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePass
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: t.muted,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePass = !_obscurePass,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                label: 'Confirm Password',
                                controller: _rePasswordController,
                                prefixIcon: Icons.lock_outline_rounded,
                                maxLength: kPasswordMaxLength,
                                obscureText: _obscureConfirm,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _handleSignUp(),
                                validator: (value) {
                                  final v = (value ?? '').trim();
                                  if (v.isEmpty) {
                                    return 'Confirm password is required';
                                  }
                                  if (v != _passwordController.text.trim()) {
                                    return 'Passwords do not match';
                                  }
                                  return null;
                                },
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: t.muted,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              AppButton.primary(
                                label: 'Sign up',
                                onPressed: _handleSignUp,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Already have an account?',
                            style: AppText.small.copyWith(color: t.muted),
                          ),
                          TextButton(
                            onPressed: () {
                              final nav = Navigator.of(context);
                              if (nav.canPop()) {
                                nav.pop();
                              } else {
                                context.go(AppRoutes.login);
                              }
                            },
                            child: Text(
                              'Login',
                              style: AppText.small.copyWith(
                                fontWeight: FontWeight.w700,
                                color: t.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'By continuing, you accept our ',
                            style: AppText.caption.copyWith(color: t.muted),
                          ),
                          RichText(
                            text: TextSpan(
                              text: 'Terms & Privacy Policy',
                              style: AppText.caption.copyWith(
                                color: t.ink,
                                fontWeight: FontWeight.w600,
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
                    ],
                  ),
                ),
              );
            },
          ),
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
    final t = context.tokens;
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
      backgroundColor: t.surface,
      title: Text('Verify Email', style: AppText.title.copyWith(color: t.ink)),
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
                  style: AppText.small.copyWith(color: t.inkSoft),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  key: const ValueKey('signup-otp'),
                  label: '6-digit Code',
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
                    child: Text(
                      'Resend code',
                      style: AppText.body.copyWith(color: t.ink),
                    ),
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
                      child: Text(
                        'Cancel',
                        style: AppText.body.copyWith(color: t.muted),
                      ),
                    ),
                    ElevatedButton(
                      key: const ValueKey('signup-verify-otp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.ink,
                        foregroundColor: t.onInk,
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
