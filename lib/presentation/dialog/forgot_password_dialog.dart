import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import 'otp_code.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

void forgotPasswordDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _ForgotPasswordDialog(),
  );
}

class _ForgotPasswordDialog extends ConsumerStatefulWidget {
  const _ForgotPasswordDialog();

  @override
  ConsumerState<_ForgotPasswordDialog> createState() =>
      _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends ConsumerState<_ForgotPasswordDialog> {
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
    ref
        .read(authProvider.notifier)
        .forgotPassword(mobile: _identifierController.text.trim());
  }

  void _resetPassword() {
    if (_step2Key.currentState?.validate() != true) return;
    ref
        .read(authProvider.notifier)
        .resetPassword(
          identifier: _identifierController.text.trim(),
          otp: _otpController.text.trim(),
          newPassword: _newPassController.text.trim(),
        );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (prev, next) async {
      if (next.flow != AuthFlow.forgotPassword) return;

      final wasLoading =
          prev?.isLoading == true && prev?.flow == AuthFlow.forgotPassword;
      if (!wasLoading && next.isLoading) {
        ProgressDialog.show(context);
        return;
      }
      if (wasLoading && !next.isLoading) {
        await ProgressDialog.dismiss(context);
      }

      if (prev?.eventSeq == next.eventSeq) return;
      if (!context.mounted) return;

      if (next.event == AuthEvent.forgotOtpFailure ||
          next.event == AuthEvent.passwordResetFailure) {
        ToastHelper.show(context, next.message);
        // Expired / too many tries: the typed code is dead, clear it.
        if (next.event == AuthEvent.passwordResetFailure &&
            otpNeedsNewCode(next.message)) {
          _otpController.clear();
        }
      } else if (next.event == AuthEvent.forgotOtpSent) {
        ToastHelper.show(context, next.message);
        // A new code was sent: the old one no longer works.
        if (_otpSent) _otpController.clear();
        setState(() {
          _otpSent = true;
          _maskedEmail = next.maskedEmail;
        });
      } else if (next.event == AuthEvent.passwordResetSuccess) {
        ToastHelper.show(context, next.message);
        Navigator.of(context).pop();
      }
    });

    final loading = ref.watch(
      authProvider.select(
        (s) => s.isLoading && s.flow == AuthFlow.forgotPassword,
      ),
    );

    return AlertDialog(
      backgroundColor: context.tokens.surface,
      title: Text(_otpSent ? 'Reset Password' : 'Forgot Password'),
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.85,
        child: SingleChildScrollView(
          child: _otpSent ? _buildStep2(loading) : _buildStep1(loading),
        ),
      ),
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
                child: const Text('Cancel', style: AppText.body),
              ),
              ElevatedButton(
                key: const ValueKey('forgot-send-otp'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tokens.ink,
                  foregroundColor: context.tokens.onInk,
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
                color: context.tokens.ink,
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
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: loading
                  ? null
                  : () => ref
                        .read(authProvider.notifier)
                        .forgotPassword(
                          mobile: _identifierController.text.trim(),
                        ),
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
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel', style: AppText.body),
              ),
              ElevatedButton(
                key: const ValueKey('forgot-reset-submit'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tokens.ink,
                  foregroundColor: context.tokens.onInk,
                ),
                onPressed: loading ? null : _resetPassword,
                child: const Text('Reset'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
