import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/field_validators.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/data/pojo/panel_data.dart';
import '../../utils/auth_helper.dart';
import '../dialog/confirmation_dialog.dart';
import '../dialog/progress.dart';
import '../dialog/progress_with_message.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

Future<PanelData?> showAdminMobileNumberChangeBottomSheet(
  BuildContext context,
  PanelData panel,
) {
  return showModalBottomSheet<PanelData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.tokens.surfaceMuted,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ChangeAdminMobileSheet(panel: panel),
  );
}

class _ChangeAdminMobileSheet extends ConsumerStatefulWidget {
  const _ChangeAdminMobileSheet({required this.panel});

  final PanelData panel;

  @override
  ConsumerState<_ChangeAdminMobileSheet> createState() =>
      _ChangeAdminMobileSheetState();
}

class _ChangeAdminMobileSheetState
    extends ConsumerState<_ChangeAdminMobileSheet> {
  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _reenterController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _reenterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;
      if (next.actionFlow != PanelActionFlow.changeAdminNumber) return;

      if (prev?.isMutating != true && next.isMutating) {
        ProgressDialog.show(context);
      } else if (prev?.isMutating == true && !next.isMutating) {
        ProgressDialog.dismiss(context);
      }

      if (next.eventSeq != prev?.eventSeq) {
        if (next.event == PanelEvent.updateSuccess &&
            next.updatedPanel != null) {
          Navigator.pop(context, next.updatedPanel);
        } else if (next.event == PanelEvent.updateFailure) {
          ToastHelper.show(context, next.eventMessage);
        }
      }
    });

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 0,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                height: 4,
                width: 40,
                decoration: BoxDecoration(
                  color: context.tokens.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Change Admin Mobile Number',
              style: AppText.title.copyWith(fontWeight: FontWeight.bold),
            ),
            const VerticalSpace(height: 20),
            AppTextField(
              label: 'Current Admin Mobile Number',
              controller: _currentController,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              validator: (value) => loginMobileError(
                value,
                label: 'Current admin mobile number',
              ),
              showCounter: true,
            ),
            const VerticalSpace(),
            AppTextField(
              label: 'New Admin Mobile Number',
              controller: _newController,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              validator: (value) =>
                  mobileError(value, label: 'New admin mobile number'),
              showCounter: true,
            ),
            const VerticalSpace(),
            AppTextField(
              label: 'Re-enter Admin Mobile Number',
              controller: _reenterController,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              validator: (value) =>
                  mobileError(value, label: 'Re-entered admin mobile number'),
              showCounter: true,
            ),
            if (_errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  _errorText!,
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(
                    color: context.tokens.danger,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            const SizedBox(height: 20),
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
                  onPressed: _submit,
                  child: const Text('Submit'),
                ),
              ],
            ),
            const VerticalSpace(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final panel = widget.panel;
    final currentAdminMobileNumber = _currentController.text.trim();
    final newAdminMobileNumber = _newController.text.trim();
    final reenteredAdminMobileNumber = _reenterController.text.trim();

    if (currentAdminMobileNumber.isEmpty ||
        newAdminMobileNumber.isEmpty ||
        reenteredAdminMobileNumber.isEmpty) {
      setState(() {
        _errorText = 'All fields must be filled!';
      });
      return;
    }

    final currentErr = loginMobileError(
      currentAdminMobileNumber,
      label: 'Current admin mobile number',
    );
    if (currentErr != null) {
      setState(() {
        _errorText = currentErr;
      });
      return;
    }

    if (panel.adminMobileNumber != currentAdminMobileNumber) {
      setState(() {
        _errorText = 'Current admin number is incorrect';
      });
      return;
    }

    final newErr = mobileError(
      newAdminMobileNumber,
      label: 'New admin mobile number',
    );
    if (newErr != null) {
      setState(() {
        _errorText = newErr;
      });
      return;
    }

    if (newAdminMobileNumber != reenteredAdminMobileNumber) {
      setState(() {
        _errorText = 'New numbers do not match';
      });
      return;
    }
    setState(() {
      _errorText = null;
    });

    final result = await showConfirmationDialog(
      context: context,
      message: 'Do you want to update Admin mobile number?',
      cancelText: 'No',
      confirmText: 'Yes',
    );
    if (!mounted) return;

    if (result == true) {
      final device = await SharedPreferenceHelper.getDeviceType();
      final smsPermission = await Permission.sms.status;
      if (!mounted) return;

      final messages = getAdminMobileNumberMessages(
        newAdminMobileNumber: newAdminMobileNumber,
        panel: panel,
      );

      var isSend = false;

      if (messages.isNotEmpty &&
          panel.panelSimNumber.trim().isNotEmpty &&
          device.isNotEmpty) {
        AppLogger.d('sms executed');
        isSend =
            (await _trySendSms(
              context,
              device,
              smsPermission,
              panel.panelSimNumber,
              [messages],
            )) ??
            false;
      }

      if (!mounted) return;
      if (isSend) {
        unawaited(
          ref
              .read(panelsProvider.notifier)
              .updatePanelData(
                userId: panel.usrId,
                panelId: panel.pnlId,
                key: 'admin_mobile_number',
                value: newAdminMobileNumber,
                flow: PanelActionFlow.changeAdminNumber,
              ),
        );
      } else {
        ToastHelper.show(context, 'Cancelled');
      }
    }
  }
}

Future<bool?> _trySendSms(
  BuildContext context,
  String device,
  PermissionStatus smsPermission,
  String simNumber,
  List<String> messages,
) async {
  return ProgressDialogWithMessage.show(
    context,
    messages: messages,
    panelSimNumber: simNumber,
  );
}

String getAdminMobileNumberMessages({
  required PanelData panel,
  required String newAdminMobileNumber,
}) {
  return '''
< 1234 TEL NO
#01-+91$newAdminMobileNumber*
#02-+91${panel.adminMobileNumber}*
#03-+91${panel.mobileNumber2}*
#04-+91${panel.mobileNumber3}*
#05-+91${panel.mobileNumber4}*
>
''';
}
