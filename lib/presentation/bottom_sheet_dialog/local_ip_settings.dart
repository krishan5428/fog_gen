import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/core/utils/ip_checker.dart';
import 'package:fog_gen_new/core/utils/packets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dialog/confirmation_dialog.dart';
import '../dialog/progress.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

void showLocalIpSettings(
  BuildContext context,
  String response,
  SocketRepository socketRepository,
) {
  final List<String> extractedValues = getExtractedResponse(response);

  final TextEditingController deviceIPController = TextEditingController(
    text: extractedValues.isNotEmpty ? extractedValues[0] : '',
  );
  final TextEditingController subnetMaskController = TextEditingController(
    text: extractedValues.length > 1 ? extractedValues[1] : '',
  );
  final TextEditingController defaultGatewayController = TextEditingController(
    text: extractedValues.length > 2 ? extractedValues[2] : '',
  );
  final TextEditingController dns1Controller = TextEditingController(
    text: extractedValues.length > 3 ? extractedValues[3] : '',
  );
  final TextEditingController dns2Controller = TextEditingController(
    text: extractedValues.length > 4 ? extractedValues[4] : '',
  );
  final TextEditingController portController = TextEditingController(
    text: extractedValues.length > 5 ? extractedValues[5] : '',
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

            final deviceIP = deviceIPController.text.trim();
            final subnetMask = subnetMaskController.text.trim();
            final defaultGateway = defaultGatewayController.text.trim();
            final dns1 = dns1Controller.text.trim();
            final dns2 = dns2Controller.text.trim();
            final port = portController.text.trim();

            if (!isValidIpv4(deviceIP)) {
              errorMessages.add('Invalid Device IP');
            }
            if (!isValidIpv4(subnetMask)) {
              errorMessages.add('Invalid Subnet Mask');
            }
            if (!isValidIpv4(defaultGateway)) {
              errorMessages.add('Invalid Default Gateway');
            }
            if (!isValidIpv4(dns1)) errorMessages.add('Invalid DNS 1');
            if (!isValidIpv4(dns2)) errorMessages.add('Invalid DNS 2');

            if (!isValidPort(port)) {
              errorMessages.add('Invalid Port Number');
            }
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
                    "Local IP Settings",
                    style: AppText.title.copyWith(fontWeight: FontWeight.bold),
                  ),
                  VerticalSpace(height: 20),
                  AppTextField(
                    label: 'Device IP',
                    controller: deviceIPController,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [IpInputFormatter()],
                    maxLength: 15,
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: 'Subnet Mask',
                    controller: subnetMaskController,
                    maxLength: 15,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [IpInputFormatter()],
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: 'Default Gateway',
                    controller: defaultGatewayController,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [IpInputFormatter()],
                    maxLength: 15,
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: 'DNS 1',
                    controller: dns1Controller,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [IpInputFormatter()],
                    maxLength: 15,
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: 'DNS 2',
                    controller: dns2Controller,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [IpInputFormatter()],
                    maxLength: 15,
                  ),
                  VerticalSpace(),
                  AppTextField(
                    label: 'Port Number',
                    controller: portController,
                    keyboardType: AppTextField.numeric,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 5,
                  ),
                  // Error display at bottom
                  if (errorMessages.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12.0),
                      child: Column(
                        children: errorMessages
                            .map(
                              (e) => Text(
                                e,
                                style: AppText.body.copyWith(
                                  color: context.tokens.danger,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                            .toList(),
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
                          validateFields();
                          setState(() {});

                          if (errorMessages.isNotEmpty) return;

                          final result = await showConfirmationDialog(
                            context: context,
                            message: 'Do you want to update Local IP settings?',
                            cancelText: 'No',
                            confirmText: 'Yes',
                          );

                          if (result == true && context.mounted) {
                            ProgressDialog.show(
                              context,
                              message: 'Updating Local IP data...',
                            );

                            try {
                              final response = await socketRepository
                                  .sendPacketSR1(
                                    Packets.getPacket(
                                      isReadPacket: false,
                                      args: [
                                        "002",
                                        deviceIPController.text.trim(),
                                        subnetMaskController.text.trim(),
                                        defaultGatewayController.text.trim(),
                                        dns1Controller.text.trim(),
                                        dns2Controller.text.trim(),
                                        portController.text.trim(),
                                      ],
                                    ),
                                  );

                              if (!context.mounted) return;
                              await ProgressDialog.dismiss(context);
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              if (response.contains('#0*E')) {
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
