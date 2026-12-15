import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/core/utils/packets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dialog/confirmation_dialog.dart';
import '../dialog/progress.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

void showPanelIdDialog(
  BuildContext context,
  String response,
  SocketRepository socketRepository,
) {
  final List<String> extractedValues = getExtractedResponse(response);

  final TextEditingController rvalueController = TextEditingController(
    text: extractedValues.isNotEmpty ? extractedValues[0] : '',
  );
  final TextEditingController lvalueController = TextEditingController(
    text: extractedValues.length > 1 ? extractedValues[1] : '',
  );
  final TextEditingController panelIdController = TextEditingController(
    text: extractedValues.length > 2 ? extractedValues[2] : '',
  );

  String? errorText;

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
                    "Panel ID",
                    style: AppText.title.copyWith(fontWeight: FontWeight.bold),
                  ),
                  VerticalSpace(height: 20),
                  AppTextField(
                    label: 'R Value',
                    controller: rvalueController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 6,
                    validator: (value) =>
                        !RegExp(r'^\d{6}$').hasMatch((value ?? '').trim())
                            ? 'Enter valid 6-digit R Value'
                            : null,
                    showCounter: true,
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: 'L Value',
                    controller: lvalueController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 6,
                    validator: (value) =>
                        !RegExp(r'^\d{6}$').hasMatch((value ?? '').trim())
                            ? 'Enter valid 6-digit L Value'
                            : null,
                    showCounter: true,
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: 'Panel ID',
                    controller: panelIdController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 6,
                    validator: (value) =>
                        !RegExp(r'^\d{6}$').hasMatch((value ?? '').trim())
                            ? 'Enter valid 6-digit Panel ID'
                            : null,
                    showCounter: true,
                  ),
                  if (errorText != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        errorText!,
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
                        child: const Text("Cancel", style: AppText.body),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.tokens.ink,
                          foregroundColor: context.tokens.onInk,
                        ),
                        onPressed: () async {
                          final rValue = rvalueController.text.trim();
                          final lValue = lvalueController.text.trim();
                          final panelId = panelIdController.text.trim();

                          if (rValue.isEmpty ||
                              lValue.isEmpty ||
                              panelId.isEmpty) {
                            setState(() {
                              errorText = 'All fields must be filled!';
                            });
                            return;
                          }
                          final sixDigits = RegExp(r'^\d{6}$');
                          if (!sixDigits.hasMatch(rValue) ||
                              !sixDigits.hasMatch(lValue) ||
                              !sixDigits.hasMatch(panelId)) {
                            setState(() {
                              errorText = 'All fields must be 6 digits';
                            });
                            return;
                          }
                          setState(() {
                            errorText = null;
                          });

                          final result = await showConfirmationDialog(
                            context: context,
                            message: 'Do you want to update Panel ID data?',
                            cancelText: 'No',
                            confirmText: 'Yes',
                          );

                          if (!context.mounted) return;
                          if (result == true) {
                            ProgressDialog.show(
                              context,
                              message: 'Updating Panel ID data...',
                            );
                            try {
                              final response = await socketRepository
                                  .sendPacketSR1(
                                    Packets.getPacket(
                                      isReadPacket: false,
                                      args: ["001", rValue, lValue, panelId],
                                    ),
                                  );
                              if (!context.mounted) return;
                              await ProgressDialog.dismiss(context);
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              if (response == 'S*001#0*E') {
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
                            Navigator.pop(context);
                            ToastHelper.show(context, 'Operation Cancelled');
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

  final cleaned = response
      .replaceAll(RegExp(r'^S\*.*?#'), '')
      .replaceAll('*E', '');

  final parts = cleaned.split('#');
  return parts.where((part) => RegExp(r'^\d+$').hasMatch(part)).toList();
}
