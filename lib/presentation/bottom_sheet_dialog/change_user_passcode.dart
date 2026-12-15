import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/presentation/screens/settings/account_actions.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../utils/responsive.dart';
import '../dialog/confirmation_dialog.dart';
import '../dialog/progress.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/core/utils/password_rules.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class ChangeUserPasswordBottomSheet extends ConsumerStatefulWidget {
  final String userId;
  final String formKey;

  const ChangeUserPasswordBottomSheet({
    super.key,
    required this.userId,
    required this.formKey,
  });

  @override
  ConsumerState<ChangeUserPasswordBottomSheet> createState() =>
      _ChangeUserPasswordBottomSheetState();
}

class _ChangeUserPasswordBottomSheetState
    extends ConsumerState<ChangeUserPasswordBottomSheet> {
  final currentCodeController = TextEditingController();
  final newCodeController = TextEditingController();
  final reenterCodeController = TextEditingController();

  String? currentCodeError;
  String? newCodeError;

  @override
  void dispose() {
    currentCodeController.dispose();
    newCodeController.dispose();
    reenterCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = Responsive.fontSize(context);
    final spacingBwtView = Responsive.spacingBwtView(context);

    ref.listen<AuthState>(authProvider, (prev, next) async {
      if (!mounted) return;
      if (next.flow != AuthFlow.profile) return;

      if (prev?.isLoading != true && next.isLoading) {
        ProgressDialog.show(context, message: 'Updating, please wait!');
      } else if (prev?.isLoading == true && !next.isLoading) {
        ProgressDialog.dismiss(context);
      }

      if (next.eventSeq != prev?.eventSeq) {
        if (next.event == AuthEvent.updateSuccess) {
          final confirmed = await showConfirmationDialog(
            context: context,
            message: 'Password Updated!\nYou need to login again!',
            confirmText: 'OK',
          );

          if (!context.mounted) return;
          if (confirmed == true) {
            ToastHelper.show(context, 'Updated Successfully');
            closeSheetAndLogInAgain(context);
          }
        } else if (next.event == AuthEvent.updateFailure) {
          final msg = next.message.replaceFirst('Exception: ', '').trim();
          ToastHelper.show(
            context,
            msg.isNotEmpty ? msg : 'Error while updating password',
          );
        }
      }
    });

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: spacingBwtView * 4,
            height: spacingBwtView / 2.5,
            margin: EdgeInsets.only(bottom: spacingBwtView * 2),
            decoration: BoxDecoration(
              color: context.tokens.borderStrong,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Text(
            'Update Password',
            style: AppText.title.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: fontSize * 1.1,
            ),
          ),
          SizedBox(height: spacingBwtView * 2),
          AppTextField(
            label: 'Current Password',
            controller: currentCodeController,
            obscureText: true,
            errorText: currentCodeError,
          ),
          const VerticalSpace(),
          AppTextField(
            label: 'New Password ($kPasswordHint)',
            controller: newCodeController,
            maxLength: kPasswordMaxLength,
            obscureText: true,
            errorText: newCodeError,
          ),
          const VerticalSpace(),
          AppTextField(
            label: 'Re-enter Password',
            controller: reenterCodeController,
            maxLength: kPasswordMaxLength,
            obscureText: true,
            errorText: newCodeError,
          ),
          SizedBox(height: spacingBwtView * 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel', style: AppText.body),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tokens.ink,
                  foregroundColor: context.tokens.onInk,
                ),
                onPressed: _handleSubmit,
                child: const Text('Submit'),
              ),
            ],
          ),
          SizedBox(height: spacingBwtView * 2),
        ],
      ),
    );
  }

  Future<void> _handleSubmit() async {
    setState(() {
      currentCodeError = null;
      newCodeError = null;
    });

    final current = currentCodeController.text.trim();
    final newCode = newCodeController.text.trim();
    final reentered = reenterCodeController.text.trim();

    if (current.isEmpty) {
      setState(() {
        currentCodeError = 'Current password is required';
      });
      return;
    }

    final passErr = newPasswordError(newCode, label: 'New password');
    if (passErr != null) {
      setState(() {
        newCodeError = passErr;
      });
      return;
    }

    if (current == newCode) {
      setState(() {
        newCodeError = 'New password must differ from current password';
      });
      return;
    }

    if (newCode != reentered) {
      setState(() {
        newCodeError = 'Passwords do not match';
      });
      return;
    }

    unawaited(
      ref
          .read(authProvider.notifier)
          .updateUser(
            userId: widget.userId,
            value: newCode,
            key: widget.formKey,
            currentPassword: current,
          ),
    );
  }
}
