import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:fog_gen_new/utils/common_classes.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/data/pojo/panel_data.dart';
import '../bottom_sheet_dialog/add_number.dart';
import '../widgets/app_bar.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class AddNumberSolitarePage extends ConsumerStatefulWidget {
  final PanelData panelData;
  const AddNumberSolitarePage({super.key, required this.panelData});

  @override
  ConsumerState<AddNumberSolitarePage> createState() =>
      _AddNumberSolitarePageState();
}

class _AddNumberSolitarePageState extends ConsumerState<AddNumberSolitarePage> {
  late PanelData panelData;

  @override
  void initState() {
    super.initState();
    panelData = widget.panelData; // initialize once
  }

  List<String> getNumbers(PanelData panel) {
    final allNumbers = [
      panel.mobileNumber1,
      panel.mobileNumber2,
      panel.mobileNumber3,
      panel.mobileNumber4,
      panel.mobileNumber5,
      panel.mobileNumber6,
      panel.mobileNumber7,
      panel.mobileNumber8,
      panel.mobileNumber9,
      panel.mobileNumber10,
    ];

    return allNumbers.sublist(0, 9); // show only first 9 numbers
  }

  Future<String> getDevice() async {
    final device = await SharedPreferenceHelper.getDeviceType();
    return device;
  }

  List<String> getExistingNumbers(PanelData panel) {
    return getNumbers(panel)
        .where((number) => number.trim().isNotEmpty && number != "0000000000")
        .toList();
  }

  Future<void> _sendDeleteMsg(
    BuildContext context,
    PanelData panel,
    int slotIndex,
  ) async {
    final title = "Do you want to DELETE MOBILE NUMBER ${slotIndex + 1}?";
    final confirm = await showConfirmationDialog(
      context: context,
      message: title,
    );
    if (!context.mounted) return;

    if (confirm != true) {
      ToastHelper.show(context, 'Cancelled');
      return;
    }

    String device = await getDevice();
    final smsPermission = await Permission.sms.status;
    if (!context.mounted) return;

    var message = '';
    final smsSlot = slotIndex + 1;
    if (smsSlot == 2) {
      message =
          '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+910000000000*
#03-+91${panel.mobileNumber2}*
#04-+91${panel.mobileNumber3}*
#05-+91${panel.mobileNumber4}*
>
''';
    } else if (smsSlot == 3) {
      message =
          '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+91${panel.mobileNumber1}*
#03-+910000000000*
#04-+91${panel.mobileNumber3}*
#05-+91${panel.mobileNumber4}*
>
''';
    } else if (smsSlot == 4) {
      message =
          '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+91${panel.mobileNumber1}*
#03-+91${panel.mobileNumber2}*
#04-+910000000000*
#05-+91${panel.mobileNumber4}*
>
''';
    } else if (smsSlot == 5) {
      message =
          '''
< 1234 TEL NO
#01-+91${panel.adminMobileNumber}*
#02-+91${panel.mobileNumber1}*
#03-+91${panel.mobileNumber2}*
#04-+91${panel.mobileNumber3}*
#05-+910000000000*
>
''';
    } else if (smsSlot == 6) {
      message =
          '''
< 1234 TEL NO
#06-+910000000000*
#07-+91${panel.mobileNumber6}*
#08-+91${panel.mobileNumber7}*
#09-+91${panel.mobileNumber8}*
#10-+91${panel.mobileNumber9}*
>
''';
    } else if (smsSlot == 7) {
      message =
          '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+910000000000*
#08-+91${panel.mobileNumber7}*
#09-+91${panel.mobileNumber8}*
#10-+91${panel.mobileNumber9}*
>
''';
    } else if (smsSlot == 8) {
      message =
          '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+91${panel.mobileNumber6}*
#08-+910000000000*
#09-+91${panel.mobileNumber8}*
#10-+91${panel.mobileNumber9}*
>
''';
    } else if (smsSlot == 9) {
      message =
          '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+91${panel.mobileNumber6}*
#08-+91${panel.mobileNumber7}*
#09-+910000000000*
#10-+91${panel.mobileNumber9}*
>
''';
    } else if (smsSlot == 10) {
      message =
          '''
< 1234 TEL NO
#06-+91${panel.mobileNumber5}*
#07-+91${panel.mobileNumber6}*
#08-+91${panel.mobileNumber7}*
#09-+91${panel.mobileNumber8}*
#10-+910000000000*
>
''';
    }

    final isSend = await trySendSms(
      context,
      device,
      smsPermission,
      panel.panelSimNumber,
      [message],
    );
    if (!context.mounted) return;

    if (isSend == true) {
      unawaited(
        ref
            .read(panelsProvider.notifier)
            .updatePanelData(
              userId: panel.usrId,
              panelId: panel.pnlId,
              key: 'mobile_number$slotIndex',
              value: "0000000000",
              flow: PanelActionFlow.deleteNumber,
            ),
      );
    } else {
      ToastHelper.show(context, 'Cancelled');
    }
  }

  @override
  Widget build(BuildContext context) {
    final numbers = getNumbers(panelData);
    final existingNumbers = getExistingNumbers(panelData);

    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;
      if (next.actionFlow == PanelActionFlow.deleteNumber) {
        if (prev?.isMutating != true && next.isMutating) {
          ProgressDialog.show(context);
        } else if (prev?.isMutating == true && !next.isMutating) {
          ProgressDialog.dismiss(context);
        }
      }

      if (next.eventSeq == prev?.eventSeq) return;
      if (next.event == PanelEvent.updateSuccess && next.updatedPanel != null) {
        AppLogger.d('update number success');
        setState(() {
          panelData = next.updatedPanel!;
        });
        if (next.actionFlow == PanelActionFlow.deleteNumber) {
          ToastHelper.show(context, 'Number deleted successfully!');
        }
      } else if (next.event == PanelEvent.updateFailure &&
          next.actionFlow == PanelActionFlow.deleteNumber) {
        AppLogger.w('delete number failure');
        ToastHelper.show(context, next.eventMessage);
      }
    });

    return Scaffold(
      appBar: const CustomAppBar(pageName: 'Add Number', isFilter: false),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            const VerticalSpace(),
            Padding(
              padding: const EdgeInsets.only(left: 15),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  panelData.adminMobileNumber,
                  style: TextStyle(
                    color: context.tokens.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const VerticalSpace(),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: numbers.length,
              itemBuilder: (context, index) {
                final number = numbers[index];
                final isEmpty = number == "0000000000" || number.trim().isEmpty;

                return Container(
                  margin: const EdgeInsets.symmetric(
                    vertical: 1,
                    horizontal: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          number,
                          style: TextStyle(
                            color: context.tokens.ink,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          final updatedPanel =
                              await showModalBottomSheet<PanelData>(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: context.tokens.surfaceMuted,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(20),
                                  ),
                                ),
                                builder: (_) => AddNumberBottomSheet(
                                  panel: panelData,
                                  index: index + 1,
                                  existingNumbers: existingNumbers,
                                ),
                              );

                          if (updatedPanel != null && mounted) {
                            setState(() {
                              panelData = updatedPanel;
                            });
                          }
                        },
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: context.tokens.borderStrong,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.edit,
                            color: context.tokens.ink,
                            size: 18,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: isEmpty
                            ? null
                            : () =>
                                  _sendDeleteMsg(context, panelData, index + 1),
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: isEmpty
                                ? context.tokens.muted
                                : context.tokens.borderStrong,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.delete,
                            color: isEmpty
                                ? context.tokens.surface
                                : context.tokens.danger,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
