import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:fog_gen_new/utils/get_device_type.dart';
import 'package:fog_gen_new/utils/snackbar_helper.dart';
import 'package:go_router/go_router.dart';

import '../../constants/urls.dart';
import '../cubit/user/user_cubit.dart';
import '../dialog/progress.dart';
import '../dialog/url_dialog.dart';
import 'login.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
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

    context.read<UserCubit>().sendSignupEmailCode(email: email, mobile: mobile);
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
    context.read<UserCubit>().signUp(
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
          context.read<UserCubit>().sendSignupEmailCode(
            email: _emailController.text.trim(),
            mobile: _mobileController.text.trim(),
          );
        },
        onVerify: _submitSignupWithOtp,
      ),
    );
    _otpDialogOpen = false;
  }

  Future<void> _handleSignupSuccess(UserSignUpSuccess state) async {
    if (_otpDialogOpen && mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      _otpDialogOpen = false;
    }

    if (state.user != null && state.token.isNotEmpty) {
      await SharedPreferenceHelper.setLoginState(
        true,
        state.user!.usrId,
        getDeviceType(),
      );
      await SharedPreferenceHelper.saveToken(state.token);
      await SharedPreferenceHelper.saveUserData(state.user!);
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

    return BlocListener<UserCubit, UserState>(
      listener: (context, state) {
        if (state is UserLoading) {
          ProgressDialog.show(context);
        } else {
          ProgressDialog.dismiss(context);
          if (state is UserSignupOtpSent) {
            SnackBarHelper.showSnackBar(context, state.message);
            _showOtpDialog();
          } else if (state is UserSignupOtpFailure) {
            SnackBarHelper.showSnackBar(context, state.message);
          } else if (state is UserSignUpSuccess) {
            _handleSignupSuccess(state);
          } else if (state is UserSignUpFailure) {
            SnackBarHelper.showSnackBar(context, state.message);
          }
        }
      },
      child: Scaffold(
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
                  children: const [
                    Text(
                      "SignUp ",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppPalette.ink,
                      ),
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
                    const Text(
                      "By continuing, you accept our ",
                      style: TextStyle(fontSize: 10, color: AppPalette.muted),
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
                    const Text(
                      "Existing User?",
                      style: TextStyle(fontSize: 11),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                      child: const Text(
                        "Login here!",
                        style: TextStyle(
                          fontSize: 11,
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
        labelStyle: const TextStyle(color: AppPalette.ink),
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

class _SignupOtpDialog extends StatefulWidget {
  const _SignupOtpDialog({
    required this.email,
    required this.onResend,
    required this.onVerify,
  });

  final String email;
  final VoidCallback onResend;
  final Future<void> Function(String otp) onVerify;

  @override
  State<_SignupOtpDialog> createState() => _SignupOtpDialogState();
}

class _SignupOtpDialogState extends State<_SignupOtpDialog> {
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
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _verifying ? null : widget.onResend,
                      child: const Text(
                        'Resend code',
                        style: TextStyle(color: AppPalette.ink),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: _verifying
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(color: AppPalette.ink),
                          ),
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
                                  if (_formKey.currentState?.validate() !=
                                      true) {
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
