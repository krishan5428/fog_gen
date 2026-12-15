import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/field_validators.dart';
import 'package:fog_gen_new/presentation/screens/settings/account_actions.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../utils/responsive.dart';
import '../dialog/confirmation_dialog.dart';
import '../dialog/progress.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class ChangeUserMobileBottomSheet extends ConsumerStatefulWidget {
  final String userId;
  final String formKey;

  const ChangeUserMobileBottomSheet({
    super.key,
    required this.userId,
    required this.formKey,
  });

  @override
  ConsumerState<ChangeUserMobileBottomSheet> createState() =>
      _ChangeUserMobileBottomSheetState();
}

class _ChangeUserMobileBottomSheetState
    extends ConsumerState<ChangeUserMobileBottomSheet> {
  final newController = TextEditingController();
  final reenterController = TextEditingController();

  String? currentError;
  String? newError;

  @override
  void dispose() {
    newController.dispose();
    reenterController.dispose();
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
            message: 'User Mobile number Updated!\nYou need to login again!',
            confirmText: 'OK',
          );

          AppLogger.d('Dialog result: $confirmed');

          if (!context.mounted) return;
          if (confirmed == true) {
            ToastHelper.show(context, 'Updated Successfully');
            closeSheetAndLogInAgain(context);
          }
        } else if (next.event == AuthEvent.updateFailure) {
          final msg = next.message.replaceFirst('Exception: ', '').trim();
          ToastHelper.show(
            context,
            msg.isNotEmpty ? msg : 'Error while updating mobile number',
          );
        }
      }
    });

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 24,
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
            'Update User Mobile Number',
            style: AppText.title.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: fontSize * 1.1,
            ),
          ),
          SizedBox(height: spacingBwtView * 2),
          AppTextField(
            label: 'New Number',
            controller: newController,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 10,
            errorText: newError,
          ),
          const VerticalSpace(),
          AppTextField(
            label: 'Re-enter Number',
            controller: reenterController,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 10,
            errorText: newError,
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
      currentError = null;
      newError = null;
    });

    final newNumber = newController.text.trim();
    final reentered = reenterController.text.trim();

    final mobileErr = mobileError(newNumber);
    if (mobileErr != null) {
      setState(() => newError = mobileErr);
      return;
    }

    if (newNumber != reentered) {
      setState(() => newError = 'Numbers do not match');
      return;
    }

    unawaited(
      ref
          .read(authProvider.notifier)
          .updateUser(
            userId: widget.userId,
            value: newNumber,
            key: widget.formKey,
          ),
    );
  }
}
