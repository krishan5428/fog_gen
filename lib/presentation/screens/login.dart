import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/presentation/dialog/url_dialog.dart';
import 'package:fog_gen_new/presentation/screens/signup.dart';
import 'package:fog_gen_new/utils/snackbar_helper.dart';

import '../../constants/urls.dart';
import '../../utils/get_device_type.dart';
import '../dialog/forgot_password_dialog.dart';
import '../dialog/progress.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscureText = true;

  void _handleLogin(BuildContext context) async {
    final mobile = _mobileController.text.trim();
    final pass = _passwordController.text.trim();

    if (mobile.isNotEmpty && pass.isNotEmpty) {
      // can show temp loading indicator
      String? fcmToken;
      try {
        // get the token
        FirebaseMessaging messaging = FirebaseMessaging.instance;

        // request permission (Required for iOS)
        NotificationSettings settings = await messaging.requestPermission(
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
        ref.read(authProvider.notifier).login(
              mobile: mobile,
              password: pass,
              deviceToken: fcmToken ?? '',
              deviceType: getDeviceType(),
            );
      }
    } else {
      SnackBarHelper.showSnackBar(context, 'Please enter credentials');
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
      if (next.flow != AuthFlow.login) return;

      final wasLoading = prev?.isLoading == true && prev?.flow == AuthFlow.login;
      if (!wasLoading && next.isLoading) {
        ProgressDialog.show(context);
        return;
      }
      if (wasLoading && !next.isLoading) {
        await ProgressDialog.dismiss(context);
      }

      if (prev?.eventSeq == next.eventSeq) return;
      if (!context.mounted) return;

      if (next.event == AuthEvent.loginSuccess && next.user != null) {
        ProgressDialog.show(context, message: 'Getting vendor data');
        final user = next.user!;
        AppLogger.d('loginUserId: ${user.usrId}');

        // As FireNex: no vendor yet → vendor setup first. With a vendor,
        // cache it for the vendor profile screen, then the panel list.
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
        // Show the server's reason ("User not registered", "Invalid
        // mobile or password", …) instead of a generic error.
        final reason = next.message.trim();
        SnackBarHelper.showSnackBar(
          context,
          reason.isNotEmpty ? reason : 'Something went wrong!',
        );
      }
    });

    return Scaffold(
        backgroundColor: Colors.white,
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20.0,
              vertical: 50.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 100),
                Image.asset('assets/images/logo.png', width: 120),
                const SizedBox(height: 30),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Login ",
                      style: AppText.title.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),

                const SizedBox(height: 30),

                TextField(
                  keyboardType: TextInputType.phone,
                  controller: _mobileController,
                  maxLength: 10,
                  decoration: InputDecoration(
                    labelText: "Mobile Number",
                    prefixIcon: Icon(Icons.phone, color: AppPalette.ink),
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: AppPalette.ink),
                    ),
                    labelStyle: AppText.body,
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppPalette.ink, width: 1.5),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                TextField(
                  obscureText: _obscureText,
                  controller: _passwordController,
                  decoration: InputDecoration(
                    labelText: "Password",
                    prefixIcon: Icon(Icons.lock, color: AppPalette.ink),
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: AppPalette.ink),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureText ? Icons.visibility_off : Icons.visibility,
                        color: AppPalette.ink,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscureText = !_obscureText;
                        });
                      },
                    ),
                    labelStyle: AppText.body,
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppPalette.ink, width: 1.5),
                    ),
                  ),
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

                const SizedBox(height: 10),

                AppButton.primary(
                  label: 'Login',
                  onPressed: () {
                    _handleLogin(context);
                  },
                ),

                const SizedBox(height: 12),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      forgotPasswordDialog(context);
                    },
                    child: Text(
                      "Forgot Password?",
                      style: AppText.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 15),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "New User?",
                      style: AppText.caption.copyWith(color: AppPalette.ink),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => SignUpScreen()),
                        );
                      },
                      child: Text(
                        "Sign up here!",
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
}
