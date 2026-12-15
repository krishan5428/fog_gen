import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/dialog/url_dialog.dart';
import 'package:fog_gen_new/presentation/screens/signup.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:go_router/go_router.dart';

import '../../constants/urls.dart';
import '../../utils/get_device_type.dart';
import '../dialog/forgot_password_dialog.dart';
import '../dialog/progress.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscureText = true;

  @override
  void dispose() {
    _mobileController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin(BuildContext context) async {
    final mobile = _mobileController.text.trim();
    final pass = _passwordController.text.trim();

    if (mobile.isNotEmpty && pass.isNotEmpty) {
      String? fcmToken;
      try {
        final messaging = FirebaseMessaging.instance;
        final settings = await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );

        if (settings.authorizationStatus == AuthorizationStatus.authorized) {
          fcmToken = await messaging.getToken();
          AppLogger.d("FCM token received (${fcmToken?.length ?? 0} chars)");
        } else {
          AppLogger.d("User declined or has not accepted permission");
        }
      } catch (e) {
        AppLogger.w("Failed to get FCM token: $e");
      }
      if (context.mounted) {
        ref
            .read(authProvider.notifier)
            .login(
              mobile: mobile,
              password: pass,
              deviceToken: fcmToken ?? '',
              deviceType: getDeviceType(),
            );
      }
    } else {
      ToastHelper.show(context, 'Please enter credentials');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final authState = ref.watch(authProvider);
    final isLoggingIn = authState.isLoading && authState.flow == AuthFlow.login;

    ref.listen<AuthState>(authProvider, (prev, next) async {
      if (next.flow != AuthFlow.login) return;

      if (prev?.eventSeq == next.eventSeq) return;
      if (!context.mounted) return;

      if (next.event == AuthEvent.loginSuccess && next.user != null) {
        ProgressDialog.show(context, message: 'Getting vendor data');
        final user = next.user!;
        AppLogger.d('loginUserId: ${user.usrId}');

        if (!next.vendorAdded) {
          await ProgressDialog.dismiss(context);
          if (!context.mounted) return;
          context.go(AppRoutes.addVendor);
          return;
        }
        await ref
            .read(vendorProvider.notifier)
            .fetchVendor(userId: user.usrId.toString());
        if (!context.mounted) return;
        await ProgressDialog.dismiss(context);
        if (!context.mounted) return;
        context.go(AppRoutes.home);
      } else if (next.event == AuthEvent.loginFailure) {
        final reason = next.message.trim();
        ToastHelper.show(
          context,
          reason.isNotEmpty ? reason : 'Something went wrong!',
        );
      }
    });

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: t.page,
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Flagship Hero Header ──
              Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  MediaQuery.paddingOf(context).top + 32,
                  AppSpacing.xl,
                  48,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [t.heroStart, t.heroEnd],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Image.asset(
                            'assets/images/logo.png',
                            height: 28,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const Spacer(),
                        StatusPill(
                          label: 'FogShield',
                          icon: Icons.shield_outlined,
                          foreground: Colors.white,
                          background: Colors.white.withValues(alpha: 0.12),
                          uppercase: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Welcome back',
                      style: AppText.display.copyWith(
                        fontSize: 26,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sign in to monitor and control your security panels.',
                      style: AppText.body.copyWith(
                        color: AppPalette.onInkMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Form Card ──
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Login',
                            style: AppText.heading.copyWith(color: t.ink),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          AppTextField(
                            label: 'Mobile Number',
                            controller: _mobileController,
                            keyboardType: TextInputType.phone,
                            maxLength: 10,
                            prefixIcon: Icons.phone_outlined,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            label: 'Password',
                            controller: _passwordController,
                            obscureText: _obscureText,
                            prefixIcon: Icons.lock_outline_rounded,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _handleLogin(context),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureText
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: t.muted,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscureText = !_obscureText;
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => forgotPasswordDialog(context),
                              child: Text(
                                'Forgot Password?',
                                style: AppText.small.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: t.ink,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppButton.primary(
                            label: 'Login',
                            loading: isLoggingIn,
                            onPressed: () => _handleLogin(context),
                          ),
                          const SizedBox(height: AppSpacing.md),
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
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'New User?',
                          style: AppText.small.copyWith(color: t.muted),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SignUpScreen(),
                              ),
                            );
                          },
                          child: Text(
                            'Sign up here!',
                            style: AppText.small.copyWith(
                              fontWeight: FontWeight.w700,
                              color: t.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
