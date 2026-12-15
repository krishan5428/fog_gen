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
import 'package:fog_gen_new/core/utils/field_validators.dart';
import 'package:fog_gen_new/core/utils/password_rules.dart';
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
  final _formKey = GlobalKey<FormState>();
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
    FocusManager.instance.primaryFocus?.unfocus();
    if (_formKey.currentState?.validate() != true) return;

    final mobile = _mobileController.text.trim();
    final pass = _passwordController.text.trim();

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
                        'Sign in to FogShield',
                        textAlign: TextAlign.center,
                        style: AppText.display.copyWith(color: t.ink),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Monitor and control your security panels.',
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
                                label: 'Mobile Number',
                                controller: _mobileController,
                                keyboardType: TextInputType.phone,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                maxLength: 10,
                                prefixIcon: Icons.phone_outlined,
                                textInputAction: TextInputAction.next,
                                validator: loginMobileError,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                label: 'Password',
                                controller: _passwordController,
                                obscureText: _obscureText,
                                prefixIcon: Icons.lock_outline_rounded,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _handleLogin(context),
                                validator: loginPasswordError,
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
                            'New user?',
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
                              'Sign up',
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
