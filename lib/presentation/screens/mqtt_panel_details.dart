import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fog_gen_new/core/utils/site_address_rules.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/features/mqtt/services/admin_number_sync.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/ok_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:toastification/toastification.dart';

import '../../core/data/pojo/user_data.dart';

class MqttPanelDetailsScreen extends ConsumerStatefulWidget {
  final PanelData panelData;
  const MqttPanelDetailsScreen({super.key, required this.panelData});

  @override
  ConsumerState<MqttPanelDetailsScreen> createState() =>
      _MqttPanelDetailsScreenState();
}

class _MqttPanelDetailsScreenState
    extends ConsumerState<MqttPanelDetailsScreen> {
  late final TextEditingController deviceIdController;
  late final TextEditingController siteNameController;
  late final TextEditingController siteAddressController;
  late final TextEditingController imeiController;
  late final TextEditingController panelSimController;
  late final TextEditingController adminSimController;

  String _userRole = 'customer';

  @override
  void initState() {
    super.initState();
    deviceIdController = TextEditingController(text: widget.panelData.pnlAccNo);
    siteNameController = TextEditingController(text: widget.panelData.siteName);
    siteAddressController = TextEditingController(
      text: widget.panelData.siteAddress,
    );
    imeiController = TextEditingController(text: widget.panelData.panelImei);
    panelSimController = TextEditingController(
      text: widget.panelData.panelSimNumber,
    );
    adminSimController = TextEditingController(
      text: widget.panelData.adminMobileNumber,
    );

    _loadUserRole();
  }

  void _loadUserRole() async {
    final user = await SharedPreferenceHelper.getUserData();
    if (user != null && mounted) {
      setState(() {
        _userRole = user.role;
      });
    }
  }

  @override
  void dispose() {
    deviceIdController.dispose();
    siteNameController.dispose();
    siteAddressController.dispose();
    imeiController.dispose();
    panelSimController.dispose();
    adminSimController.dispose();
    super.dispose();
  }

  void _showToast({
    required String message,
    required ToastificationType type,
    String? title,
  }) {
    if (!mounted) return;

    // Resolve correct title text based on type
    String resolvedTitle = title ?? 'Error';
    if (title == null) {
      if (type == ToastificationType.success) {
        resolvedTitle = 'Success';
      } else if (type == ToastificationType.warning) {
        resolvedTitle = 'Warning';
      } else if (type == ToastificationType.info) {
        resolvedTitle = 'Info';
      }
    }

    ToastHelper.show(context, message, type: type, title: resolvedTitle);
  }

  bool _validateFields() {
    final siteName = siteNameController.text.trim();
    final siteAddress = siteAddressController.text.trim();
    final simNumber = panelSimController.text.trim();
    final adminSimNumber = adminSimController.text.trim();
    final imei = imeiController.text.trim();
    final panelsState = ref.read(panelsProvider);

    // 1. Site Name Validation
    if (siteName.isEmpty) {
      _showToast(
        message: "Site Name cannot be empty",
        type: ToastificationType.error,
      );
      return false;
    }
    if (siteName.length > 15) {
      _showToast(
        message: "Site Name cannot exceed 15 characters",
        type: ToastificationType.error,
      );
      return false;
    }
    final siteNames = panelsState.siteNames;
    if (siteName != widget.panelData.siteName && siteNames.contains(siteName)) {
      _showToast(
        message: 'Site name "$siteName" already exists',
        type: ToastificationType.error,
      );
      return false;
    }

    final addressErr = siteAddressError(siteAddress);
    if (addressErr != null) {
      _showToast(
        message: addressErr,
        type: ToastificationType.error,
      );
      return false;
    }

    // 2. SIM Number Validation
    if (simNumber.isEmpty) {
      _showToast(
        message: "Device SIM Number cannot be empty",
        type: ToastificationType.error,
      );
      return false;
    }
    if ((simNumber.length != 10 && simNumber.length != 13) ||
        int.tryParse(simNumber) == null) {
      _showToast(
        message: "Device SIM Number must be either 10 or 13 digits",
        type: ToastificationType.error,
      );
      return false;
    }
    final panelSimNumbers = panelsState.panelSimNumbers;
    final formattedSim = simNumber.length == 13 && simNumber.startsWith('+91')
        ? simNumber.substring(3)
        : simNumber;
    final currentFormattedSim =
        widget.panelData.panelSimNumber.length == 13 &&
            widget.panelData.panelSimNumber.startsWith('+91')
        ? widget.panelData.panelSimNumber.substring(3)
        : widget.panelData.panelSimNumber;
    if (formattedSim != currentFormattedSim &&
        (panelSimNumbers.contains(formattedSim) ||
            panelSimNumbers.contains(simNumber))) {
      _showToast(
        message: 'Device SIM number "$simNumber" already exists',
        type: ToastificationType.error,
      );
      return false;
    }

    // 3. Admin SIM Number Validation
    if (adminSimNumber.isEmpty) {
      _showToast(
        message: "Admin SIM Number cannot be empty",
        type: ToastificationType.error,
      );
      return false;
    }
    if (adminSimNumber.length != 10 || int.tryParse(adminSimNumber) == null) {
      _showToast(
        message: "Admin SIM Number must be exactly 10 digits",
        type: ToastificationType.error,
      );
      return false;
    }

    // 4. Admin vs Device SIM conflict
    if (adminSimNumber == simNumber) {
      _showToast(
        message: "Admin SIM Number and Device SIM Number must be different",
        type: ToastificationType.error,
      );
      return false;
    }

    if (imei.isEmpty) {
      _showToast(
        message: "IMEI number cannot be empty",
        type: ToastificationType.error,
      );
      return false;
    }

    if (imei.length < 15) {
      _showToast(
        message: "IMEI number must be at least 15 digits",
        type: ToastificationType.error,
      );
      return false;
    }

    // 5. Check if any changes were made (the button is off without one;
    // this is a second guard).
    if (!_hasChanges) {
      _showToast(
        message: "No changes made to update",
        type: ToastificationType.warning,
      );
      return false;
    }

    return true;
  }

  List<TextEditingController> get _editable => [
    siteNameController,
    siteAddressController,
    imeiController,
    panelSimController,
    adminSimController,
  ];

  /// True when a field differs from what is saved, so UPDATE DEVICE has
  /// something to send.
  bool get _hasChanges {
    final p = widget.panelData;
    return siteNameController.text.trim() != p.siteName.trim() ||
        siteAddressController.text.trim() != p.siteAddress.trim() ||
        imeiController.text.trim() != p.panelImei.trim() ||
        panelSimController.text.trim() != p.panelSimNumber.trim() ||
        adminSimController.text.trim() != p.adminMobileNumber.trim();
  }

  Future<void> _savePanel() async {
    if (!_validateFields()) return;

    final newAdmin = adminSimController.text.trim();
    final adminChanged = newAdmin != widget.panelData.adminMobileNumber.trim();

    // The admin number lives on the panel too (it's the number the panel
    // actually alerts). Panel first: if the panel doesn't confirm the new
    // number, nothing is saved — not even the other fields — so the panel
    // and the server can't drift apart.
    if (adminChanged) {
      ProgressDialog.show(
        context,
        message: "Updating admin number on device...",
      );
      final result = await AdminNumberSync.connectAndWriteToPanel(
        imei: widget.panelData.panelImei.trim(),
        passcode: widget.panelData.pass,
        adminNumber: newAdmin,
      );
      if (!mounted) return;
      await ProgressDialog.dismiss(context);
      if (!mounted) return;

      if (!result.isSuccess) {
        _showToast(
          title: "Admin number not changed",
          message:
              "${result.failureReason}. Make sure the device is online "
              "and try again. No changes were saved.",
          type: ToastificationType.error,
        );
        return;
      }
      AdminNumberSync.markSyncedToServer(widget.panelData, newAdmin);
    }

    ProgressDialog.show(context);

    ref
        .read(panelsProvider.notifier)
        .updatePanelDataList(
          userId: widget.panelData.usrId,
          panelId: widget.panelData.pnlId,
          keys: const [
            'site_name',
            'site_address',
            'panel_imei',
            'panel_sim_number',
            'admin_mobile_number',
          ],
          values: [
            siteNameController.text.trim(),
            siteAddressController.text.trim(),
            imeiController.text.trim(),
            panelSimController.text.trim(),
            adminSimController.text.trim(),
          ],
        );
  }

  PanelData _buildUpdatedPanel() {
    return widget.panelData.copyWith(
      siteName: siteNameController.text.trim(),
      siteAddress: siteAddressController.text.trim(),
      panelImei: imeiController.text.trim(),
      panelSimNumber: panelSimController.text.trim(),
      adminMobileNumber: adminSimController.text.trim(),
    );
  }

  Future<void> _deletePanel() async {
    final firstConfirm = await showConfirmationDialog(
      context: context,
      message: UserData.isFactoryWorkerRole(_userRole)
          ? 'Are you sure you want to release this device to market?'
          : 'Are you sure you want to delete this device?',
    );
    if (firstConfirm != true || !mounted) return;

    final secondConfirm = await showConfirmationDialog(
      context: context,
      message: UserData.isFactoryWorkerRole(_userRole)
          ? 'After releasing the Device, you will no longer have access to it.\nSure?'
          : 'After deleting the Device, you will not configure the device.\nSure?',
    );
    if (secondConfirm != true) return;

    final loggedInUserId = await SharedPreferenceHelper.getUserId();
    if (!mounted) return;
    if (loggedInUserId == null) {
      _showToast(
        message: "Failed to retrieve User ID",
        type: ToastificationType.error,
      );
      return;
    }

    ProgressDialog.show(context);
    ref
        .read(panelsProvider.notifier)
        .deletePanel(
          userId: loggedInUserId.toString(),
          panelId: widget.panelData.pnlId,
        );
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = widget.panelData.shareStatus.toLowerCase() == 'accepted';

    ref.listen<PanelsState>(panelsProvider, (prev, next) async {
      if (next.eventSeq == prev?.eventSeq) return;
      if (next.event == PanelEvent.updateSuccess) {
        ProgressDialog.dismiss(context);
        final updatedPanel = _buildUpdatedPanel();
        _showToast(
          message: "Device updated successfully",
          type: ToastificationType.success,
        );
        Navigator.pop(context, updatedPanel);
      } else if (next.event == PanelEvent.updateFailure) {
        ProgressDialog.dismiss(context);
        _showToast(
          message: "Failed to update device",
          type: ToastificationType.error,
        );
      } else if (next.event == PanelEvent.deleteSuccess) {
        ProgressDialog.dismiss(context);
        await showInfoDialog(
          context: context,
          message: "The Device has been reset.",
        );
        // Back to Home, which reloads the list itself.
        if (context.mounted) Navigator.of(context).pop(true);
      } else if (next.event == PanelEvent.deleteFailure) {
        ProgressDialog.dismiss(context);
        _showToast(
          message: 'Delete Device failed: ${next.eventMessage}',
          type: ToastificationType.error,
        );
      }
    });

    return Scaffold(
      appBar: CustomAppBar(
        pageName: 'Device Details',
        isFilter: false,
        onBack: () {
          Navigator.pop(context);
        },
      ),
      backgroundColor: context.tokens.page,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header description block
            Text(
              "Update Device Details",
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 18.sp,
                fontWeight: FontWeight.w900,
                color: context.tokens.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Modify the connection details below.",
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
                color: context.tokens.muted,
              ),
            ),
            const SizedBox(height: 20),

            // Category dropdown representation
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: context.tokens.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.tokens.border, width: 1.2),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.panelData.panelName.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w900,
                      color: context.tokens.muted,
                    ),
                  ),
                  Icon(
                    Icons.lock_outline,
                    color: context.tokens.muted,
                    size: 16,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // IDENTIFICATION Section
            Text(
              "IDENTIFICATION",
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.sp,
                fontWeight: FontWeight.w800,
                color: context.tokens.muted,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 12),

            // Device ID Field (Read-only)
            if (widget.panelData.pnlAccNo.trim().isNotEmpty) ...[
              _buildTextField(
                label: "Device ID",
                controller: deviceIdController,
                icon: Icons.fingerprint,
                readOnly: true,
              ),
              const SizedBox(height: 16),
            ],

            // Site Name Field
            _buildTextField(
              label: "Site Name",
              controller: siteNameController,
              icon: Icons.location_on_outlined,
              maxLength: 15,
              readOnly: isGuest,
            ),
            const SizedBox(height: 16),

            // Site Address Field
            _buildTextField(
              label: "Site Address",
              controller: siteAddressController,
              icon: Icons.business_outlined,
              maxLength: kSiteAddressMaxLength,
              readOnly: isGuest,
            ),
            Padding(
              key: const ValueKey('section-divider-DEVICE CONFIGURATION'),
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Divider(height: 1, color: context.tokens.border),
            ),

            // DEVICE CONFIGURATION Section
            Text(
              "DEVICE CONFIGURATION",
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.sp,
                fontWeight: FontWeight.w800,
                color: context.tokens.muted,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 12),

            // IMEI Number Field
            _buildTextField(
              label: "IMEI number",
              controller: imeiController,
              icon: Icons.tag,
              readOnly: true,
            ),
            const SizedBox(height: 16),

            // Device SIM Number Field
            _buildTextField(
              label: "Device SIM Number",
              controller: panelSimController,
              icon: Icons.sim_card_outlined,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 13,
              readOnly: isGuest,
            ),
            const SizedBox(height: 16),

            _buildTextField(
              label: "Admin SIM Number",
              controller: adminSimController,
              icon: Icons.sim_card_outlined,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              readOnly: isGuest,
            ),
            const SizedBox(height: 28),

            // Actions Block
            if (!isGuest) ...[
              // Enabled only after a field is changed.
              ListenableBuilder(
                listenable: Listenable.merge(_editable),
                builder: (context, _) => AppButton.primary(
                  key: const ValueKey('update-device'),
                  label: 'UPDATE DEVICE',
                  onPressed: _hasChanges ? _savePanel : null,
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tokens.surface,
                  foregroundColor: UserData.isFactoryWorkerRole(_userRole)
                      ? context.tokens.ink
                      : context.tokens.danger,
                  elevation: 0,
                  side: BorderSide(
                    color: UserData.isFactoryWorkerRole(_userRole)
                        ? context.tokens.ink
                        : context.tokens.danger,
                    width: 1.0,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _deletePanel,
                icon: Icon(
                  UserData.isFactoryWorkerRole(_userRole)
                      ? Icons.send
                      : Icons.delete,
                  size: 18,
                ),
                label: Text(
                  UserData.isFactoryWorkerRole(_userRole)
                      ? "RELEASE TO MARKET"
                      : "DELETE DEVICE",
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w800,
                    fontSize: 14.sp,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool readOnly = false,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      style: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 14.sp,
        fontWeight: FontWeight.w600,
        color: readOnly ? context.tokens.muted : context.tokens.ink,
      ),
      decoration: InputDecoration(
        labelText: label,
        counterText: "",
        filled: true,
        fillColor: readOnly
            ? context.tokens.surfaceMuted
            : context.tokens.surface,
        labelStyle: TextStyle(
          color: context.tokens.muted,
          fontFamily: 'Montserrat',
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Icon(icon, color: context.tokens.muted, size: 20),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: context.tokens.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: context.tokens.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: readOnly ? context.tokens.border : context.tokens.ink,
            width: readOnly ? 1 : 1.5,
          ),
        ),
      ),
    );
  }
}
