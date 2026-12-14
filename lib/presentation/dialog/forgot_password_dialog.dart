import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../core/repo/user_repo.dart';
import '../../utils/snackbar_helper.dart';
import '../cubit/forgotPass/forget_pswd_cubit.dart';
import '../cubit/forgotPass/forgot_pass_state.dart';

void forgotPasswordDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => BlocProvider(
      create: (_) => ForgetPswdCubit(repository: context.read<UserRepo>()),
      child: const _ForgotPasswordDialog(),
    ),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog();

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _identifierController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPassController = TextEditingController();
  final _confirmPassController = TextEditingController();
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();

  bool _otpSent = false;
  String _maskedEmail = '';
  bool _obscureNew = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _otpController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  bool _isValidIdentifier(String raw) {
    final v = raw.trim();
    if (v.contains('@')) {
      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);
    }
    final digits = v.replaceAll(RegExp(r'\D+'), '');
    return digits.length >= 10 && digits.length <= 15;
  }

  void _sendOtp() {
    if (_step1Key.currentState?.validate() != true) return;
    context.read<ForgetPswdCubit>().forgetPassword(
      mobile: _identifierController.text.trim(),
    );
  }

  void _resetPassword() {
    if (_step2Key.currentState?.validate() != true) return;
    context.read<ForgetPswdCubit>().resetPassword(
      identifier: _identifierController.text.trim(),
      otp: _otpController.text.trim(),
      newPassword: _newPassController.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ForgetPswdCubit, ForgetPswdState>(
      listener: (context, state) {
        if (state is ForgetPswdStateLoading) {
          ProgressDialog.show(context);
        } else {
          ProgressDialog.dismiss(context);
        }
        if (state is ForgetPswdStateError) {
          SnackBarHelper.showSnackBar(context, state.error);
        } else if (state is ForgetPswdStateSuccess) {
          SnackBarHelper.showSnackBar(context, state.msg);
          setState(() {
            _otpSent = true;
            _maskedEmail = state.maskedEmail;
          });
        } else if (state is ForgetPswdStateResetSuccess) {
          SnackBarHelper.showSnackBar(context, state.msg);
          Navigator.of(context).pop();
        }
      },
      builder: (context, state) {
        final loading = state is ForgetPswdStateLoading;
        return AlertDialog(
          backgroundColor: Colors.white,
          title: Text(_otpSent ? 'Reset Password' : 'Forgot Password'),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.85,
            child: SingleChildScrollView(
              child: _otpSent ? _buildStep2(loading) : _buildStep1(loading),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStep1(bool loading) {
    return Form(
      key: _step1Key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Enter your registered mobile number or email to receive a 6-digit verification code.',
            style: AppText.small,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const ValueKey('forgot-identifier'),
            label: 'Mobile Number or Email',
            controller: _identifierController,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              if (value == null || !_isValidIdentifier(value)) {
                return 'Enter a valid 10-digit mobile or email';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppPalette.ink),
                ),
              ),
              ElevatedButton(
                key: const ValueKey('forgot-send-otp'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.ink,
                  foregroundColor: Colors.white,
                ),
                onPressed: loading ? null : _sendOtp,
                child: const Text('Send Code'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep2(bool loading) {
    final target = _maskedEmail.isNotEmpty
        ? _maskedEmail
        : 'your registered email';
    return Form(
      key: _step2Key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Enter the 6-digit code sent to $target and choose a new password.',
            style: AppText.small,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const ValueKey('forgot-otp'),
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
          AppTextField(
            key: const ValueKey('forgot-new-password'),
            label: 'New Password',
            controller: _newPassController,
            obscureText: _obscureNew,
            suffixIcon: IconButton(
              icon: Icon(
                _obscureNew ? Icons.visibility_off : Icons.visibility,
                color: AppPalette.ink,
              ),
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
            ),
            validator: (value) {
              if (value == null || value.trim().length < 6) {
                return 'Password must be at least 6 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const ValueKey('forgot-confirm-password'),
            label: 'Confirm Password',
            controller: _confirmPassController,
            obscureText: true,
            validator: (value) {
              if (value?.trim() != _newPassController.text.trim()) {
                return 'Passwords do not match';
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
                onPressed: loading
                    ? null
                    : () => context.read<ForgetPswdCubit>().forgetPassword(
                        mobile: _identifierController.text.trim(),
                      ),
                child: const Text(
                  'Resend code',
                  style: TextStyle(color: AppPalette.ink),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: AppPalette.ink),
                    ),
                  ),
                  ElevatedButton(
                    key: const ValueKey('forgot-reset-submit'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.ink,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: loading ? null : _resetPassword,
                    child: const Text('Reset'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
