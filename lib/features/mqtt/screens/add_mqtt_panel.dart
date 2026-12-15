import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fog_gen_new/core/utils/site_address_rules.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/features/mqtt/screens/imei_scanner_sheet.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/presentation/widgets/vertical_gap.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:logger/logger.dart';
import 'package:toastification/toastification.dart';

class AddMqttPanelPage extends ConsumerStatefulWidget {
  final String panelType;
  final String panelName;

  const AddMqttPanelPage({
    super.key,
    required this.panelType,
    required this.panelName,
  });

  @override
  ConsumerState<AddMqttPanelPage> createState() => _AddMqttPanelPageState();
}

class _AddMqttPanelPageState extends ConsumerState<AddMqttPanelPage> {
  final _logger = Logger();

  final siteController = TextEditingController();
  final imeiController = TextEditingController();
  final passwordController = TextEditingController();
  final adminNumberController = TextEditingController();
  final simNumberController = TextEditingController();
  final addressController = TextEditingController();

  @override
  void dispose() {
    siteController.dispose();
    imeiController.dispose();
    passwordController.dispose();
    adminNumberController.dispose();
    simNumberController.dispose();
    addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;
      if (next.actionFlow != PanelActionFlow.addMqtt) return;
      if (next.eventSeq == prev?.eventSeq) return;

      _logger.d('📢 EVENT: ${next.event}');

      if (next.event == PanelEvent.addSuccess) {
        _logger.i('✅ AddPanelSuccess received');
        ProgressDialog.dismiss(context);
        _showToast(
          'Device Added Successfully',
          type: ToastificationType.success,
        );
        Navigator.pop(context);
      } else if (next.event == PanelEvent.addFailure) {
        _logger.w('❌ AddPanelFailure received');
        ProgressDialog.dismiss(context);
        _showToast(next.eventMessage);
      }
    });

    return Scaffold(
      backgroundColor: context.tokens.page,
      appBar: CustomAppBar(
        pageName: 'Add Device Details',
        isFilter: false,
        onBack: () {
          Navigator.pop(context);
        },
      ),
      body: Column(
        children: [
          Container(
            color: context.tokens.borderStrong,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              children: [
                Icon(Icons.info, size: 15, color: context.tokens.ink),
                const SizedBox(width: 5),
                Text(
                  'Please add the device with Specific Device Details...',
                  style: TextStyle(color: context.tokens.ink, fontSize: 11.sp),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  children: [
                    AppTextField(
                      label: 'Site Name',
                      controller: siteController,
                      maxLength: 15,
                      showCounter: true,
                    ),
                    const VerticalSpace(height: 10),
                    AppTextField(
                      label: 'Device IMEI',
                      controller: imeiController,
                      maxLength: 15,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      suffixIcon: IconButton(
                        icon: Icon(
                          Icons.qr_code_scanner,
                          color: context.tokens.ink,
                        ),
                        onPressed: () async {
                          final scannedImei = await showImeiScanner(context);
                          if (scannedImei != null && mounted) {
                            setState(() {
                              imeiController.text = scannedImei;
                            });
                          }
                        },
                      ),
                      showCounter: true,
                    ),
                    const VerticalSpace(height: 10),
                    AppTextField(
                      label: 'Password',
                      controller: passwordController,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      showCounter: true,
                    ),
                    const VerticalSpace(height: 10),
                    AppTextField(
                      label: 'Admin SIM Number',
                      controller: adminNumberController,
                      maxLength: 10,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      showCounter: true,
                    ),
                    const VerticalSpace(height: 10),
                    AppTextField(
                      label: 'Device SIM Number',
                      controller: simNumberController,
                      maxLength: 13,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      showCounter: true,
                    ),
                    const VerticalSpace(height: 10),
                    AppTextField(
                      label: 'Address',
                      controller: addressController,
                      maxLength: kSiteAddressMaxLength,
                      showCounter: true,
                    ),
                    const VerticalSpace(height: 15),
                    AppButton.primary(label: 'SAVE DEVICE', onPressed: _submit),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showToast(
    String message, {
    ToastificationType type = ToastificationType.error,
  }) {
    if (!mounted) return;

    var cleanMessage = message.trim();
    if (cleanMessage.startsWith('Exception: ')) {
      cleanMessage = cleanMessage.replaceFirst('Exception: ', '').trim();
    }

    if (cleanMessage.isNotEmpty) {
      cleanMessage = cleanMessage[0].toUpperCase() + cleanMessage.substring(1);
    }

    ToastHelper.show(
      context,
      cleanMessage,
      type: type,
      title: type == ToastificationType.success ? 'Success' : 'Error',
    );
  }

  Future<void> _submit() async {
    final siteName = siteController.text.trim();
    final imei = imeiController.text.trim();
    final password = passwordController.text.trim();
    final adminNum = adminNumberController.text.trim();
    final simNum = simNumberController.text.trim();
    final address = addressController.text.trim();

    final panelsState = ref.read(panelsProvider);
    final siteNames = panelsState.siteNames;
    final panelSimNumbers = panelsState.panelSimNumbers;
    final existingImeis = panelsState.panels
        .map((p) => p.panelImei.trim())
        .toList();

    // 1. Site Name Validation
    if (siteName.isEmpty) {
      _showToast('Site Name cannot be empty.');
      return;
    }
    if (siteName.length > 15) {
      _showToast('Site Name cannot exceed 15 characters.');
      return;
    }
    if (siteNames.contains(siteName)) {
      _showToast('Site name "$siteName" already exists.');
      return;
    }

    // 2. Panel IMEI Validation
    if (imei.isEmpty) {
      _showToast('Device IMEI cannot be empty.');
      return;
    }
    if (imei.length != 15 || int.tryParse(imei) == null) {
      _showToast('Device IMEI must be exactly 15 digits.');
      return;
    }
    if (existingImeis.contains(imei)) {
      _showToast('Device IMEI "$imei" already exists.');
      return;
    }

    // 3. Password Validation
    if (password.isEmpty) {
      _showToast('Password cannot be empty.');
      return;
    }
    if (password.length != 4 || int.tryParse(password) == null) {
      _showToast('Password must be exactly 4 digits.');
      return;
    }

    // 4. Admin Number Validation
    if (adminNum.isEmpty) {
      _showToast('Admin Number cannot be empty.');
      return;
    }
    if (adminNum.length != 10 || int.tryParse(adminNum) == null) {
      _showToast('Admin Number must be exactly 10 digits.');
      return;
    }

    // 5. SIM Number Validation
    if (simNum.isEmpty) {
      _showToast('SIM Number cannot be empty.');
      return;
    }
    if ((simNum.length != 10 && simNum.length != 13) ||
        int.tryParse(simNum) == null) {
      _showToast('SIM Number must be either 10 or 13 digits.');
      return;
    }
    if (adminNum == simNum) {
      _showToast('Admin number and SIM number must be different.');
      return;
    }
    final formattedSimNum = simNum.length == 13 && simNum.startsWith('+91')
        ? simNum.substring(3)
        : simNum;
    if (panelSimNumbers.contains(formattedSimNum) ||
        panelSimNumbers.contains(simNum)) {
      _showToast('Device SIM number "$simNum" already exists.');
      return;
    }

    // 6. Address Validation
    final addressErr = siteAddressError(address);
    if (addressErr != null) {
      _showToast(addressErr);
      return;
    }

    final userId = await SharedPreferenceHelper.getUserId();
    if (!mounted) return;
    if (userId == null) {
      _showToast('User session not found. Please log in again.');
      return;
    }

    ProgressDialog.show(context, message: 'Saving device details...');

    unawaited(
      ref
          .read(panelsProvider.notifier)
          .addPanel(
            userId: userId.toString(),
            panelType: '4GCOM',
            panelName: widget.panelName,
            site: siteController.text,
            panelSimNumber: simNumberController.text.trim(),
            adminCode: '1234',
            adminMobileNumber: adminNumberController.text,
            mobileNumberSubId: '0',
            mobileNumber1: '0000000000',
            mobileNumber2: '0000000000',
            mobileNumber3: '0000000000',
            mobileNumber4: '0000000000',
            mobileNumber5: '0000000000',
            mobileNumber6: '0000000000',
            mobileNumber7: '0000000000',
            mobileNumber8: '0000000000',
            mobileNumber9: '0000000000',
            mobileNumber10: '0000000000',
            address: addressController.text,
            cOn: DateTime.now().toString(),
            password: passwordController.text,
            imei: imeiController.text,
            ip_address: '',
            port_no: '',
            static_ip_address: '',
            static_port_no: '',
            is_ip_panel: false,
            is_ip_gsm_panel: false,
            mac_id: '',
            version: '',
            flow: PanelActionFlow.addMqtt,
          ),
    );
  }
}
