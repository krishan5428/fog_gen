import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/core/utils/ip_checker.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../../core/data/pojo/panel_data.dart';
import '../../bottom_sheet_dialog/change_address.dart';
import '../../bottom_sheet_dialog/change_admin_mobile_number.dart';
import '../../dialog/ok_dialog.dart';
import '../../widgets/app_bar.dart';
import 'panel_details_view_model.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

/// IP panel (MG4I, older FogShield) details, laid out like the G4 details
/// page (mqtt_panel_details.dart). Site name, SIM and IP fields are edited
/// in place and saved with UPDATE DEVICE (same keys as the old EDIT screen).
/// Site address and admin number are also written to the panel, so they
/// keep their own flows (edit buttons → SMS / IP), as before.
class PanelDetailsScreen extends ConsumerStatefulWidget {
  final PanelData panelData;

  const PanelDetailsScreen({super.key, required this.panelData});

  @override
  ConsumerState<PanelDetailsScreen> createState() => _PanelDetailsScreenState();
}

class _PanelDetailsScreenState extends ConsumerState<PanelDetailsScreen> {
  final deviceIdController = TextEditingController();
  final siteNameController = TextEditingController();
  final siteAddressController = TextEditingController();
  final panelSimController = TextEditingController();
  final adminSimController = TextEditingController();
  final ipController = TextEditingController();
  final portController = TextEditingController();
  final staticIpController = TextEditingController();
  final staticPortController = TextEditingController();
  final passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fill(widget.panelData);
  }

  void _fill(PanelData p) {
    deviceIdController.text = p.pnlAccNo;
    siteNameController.text = p.siteName;
    siteAddressController.text = p.siteAddress;
    panelSimController.text = p.panelSimNumber;
    adminSimController.text = p.adminMobileNumber;
    ipController.text = p.ipAdd;
    portController.text = p.portNo;
    staticIpController.text = p.staticIp;
    staticPortController.text = p.staticPort;
    passwordController.text = p.pass;
  }

  @override
  void dispose() {
    for (final c in [
      deviceIdController,
      siteNameController,
      siteAddressController,
      panelSimController,
      adminSimController,
      ipController,
      portController,
      staticIpController,
      staticPortController,
      passwordController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // Same rules as the old EDIT screen (edit_panel.dart).
  bool _validate(PanelData panel) {
    final siteName = siteNameController.text.trim();
    final simNumber = panelSimController.text.trim();
    final panelsState = ref.read(panelsProvider);
    final siteNames = panelsState.siteNames;
    final simNumbers = panelsState.panelSimNumbers;

    String? error;
    if (siteName.isEmpty) {
      error = "Site Name cannot be empty";
    } else if (siteNames.contains(siteName) && siteName != panel.siteName) {
      error = 'Site name "$siteName" already exists.';
    } else if (simNumbers.contains(simNumber) &&
        simNumber != panel.panelSimNumber) {
      error = 'Panel sim number "$simNumber" already exists.';
    } else if (!panel.isIpPanel && simNumber.isEmpty) {
      error = "Panel SIM Number cannot be empty";
    } else if (!panel.isIpPanel &&
        ((simNumber.length != 10 && simNumber.length != 13) ||
            int.tryParse(simNumber) == null)) {
      error = "Panel SIM Number must be 10 or 13 digits";
    } else if (panel.isIpPanel) {
      final port = portController.text.trim();
      final staticIp = staticIpController.text.trim();
      final staticPort = staticPortController.text.trim();
      final password = passwordController.text.trim();
      if (!isValidIpv4(ipController.text.trim())) {
        error = "Enter a valid IP Address (e.g., 192.168.1.1)";
      } else if (!isValidPort(port)) {
        error = "Enter a valid Port Number";
      } else if (staticIp.isNotEmpty && !isValidIpv4(staticIp)) {
        error = "Enter a valid Static IP Address";
      } else if (staticPort.isNotEmpty && !isValidPort(staticPort)) {
        error = "Enter a valid Static Port Number";
      } else if (password.length != 4 || int.tryParse(password) == null) {
        error = "Password must be 4 digits";
      }
    }
    if (error != null) {
      ToastHelper.show(context, error);
      return false;
    }
    return true;
  }

  /// The fields UPDATE DEVICE sends (address and admin number are saved by
  /// their own sheets).
  List<TextEditingController> get _saved => [
    siteNameController,
    panelSimController,
    ipController,
    portController,
    staticIpController,
    staticPortController,
    passwordController,
  ];

  /// True when a field differs from the saved panel.
  bool _hasChanges(PanelData p) =>
      siteNameController.text.trim() != p.siteName.trim() ||
      panelSimController.text.trim() != p.panelSimNumber.trim() ||
      ipController.text.trim() != p.ipAdd.trim() ||
      portController.text.trim() != p.portNo.trim() ||
      staticIpController.text.trim() != p.staticIp.trim() ||
      staticPortController.text.trim() != p.staticPort.trim() ||
      passwordController.text.trim() != p.pass.trim();

  void _savePanel(PanelData panel) {
    if (!_validate(panel)) return;
    ref
        .read(panelsProvider.notifier)
        .updatePanelDataList(
          userId: panel.usrId,
          panelId: panel.pnlId,
          keys: const [
            'site_name',
            'panel_sim_number',
            'ip_add',
            'port_no',
            'static_ip',
            'static_port',
            'pass',
          ],
          values: [
            siteNameController.text.trim(),
            panelSimController.text.trim(),
            ipController.text.trim(),
            portController.text.trim(),
            staticIpController.text.trim(),
            staticPortController.text.trim(),
            passwordController.text.trim(),
          ],
        );
  }

  Future<void> _changeAddress(
    PanelDetailsState state,
    PanelDetailsNotifier notifier,
  ) async {
    final updated = await showChangeAddressBottomSheet(
      context,
      state.panelData,
    );
    if (updated != null && mounted) {
      notifier.updatePanelData(updated);
      siteAddressController.text = updated.siteAddress;
    }
  }

  Future<void> _changeAdmin(
    PanelDetailsState state,
    PanelDetailsNotifier notifier,
  ) async {
    final updated = await showAdminMobileNumberChangeBottomSheet(
      context,
      state.panelData,
    );
    if (updated != null && mounted) {
      notifier.updatePanelData(updated);
      adminSimController.text = updated.adminMobileNumber;
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailsState = ref.watch(panelDetailsProvider(widget.panelData));
    final detailsNotifier = ref.read(
      panelDetailsProvider(widget.panelData).notifier,
    );
    final panel = detailsState.panelData;

    ref.listen<PanelsState>(panelsProvider, (prev, next) async {
      if (next.eventSeq == prev?.eventSeq) return;
      if (next.event == PanelEvent.deleteSuccess) {
        await showInfoDialog(
          context: context,
          message: "The device has been removed.",
        );
        // Back to Home, which reloads the list itself.
        if (context.mounted) Navigator.of(context).pop(true);
      } else if (next.event == PanelEvent.deleteFailure) {
        ToastHelper.show(context, 'Delete Device failed: ${next.eventMessage}');
      } else if (next.event == PanelEvent.updateSuccess &&
          next.updatedPanel != null &&
          next.updatedPanel!.pnlId == panel.pnlId) {
        detailsNotifier.updatePanelData(next.updatedPanel!);
        _fill(next.updatedPanel!);
        ToastHelper.show(context, 'Device updated successfully');
      } else if (next.event == PanelEvent.updateFailure) {
        ToastHelper.show(
          context,
          'Failed to update device: ${next.eventMessage}',
        );
      }
    });

    return Scaffold(
      appBar: CustomAppBar(
        pageName: 'Device Details',
        isFilter: false,
        onBack: () => Navigator.pop(context),
      ),
      backgroundColor: context.tokens.page,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            _modelBox(panel.panelName),
            const SizedBox(height: 24),

            _sectionTitle("IDENTIFICATION"),
            const SizedBox(height: 12),
            if (panel.pnlAccNo.trim().isNotEmpty) ...[
              _buildTextField(
                label: "Device ID",
                controller: deviceIdController,
                icon: Icons.fingerprint,
                readOnly: true,
              ),
              const SizedBox(height: 16),
            ],
            _buildTextField(
              label: "Site Name",
              controller: siteNameController,
              icon: Icons.location_on_outlined,
              maxLength: 15,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: "Site Address",
              controller: siteAddressController,
              icon: Icons.business_outlined,
              readOnly: true,
              editKey: const ValueKey('edit-address'),
              onEdit: () => _changeAddress(detailsState, detailsNotifier),
            ),
            _sectionBreak("DEVICE CONFIGURATION"),
            _sectionTitle("DEVICE CONFIGURATION"),
            const SizedBox(height: 12),
            _buildTextField(
              label: "Device SIM Number",
              controller: panelSimController,
              icon: Icons.sim_card_outlined,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 13,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: "Admin SIM Number",
              controller: adminSimController,
              icon: Icons.sim_card_outlined,
              readOnly: true,
              editKey: const ValueKey('edit-admin'),
              onEdit: () => _changeAdmin(detailsState, detailsNotifier),
            ),
            _sectionBreak("IP CONNECTION"),
            _sectionTitle("IP CONNECTION"),
            const SizedBox(height: 12),
            _buildTextField(
              label: "IP Address",
              controller: ipController,
              icon: Icons.lan_outlined,
              keyboardType: TextInputType.number,
              inputFormatters: [IpInputFormatter()],
              maxLength: 15,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: "Port Number",
              controller: portController,
              icon: Icons.settings_ethernet,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 5,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: "Static IP Address",
              controller: staticIpController,
              icon: Icons.public,
              keyboardType: TextInputType.number,
              inputFormatters: [IpInputFormatter()],
              maxLength: 15,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: "Static Port Number",
              controller: staticPortController,
              icon: Icons.settings_ethernet,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 5,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: "Password",
              controller: passwordController,
              icon: Icons.lock_outline,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 4,
            ),
            const SizedBox(height: 28),

            // Enabled only after a field is changed.
            ListenableBuilder(
              listenable: Listenable.merge(_saved),
              builder: (context, _) => AppButton.primary(
                key: const ValueKey('update-device'),
                label: 'UPDATE DEVICE',
                onPressed: _hasChanges(panel) ? () => _savePanel(panel) : null,
              ),
            ),
            const SizedBox(height: 12),
            _outlinedButton(
              text: "DELETE DEVICE",
              icon: Icons.delete,
              color: context.tokens.danger,
              onPressed: () => detailsNotifier.initiateDeletePanel(context),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _modelBox(String panelName) {
    return Container(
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
          Flexible(
            child: Text(
              panelName.toUpperCase(),
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                fontWeight: FontWeight.w900,
                color: context.tokens.muted,
              ),
            ),
          ),
          Icon(Icons.lock_outline, color: context.tokens.muted, size: 16),
        ],
      ),
    );
  }

  /// A thin line between two form sections.
  Widget _sectionBreak(String next) => Padding(
    key: ValueKey('section-divider-$next'),
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Divider(height: 1, color: context.tokens.border),
  );

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 11.sp,
        fontWeight: FontWeight.w800,
        color: context.tokens.muted,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _outlinedButton({
    required String text,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: context.tokens.surface,
          foregroundColor: color,
          elevation: 0,
          side: BorderSide(color: color, width: 1.0),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(
          text,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w800,
            fontSize: 14.sp,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  // Same field style as the G4 details page; [onEdit] adds an edit button
  // for values that are changed through the panel.
  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool readOnly = false,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    Key? editKey,
    VoidCallback? onEdit,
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
        color: readOnly && onEdit == null
            ? context.tokens.muted
            : context.tokens.ink,
      ),
      decoration: InputDecoration(
        labelText: label,
        counterText: "",
        filled: true,
        fillColor: readOnly && onEdit == null
            ? context.tokens.surfaceMuted
            : context.tokens.surface,
        labelStyle: TextStyle(
          color: context.tokens.muted,
          fontFamily: 'Montserrat',
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Icon(icon, color: context.tokens.muted, size: 20),
        suffixIcon: onEdit == null
            ? null
            : IconButton(
                key: editKey,
                icon: const Icon(Icons.edit_outlined, size: 20),
                color: context.tokens.ink,
                tooltip: 'Change $label',
                onPressed: onEdit,
              ),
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
