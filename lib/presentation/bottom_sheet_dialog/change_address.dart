import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../core/data/pojo/panel_data.dart';
import '../../core/responses/socket_repository.dart';
import '../../core/utils/application_class.dart';
import '../../core/utils/packets.dart';
import '../dialog/confirmation_dialog.dart';
import '../dialog/ok_dialog.dart';
import '../dialog/progress.dart';
import '../dialog/progress_with_message.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/core/utils/site_address_rules.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

/// Whether the panel accepted a site address write (packet 021).
///
/// SR1 panels echo the packet id with status 0, like every other write
/// (012 → "S*012#0*E"), so success is "S*021#0*E". The app used to expect
/// "S*007#0*E" (the output-control reply); that is still accepted so a
/// panel that answers that way keeps working.
bool isAddressWriteOk(String response) {
  final r = response.trim();
  return r == 'S*021#0*E' || r == 'S*007#0*E';
}

Future<PanelData?> showChangeAddressBottomSheet(
  BuildContext context,
  PanelData panelData,
) {
  return showModalBottomSheet<PanelData>(
    context: context,
    backgroundColor: context.tokens.surfaceMuted,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ChangeAddressSheet(panelData: panelData),
  );
}

class _ChangeAddressSheet extends ConsumerStatefulWidget {
  const _ChangeAddressSheet({required this.panelData});

  final PanelData panelData;

  @override
  ConsumerState<_ChangeAddressSheet> createState() =>
      _ChangeAddressSheetState();
}

class _ChangeAddressSheetState extends ConsumerState<_ChangeAddressSheet> {
  final TextEditingController _newAddressController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _newAddressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;
      if (next.actionFlow != PanelActionFlow.changeAddress) return;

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
              'Update Address',
              style: AppText.title.copyWith(fontWeight: FontWeight.bold),
            ),
            const VerticalSpace(height: 20),
            AppTextField(
              label: 'New Address',
              controller: _newAddressController,
              keyboardType: TextInputType.text,
              maxLength: kSiteAddressMaxLength,
              validator: (value) => siteAddressError(value),
              showCounter: true,
            ),
            if (_errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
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
    final panelData = widget.panelData;
    final newAddress = _newAddressController.text.trim();

    final addressErr = siteAddressError(newAddress);
    if (addressErr != null) {
      setState(() {
        _errorText = addressErr;
      });
      return;
    }
    setState(() {
      _errorText = null;
    });

    final confirm = await showConfirmationDialog(
      context: context,
      message: 'Do you want to update this address?',
      cancelText: 'No',
      confirmText: 'Yes',
    );
    if (!mounted) return;

    if (confirm != true) {
      ToastHelper.show(context, 'Cancelled');
      return;
    }

    /// 1. Handle IP or IP+GSM Panels
    if (panelData.isIpPanel || panelData.isIpGsmPanel) {
      try {
        final socketRepository = SocketRepository();
        Application().useSr1Panel(panelData);

        final response = await socketRepository.sendPacketSR1(
          Packets.getPacket(isReadPacket: false, args: ['021', newAddress]),
        );
        if (!mounted) return;

        if (isAddressWriteOk(response)) {
          unawaited(
            ref
                .read(panelsProvider.notifier)
                .updatePanelData(
                  userId: panelData.usrId,
                  panelId: panelData.pnlId,
                  key: 'site_address',
                  value: newAddress,
                  flow: PanelActionFlow.changeAddress,
                ),
          );
        } else {
          await _handleIpFailure(newAddress);
        }
      } catch (_) {
        if (!mounted) return;
        await _handleIpFailure(newAddress);
      }
      return;
    }

    /// 2. Handle GSM Only Panels
    await _sendSMSCommand(newAddress);
  }

  Future<void> _handleIpFailure(String newAddress) async {
    final panelData = widget.panelData;
    if (panelData.isIpGsmPanel) {
      final confirm = await showConfirmationDialog(
        context: context,
        message: 'Unable to connect via IP!\nDo you want to send SMS command?',
      );
      if (confirm == true && mounted) {
        await _sendSMSCommand(newAddress);
      }
    } else if (panelData.isIpPanel) {
      unawaited(
        showInfoDialog(
          context: context,
          message:
              'Seems like Panel is not connected!\nPlease check the Panel and try again!',
        ),
      );
    }
  }

  Future<void> _sendSMSCommand(String newAddress) async {
    final panelData = widget.panelData;
    final message = getAddressMessage(
      newAddress: newAddress,
      panelName: panelData.panelName,
    );

    final simNumber = panelData.panelSimNumber.trim();

    if (message.isEmpty || simNumber.isEmpty) {
      ToastHelper.show(context, 'Invalid address message or SIM number.');
      return;
    }

    final isSent = await ProgressDialogWithMessage.show(
      context,
      messages: [message],
      panelSimNumber: simNumber,
    );

    if (isSent == true && mounted) {
      unawaited(
        ref
            .read(panelsProvider.notifier)
            .updatePanelData(
              userId: panelData.usrId,
              panelId: panelData.pnlId,
              key: 'site_address',
              value: newAddress,
              flow: PanelActionFlow.changeAddress,
            ),
      );
    }
  }
}

String getAddressMessage({
  required String panelName,
  required String newAddress,
}) {
  return '< 1234 SIGNATURE #$newAddress* >';
}
