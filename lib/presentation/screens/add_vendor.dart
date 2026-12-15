import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../utils/auth_helper.dart';
import '../../utils/responsive.dart';
import '../dialog/confirmation_dialog.dart';
import '../dialog/progress.dart';
import '../widgets/app_bar.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class AddVendorPage extends StatelessWidget {
  const AddVendorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AddVendorUI();
  }
}

class AddVendorUI extends ConsumerStatefulWidget {
  const AddVendorUI({super.key});

  @override
  ConsumerState<AddVendorUI> createState() => _AddVendorPageState();
}

class _AddVendorPageState extends ConsumerState<AddVendorUI> {
  final vendorNameController = TextEditingController();
  final vendorEmailIdController = TextEditingController();
  final vendorAddressController = TextEditingController();
  final vendorMobileNumberController = TextEditingController();
  int? userId;

  @override
  void dispose() {
    vendorNameController.dispose();
    vendorEmailIdController.dispose();
    vendorAddressController.dispose();
    vendorMobileNumberController.dispose();
    super.dispose();
  }

  int _currentStep = 0;
  final List<Map<String, dynamic>> _steps = [];

  @override
  void initState() {
    super.initState();

    _steps.addAll([
      {
        'label': 'Vendor Name',
        'controller': vendorNameController,
        'keyboardType': TextInputType.text,
        'maxLength': 20,
      },
      {
        'label': 'Vendor Mobile Number',
        'controller': vendorMobileNumberController,
        'keyboardType': TextInputType.phone,
        'maxLength': 10,
      },
      {
        'label': 'Vendor E-Mail Id',
        'controller': vendorEmailIdController,
        'keyboardType': TextInputType.emailAddress,
      },
      {
        'label': 'Vendor Address',
        'controller': vendorAddressController,
        'keyboardType': TextInputType.text,
        'maxLength': 30,
      },
    ]);
  }

  Future<void> _goToNext() async {
    final step = _steps[_currentStep];
    final controller = step['controller'] as TextEditingController;
    final label = step['label'] as String;
    final value = controller.text.trim();

    if (value.isEmpty) {
      ToastHelper.show(context, 'Please fill is $label');
      return;
    }

    if (label == 'Vendor Mobile Number' && value.length != 10) {
      ToastHelper.show(
        context,
        'Vendor Mobile Number must be exactly 10 digits',
      );
      return;
    }

    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
      });
    } else {
      final confirmed = await showConfirmationDialog(
        context: context,
        message:
            'Do you want to add vendor named ${vendorNameController.text.trim()}?',
      );

      if (confirmed == true) {
        await _addVendor();
      }
    }
  }

  Future<void> _addVendor() async {
    final vendorName = vendorNameController.text.trim();
    final vendorMobileNumber = vendorMobileNumberController.text.trim();
    final vendorEmailAddress = vendorEmailIdController.text.trim();
    final vendorAddress = vendorAddressController.text.trim();
    userId = await SharedPreferenceHelper.getUserId();
    final currentTime = DateFormat(
      'yyyy-MM-dd HH:mm:ss',
    ).format(DateTime.now());
    AppLogger.d('Add Vendor Params:');
    AppLogger.d('userId: $userId');
    AppLogger.d('vendorName: $vendorName');
    AppLogger.d('vendorMobile: $vendorMobileNumber');
    AppLogger.d('vendorEmail: $vendorEmailAddress');
    AppLogger.d('vendorAddress: $vendorAddress');
    AppLogger.d('createdAt: $currentTime');

    if (!mounted) return;

    if (userId == null) {
      ToastHelper.show(context, 'User ID not found');
      return;
    }
    await ref
        .read(vendorProvider.notifier)
        .addVendor(
          userId: userId.toString(),
          vendorName: vendorName,
          vendorEmail: vendorEmailAddress,
          vendorMobile: vendorMobileNumber,
          vendorAddress: vendorAddress,
          createdAt: currentTime,
        );
  }

  /// Leaves the vendor step. Opened from Home's banner → back to Home
  /// (result [added]); opened right after login (nothing below) → Home.
  void _leave(BuildContext context, {required bool added}) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop(added);
    } else {
      context.go(AppRoutes.home);
    }
  }

  void _goToPreviousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentStepData = _steps[_currentStep];

    final fontSize = Responsive.fontSize(context);
    final spacingBwtView = Responsive.spacingBwtView(context);
    final smallTextSize = Responsive.smallTextSize(context);

    ref.listen<VendorViewState>(vendorProvider, (prev, next) async {
      final wasLoading = prev?.isLoading == true;
      if (!wasLoading && next.isLoading) {
        ProgressDialog.show(context);
        return;
      }
      if (wasLoading && !next.isLoading) {
        await ProgressDialog.dismiss(context);
      }

      if (prev?.eventSeq == next.eventSeq) return;
      if (!context.mounted) return;

      if (next.event == VendorEvent.addSuccess) {
        ToastHelper.show(context, next.message);
        _leave(context, added: true);
      } else if (next.event == VendorEvent.addFailure) {
        ToastHelper.show(context, 'Error while adding Vendor');
      }
    });

    return Scaffold(
      backgroundColor: context.tokens.page,
      appBar: CustomAppBar(
        pageName: 'Add Vendor',
        isFilter: false,
        isDash: false,
        isProfile: false,
        onBack: () => _leave(context, added: false),
      ),
      body: Column(
        children: [
          Container(
            color: context.tokens.borderStrong,
            padding: EdgeInsets.symmetric(
              horizontal: spacingBwtView,
              vertical: spacingBwtView * 0.7,
            ),
            child: Row(
              children: [
                Icon(Icons.info, size: fontSize, color: context.tokens.ink),
                SizedBox(width: spacingBwtView * 0.5),
                Text(
                  'Please add the Vendor details...',
                  style: TextStyle(
                    color: context.tokens.ink,
                    fontSize: smallTextSize,
                  ),
                ),
              ],
            ),
          ),

          // Scrolls, so a small phone with the keyboard open can still
          // reach every button.
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: EdgeInsets.all(spacingBwtView * 2.5),
                margin: EdgeInsets.only(top: spacingBwtView * 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppTextField(
                      label: currentStepData['label'],
                      keyboardType: currentStepData['keyboardType'],
                      controller: currentStepData['controller'],
                      maxLength: currentStepData['maxLength'],
                      showCounter: true,
                    ),
                    VerticalSpace(height: spacingBwtView),
                    Row(
                      children: [
                        if (_currentStep > 0)
                          Expanded(
                            child: AppButton.secondary(
                              label: 'BACK',
                              onPressed: _goToPreviousStep,
                            ),
                          ),
                        if (_currentStep > 0) const SizedBox(width: 10),
                        Expanded(
                          child: AppButton.primary(
                            label: _currentStep == _steps.length - 1
                                ? 'SUBMIT'
                                : 'NEXT',
                            onPressed: _goToNext,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => _leave(context, added: false),
                      child: Text(
                        'Skip for now',
                        style: TextStyle(
                          color: context.tokens.ink,
                          fontSize: fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
