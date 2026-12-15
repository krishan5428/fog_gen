import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/data/pojo/panel_data.dart';
import '../dialog/progress_with_message.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class AddNumberBottomSheet extends ConsumerStatefulWidget {
  final PanelData panel;
  final int index;
  final List<String> existingNumbers;

  const AddNumberBottomSheet({
    super.key,
    required this.panel,
    required this.index,
    required this.existingNumbers,
  });

  @override
  ConsumerState<AddNumberBottomSheet> createState() =>
      _AddNumberBottomSheetState();
}

class _AddNumberBottomSheetState extends ConsumerState<AddNumberBottomSheet> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.index;

    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;
      if (next.actionFlow != PanelActionFlow.addNumber) return;

      if (prev?.isMutating != true && next.isMutating) {
        ProgressDialog.show(context);
      } else if (prev?.isMutating == true && !next.isMutating) {
        ProgressDialog.dismiss(context);
      }

      if (next.eventSeq != prev?.eventSeq) {
        // Close on success even without an updated panel (not in the
        // phone's cache): the server saved it and Home reloads the list.
        if (next.event == PanelEvent.updateSuccess) {
          AppLogger.d('add number success');
          ToastHelper.show(context, 'Number added successfully!');
          Navigator.pop(context, next.updatedPanel);
        } else if (next.event == PanelEvent.updateFailure) {
          AppLogger.w('add number failure');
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
              'Add Number for MOBILE NUMBER ${(index + 1).toString().padLeft(2, '0')}',
              style: AppText.title.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Add new Number',
              controller: _controller,
              keyboardType: TextInputType.number,
              maxLength: 10,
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
                  onPressed: _handleSubmit,
                  child: const Text('Submit'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleSubmit() async {
    final panel = widget.panel;
    final newNumber = _controller.text.trim();
    final normalizedNewNumber = newNumber.replaceAll(RegExp(r'\D'), '');
    final normalizedExisting = widget.existingNumbers
        .map((e) => e.replaceAll(RegExp(r'\D'), '').trim())
        .toList();

    if (normalizedNewNumber.length != 10) {
      setState(() => _errorText = 'Number must be exactly 10 digits');
      return;
    }

    if (newNumber == '1234567890') {
      setState(() => _errorText = 'This number is not allowed');
      return;
    }

    if (normalizedNewNumber.isEmpty ||
        normalizedNewNumber == panel.adminMobileNumber ||
        normalizedNewNumber == panel.panelSimNumber ||
        normalizedExisting.contains(normalizedNewNumber)) {
      setState(() {
        _errorText =
            'This number is already used, please use a different number!';
      });
      return;
    }

    final device = await SharedPreferenceHelper.getDeviceType();
    final smsPermission = await Permission.sms.status;
    if (!mounted) return;

    final confirm = await showConfirmationDialog(
      context: context,
      message: 'Do you want to add/update this number?',
    );
    if (!mounted) return;

    if (confirm != true) {
      Navigator.pop(context);
      return;
    }

    final message = getMobileNumberMessages(
      panel: panel,
      newNumber: newNumber,
      index: widget.index,
    );

    if (message.isEmpty) {
      setState(() => _errorText = 'Failed to generate message');
      return;
    }

    final result =
        (await _trySendSms(
          context,
          device,
          smsPermission,
          panel.panelSimNumber,
          [message],
        )) ??
        false;
    if (!mounted) return;

    if (result) {
      unawaited(
        ref
            .read(panelsProvider.notifier)
            .updatePanelData(
              userId: panel.usrId,
              panelId: panel.pnlId,
              key: 'mobile_number${widget.index.toString()}',
              value: newNumber,
              flow: PanelActionFlow.addNumber,
            ),
      );
    } else {
      ToastHelper.show(context, 'Cancelled');
      Navigator.pop(context);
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

String getMobileNumberMessages({
  required PanelData panel,
  required String newNumber,
  required int index,
}) {
  index += 1;
  if (index == 2) {
    return '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+91$newNumber*
#03-+91${panel.mobileNumber2}*
#04-+91${panel.mobileNumber3}*
#05-+91${panel.mobileNumber4}*
>
''';
  } else if (index == 3) {
    return '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+91${panel.mobileNumber1}*
#03-+91$newNumber*
#04-+91${panel.mobileNumber3}*
#05-+91${panel.mobileNumber4}*
>
''';
  } else if (index == 4) {
    return '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+91${panel.mobileNumber1}*
#03-+91${panel.mobileNumber2}*
#04-+91$newNumber*
#05-+91${panel.mobileNumber4}*
>
''';
  } else if (index == 5) {
    return '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+91${panel.mobileNumber1}*
#03-+91${panel.mobileNumber2}*
#04-+91${panel.mobileNumber3}*
#05-+91$newNumber*
>
''';
  } else if (index == 6) {
    return '''
< 1234 TEL NO
#06-+91$newNumber*
#07-+91${panel.mobileNumber6}*
#08-+91${panel.mobileNumber7}*
#09-+91${panel.mobileNumber8}*
#10-+91${panel.mobileNumber9}*
>
''';
  } else if (index == 7) {
    return '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+91$newNumber*
#08-+91${panel.mobileNumber7}*
#09-+91${panel.mobileNumber8}*
#10-+91${panel.mobileNumber9}*
>
''';
  } else if (index == 8) {
    return '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+91${panel.mobileNumber6}*
#08-+91$newNumber*
#09-+91${panel.mobileNumber8}*
#10-+91${panel.mobileNumber9}*
>
''';
  } else if (index == 9) {
    return '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+91${panel.mobileNumber6}*
#08-+91${panel.mobileNumber7}*
#09-+91$newNumber*
#10-+91${panel.mobileNumber9}*
>
''';
  } else if (index == 10) {
    return '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+91${panel.mobileNumber6}*
#08-+91${panel.mobileNumber7}*
#09-+91${panel.mobileNumber8}*
#10-+91$newNumber*
>
''';
  } else {
    return '';
  }
}
