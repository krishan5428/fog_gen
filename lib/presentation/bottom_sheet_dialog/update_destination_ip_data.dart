import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/core/utils/ip_checker.dart';
import 'package:fog_gen_new/core/utils/packets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dialog/confirmation_dialog.dart';
import '../dialog/progress.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

void showDestinationIPUpdateData(
  BuildContext context,
  String response,
  SocketRepository socketRepository,
  String title,
) {
  final List<String> extractedValues = getExtractedResponse(response);
  AppLogger.d('extracted values list: $extractedValues');

  final Map<String, String> numberToLetter = {
    '1': 'DISABLE',
    '2': 'IP',
    '3': 'GPRS',
    '4': 'IP+GPRS',
  };

  final Map<String, String> letterToNumber = {
    'DISABLE': '1',
    'IP': '2',
    'GPRS': '3',
    'IP+GPRS': '4',
  };

  String selectedLetter =
      numberToLetter[extractedValues.length > 1 ? extractedValues[1] : '1'] ??
      'DISABLE';

  final TextEditingController ip1Controller = TextEditingController(
    text: extractedValues.length > 2 ? extractedValues[2] : '',
  );
  final TextEditingController port1Controller = TextEditingController(
    text: extractedValues.length > 3 ? extractedValues[3] : '',
  );

  List<String> errorMessages = [];

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.tokens.surfaceMuted,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          void validateFields() {
            errorMessages.clear();

            final ip = ip1Controller.text.trim();
            final port = port1Controller.text.trim();

            if (!isValidIpv4(ip)) errorMessages.add('Invalid IP address');

            if (!isValidPort(port)) {
              errorMessages.add('Invalid port number');
            }

            setState(() {});
          }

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
                    "UPDATE $title",
                    style: AppText.title.copyWith(fontWeight: FontWeight.bold),
                  ),
                  VerticalSpace(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: context.tokens.surface,
                      border: Border.all(color: context.tokens.ink),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: DropdownButton<String>(
                      value: selectedLetter,
                      isExpanded: true,
                      // DropdownButton replaces the theme's text style,
                      // so the colour must be given here.
                      style: AppText.bodyStrong.copyWith(
                        color: context.tokens.ink,
                      ),
                      dropdownColor: context.tokens.surface,
                      underline: const SizedBox(),
                      hint: Text('$title Server'),
                      items: ['DISABLE', 'IP', 'GPRS', 'IP+GPRS']
                          .map(
                            (option) => DropdownMenuItem(
                              value: option,
                              child: Text(option),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => selectedLetter = value);
                        }
                      },
                    ),
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: '$title Server IP',
                    controller: ip1Controller,
                    maxLength: 15,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [IpInputFormatter()],
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: '$title Port Number',
                    controller: port1Controller,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 5,
                  ),
                  VerticalSpace(),
                  if (errorMessages.isNotEmpty)
                    Column(
                      children: errorMessages
                          .map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(top: 6.0),
                              child: Text(
                                e,
                                style: AppText.body.copyWith(
                                  color: context.tokens.danger,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text("Cancel", style: AppText.body),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.tokens.ink,
                          foregroundColor: context.tokens.onInk,
                        ),
                        onPressed: () async {
                          validateFields();

                          if (errorMessages.isNotEmpty) return;

                          final confirm = await showConfirmationDialog(
                            context: context,
                            message: 'Do you want to update $title settings?',
                            cancelText: 'No',
                            confirmText: 'Yes',
                          );

                          AppLogger.d('confirm: $confirm');

                          if (confirm == true) {
                            AppLogger.d('entered 1');
                            final selectedNumber =
                                letterToNumber[selectedLetter] ?? '1';

                            String type = "";

                            if (title == 'CMS 1') {
                              type = "001";
                            } else if (title == "CMS 2") {
                              type = "002";
                            } else if (title == "PUSH SERVER") {
                              type = "003";
                            }
                            AppLogger.d('entered 2: $title');
                            AppLogger.d('entered 3: $type');

                            if (!context.mounted) return;
                            if (type.isNotEmpty) {
                              AppLogger.d('entered');
                              ProgressDialog.show(
                                context,
                                message: 'Updating $title settings...',
                              );
                              try {
                                final result = await socketRepository
                                    .sendPacketSR1(
                                      Packets.getPacket(
                                        isReadPacket: false,
                                        args: [
                                          "003",
                                          type,
                                          selectedNumber,
                                          ip1Controller.text.trim(),
                                          port1Controller.text.trim(),
                                        ],
                                      ),
                                    );
                                if (!context.mounted) return;
                                await ProgressDialog.dismiss(context);
                                if (!context.mounted) return;

                                Navigator.pop(context);

                                if (result.contains('#0*E')) {
                                  ToastHelper.show(
                                    context,
                                    'Submitted successfully',
                                  );
                                } else {
                                  ToastHelper.show(context, 'Error');
                                }
                              } catch (_) {
                                if (!context.mounted) return;
                                await ProgressDialog.dismiss(context);
                                if (!context.mounted) return;
                                ToastHelper.show(
                                  context,
                                  'Unable to reach panel. Please try again.',
                                );
                              }
                            } else {
                              ToastHelper.show(
                                context,
                                'Something went wrong!',
                              );
                            }
                          }
                        },
                        child: const Text("Submit"),
                      ),
                    ],
                  ),
                  VerticalSpace(height: 10),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

List<String> getExtractedResponse(String response) {
  if (response.isEmpty) return [];

  // Remove the leading "S*002#" (anything before the first #) and trailing "*E"
  final cleaned = response
      .replaceAll(RegExp(r'^S\*[^#]*#'), '')
      .replaceAll('*E', '');

  // Split by '#' to get each field
  final parts = cleaned.split('#');

  // Remove any empty strings
  return parts.where((part) => part.isNotEmpty).toList();
}
