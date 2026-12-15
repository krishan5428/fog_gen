import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/core/utils/ip_checker.dart';
import 'package:fog_gen_new/core/utils/site_address_rules.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/ok_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/dialog/progress_with_message.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../../utils/responsive.dart';
import '../../widgets/app_bar.dart';
import 'add_panel_view_model.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class AddPanelFormScreen extends ConsumerStatefulWidget {
  const AddPanelFormScreen({
    super.key,
    required this.panelType,
    required this.panelName,
  });

  final String panelType;
  final String panelName;

  @override
  ConsumerState<AddPanelFormScreen> createState() => _AddPanelFormScreenState();
}

class _AddPanelFormScreenState extends ConsumerState<AddPanelFormScreen> {
  final AddPanelViewModel _vm = AddPanelViewModel();

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = Responsive.fontSize(context);
    final smallTextSize = Responsive.smallTextSize(context);
    final spacingBwtView = Responsive.spacingBwtView(context);

    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;
      if (next.actionFlow != PanelActionFlow.addIpGprs) return;
      if (next.eventSeq == prev?.eventSeq) return;

      if (next.event == PanelEvent.addSuccess) {
        ProgressDialog.dismiss(context);
        ToastHelper.show(context, 'Panel added successfully');
        Navigator.of(context).pop(true);
      } else if (next.event == PanelEvent.addFailure) {
        ProgressDialog.dismiss(context);
        ToastHelper.show(context, 'Error: while adding panel');
      }
    });

    return Scaffold(
      backgroundColor: context.tokens.page,
      appBar: CustomAppBar(
        pageName: 'Add Panel Details',
        isFilter: false,
        isProfile: false,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: Column(
        children: [
          _buildInfoBar(fontSize, spacingBwtView),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(spacingBwtView * 1.2),
              child: ListenableBuilder(
                listenable: _vm,
                builder: (context, _) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildGeneralDetails(_vm, fontSize, spacingBwtView),
                      SizedBox(height: spacingBwtView),
                      _buildGprsSettings(_vm, fontSize, spacingBwtView),
                      _buildIpSettings(_vm, fontSize, spacingBwtView),
                      SizedBox(height: spacingBwtView * 2.5),
                      _buildMandatoryNote(smallTextSize, spacingBwtView),
                      Center(
                        child: AppButton.primary(
                          label: 'Save Panel',
                          onPressed: () => _onSavePressed(context, _vm),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onSavePressed(
    BuildContext context,
    AddPanelViewModel vm,
  ) async {
    final panelsState = ref.read(panelsProvider);
    final siteNames = panelsState.siteNames;
    final simNumbers = panelsState.panelSimNumbers;

    final validationError = vm.validateForm(
      existingSiteNames: siteNames,
      existingPanelSims: simNumbers,
    );

    if (validationError != null) {
      ToastHelper.show(context, validationError);
      return;
    }

    ProgressDialog.show(context);
    final connectionStatus = await vm.connectToPanel();
    if (!context.mounted) return;
    ProgressDialog.dismiss(context);

    var proceedToSave = false;

    if (connectionStatus == ConnectionStatus.failed) {
      final saveOffline = await showConfirmationDialog(
        context: context,
        message:
            'Could not connect to the panel to verify settings.\n\n'
            'This might be due to no internet or incorrect IP.\n'
            'Do you want to save this panel offline anyway?',
        title: 'Connection Failed',
        cancelText: 'Cancel',
        confirmText: 'Save Offline',
      );
      if (!context.mounted) return;

      if (saveOffline != true) return;
      proceedToSave = true;
    } else if (connectionStatus == ConnectionStatus.alreadyConnected) {
      final shouldDisconnect = await _showAlreadyConnectedDialog(context);
      if (shouldDisconnect) {
        final disconnected = await vm.forceDisconnect();
        if (disconnected) proceedToSave = true;
      }
    } else {
      proceedToSave = true;
    }

    if (!proceedToSave || !context.mounted) return;

    final smsSent = await _handleNeuronPanels(
      context,
      panelNumber: vm.panelSimNumberController.text,
      adminNumber: vm.adminNumberController.text,
      address: vm.addressController.text,
    );
    if (!context.mounted) return;

    if (!smsSent) {
      unawaited(
        showInfoDialog(context: context, message: 'SMS operation Cancelled'),
      );
      return;
    }

    final panelData = await vm.prepareSaveData(
      panelType: widget.panelType,
      panelName: widget.panelName,
    );

    if (panelData != null && context.mounted) {
      ProgressDialog.show(context);

      unawaited(
        ref
            .read(panelsProvider.notifier)
            .addPanel(
              userId: panelData['usr_id'] ?? '',
              panelType: panelData['pnl_type'] ?? '',
              panelName: panelData['panel_name'] ?? '',
              site: panelData['site_name'] ?? '',
              panelSimNumber: panelData['panel_sim_number'] ?? '',
              adminCode: panelData['admin_code'] ?? '',
              adminMobileNumber: panelData['admin_mobile_number'] ?? '',
              mobileNumberSubId: panelData['mobile_number_sub_id'] ?? '',
              mobileNumber1: panelData['mobile_number1'] ?? '',
              mobileNumber2: panelData['mobile_number2'] ?? '',
              mobileNumber3: panelData['mobile_number3'] ?? '',
              mobileNumber4: panelData['mobile_number4'] ?? '',
              mobileNumber5: panelData['mobile_number5'] ?? '',
              mobileNumber6: panelData['mobile_number6'] ?? '',
              mobileNumber7: panelData['mobile_number7'] ?? '',
              mobileNumber8: panelData['mobile_number8'] ?? '',
              mobileNumber9: panelData['mobile_number9'] ?? '',
              mobileNumber10: panelData['mobile_number10'] ?? '',
              address: panelData['site_address'] ?? '',
              cOn: panelData['c_on'] ?? '',
              password: panelData['pass'] ?? '',
              ip_address: panelData['ip_add'] ?? '',
              is_ip_gsm_panel: panelData['is_ip_gsm_panel'] ?? false,
              is_ip_panel: panelData['is_ip_panel'] ?? false,
              port_no: panelData['port_no'] ?? '',
              static_ip_address: panelData['static_ip'] ?? '',
              static_port_no: panelData['static_port'] ?? '',
              mac_id: panelData['pnl_mac'] ?? '',
              version: panelData['pnl_ver'] ?? '',
              panel_acc_no: panelData['pnl_acc_no'] ?? '',
              flow: PanelActionFlow.addIpGprs,
            ),
      );
    }
  }

  Future<bool> _showAlreadyConnectedDialog(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Text('Connection Status'),
              content: const Text(
                'This panel appears to be already connected.',
              ),
              actions: [
                TextButton(
                  child: Text(
                    'Force Disconnect',
                    style: TextStyle(color: context.tokens.danger),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                ),
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Future<bool> _handleNeuronPanels(
    BuildContext context, {
    required String panelNumber,
    required String adminNumber,
    required String address,
  }) async {
    final message1 =
        '''
< 1234 TEL NO
#01-+91$adminNumber*
#02-+910000000000*
#03-+910000000000*
#04-+910000000000*
#05-+910000000000*
>
''';
    final message2 = '< 1234 SIGNATURE $address* >';

    try {
      final result = await ProgressDialogWithMessage.show(
        context,
        messages: [message1, message2],
        panelSimNumber: panelNumber,
      );
      return result == true;
    } catch (_) {
      return false;
    }
  }

  Widget _buildInfoBar(double fontSize, double spacing) {
    return Container(
      color: context.tokens.borderStrong,
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: spacing, vertical: spacing / 2),
      child: Row(
        children: [
          Icon(Icons.info, size: fontSize, color: context.tokens.ink),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              'Please add the panel with Specific Panel Details...',
              style: TextStyle(color: context.tokens.ink, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, double fontSize) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize),
        ),
        Text(
          '*',
          style: TextStyle(color: context.tokens.danger, fontSize: fontSize),
        ),
      ],
    );
  }

  Widget _buildMandatoryNote(double smallTextSize, double spacing) {
    return Padding(
      padding: EdgeInsets.only(right: spacing * 1.2),
      child: Align(
        alignment: Alignment.topRight,
        child: Text(
          '* Indicating Mandatory Field',
          style: TextStyle(fontSize: smallTextSize * 0.8),
        ),
      ),
    );
  }

  Widget _buildGeneralDetails(
    AddPanelViewModel vm,
    double fontSize,
    double spacing,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: spacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('General Details', fontSize),
          SizedBox(height: spacing),
          AppTextField(
            label: 'Site Name',
            controller: vm.siteNameController,
            maxLength: 25,
          ),
          SizedBox(height: spacing),
          AppTextField(
            label: 'Site Address',
            controller: vm.addressController,
            maxLength: kSiteAddressMaxLength,
            showCounter: true,
          ),
        ],
      ),
    );
  }

  Widget _buildGprsSettings(
    AddPanelViewModel vm,
    double fontSize,
    double spacing,
  ) {
    return ExpansionTile(
      title: _buildSectionTitle('GSM Dialer Settings', fontSize),
      initiallyExpanded: true,
      children: [
        SizedBox(height: spacing),
        AppTextField(
          label: 'Panel SIM Number',
          controller: vm.panelSimNumberController,
          keyboardType: AppTextField.numeric,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 13,
        ),
        SizedBox(height: spacing),
        AppTextField(
          label: 'Admin SIM Number',
          controller: vm.adminNumberController,
          keyboardType: AppTextField.numeric,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 10,
        ),
        SizedBox(height: spacing),
      ],
    );
  }

  Widget _buildIpSettings(
    AddPanelViewModel vm,
    double fontSize,
    double spacing,
  ) {
    return ExpansionTile(
      title: _buildSectionTitle('IP Comm. Settings', fontSize),
      initiallyExpanded: true,
      children: [
        SizedBox(height: spacing),
        AppTextField(
          label: 'IP Address',
          keyboardType: AppTextField.numeric,
          inputFormatters: [IpInputFormatter()],
          controller: vm.ipAddressController,
          maxLength: 15,
        ),
        SizedBox(height: spacing),
        AppTextField(
          label: 'Port Number',
          controller: vm.portNumberController,
          maxLength: 5,
          keyboardType: AppTextField.numeric,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        SizedBox(height: spacing),
        AppTextField(
          label: 'Static IP Address',
          keyboardType: AppTextField.numeric,
          inputFormatters: [IpInputFormatter()],
          controller: vm.staticIpController,
          maxLength: 15,
        ),
        SizedBox(height: spacing),
        AppTextField(
          label: 'Static Port Number',
          controller: vm.staticPortController,
          maxLength: 5,
          keyboardType: AppTextField.numeric,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        SizedBox(height: spacing),
        AppTextField(
          label: 'Password',
          controller: vm.passwordController,
          maxLength: 4,
          keyboardType: AppTextField.numeric,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        SizedBox(height: spacing),
      ],
    );
  }
}
