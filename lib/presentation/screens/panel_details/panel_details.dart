import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../../constants/app_colors.dart';
import '../../../core/data/pojo/panel_data.dart';
import '../../../utils/navigation.dart';
import '../../../utils/snackbar_helper.dart';
import '../../bottom_sheet_dialog/change_address.dart';
import '../../bottom_sheet_dialog/change_admin_mobile_number.dart';
import '../../cubit/mappings/panel_sim_number_cubit.dart';
import '../../cubit/mappings/site_cubit.dart';
import '../../cubit/panel/panel_cubit.dart';
import '../../dialog/ok_dialog.dart';
import '../../widgets/app_bar.dart';
import '../../widgets/custom_button.dart';
import '../more_settings/more_settings.dart';
import '../panel_list/panel_list.dart';
import 'panel_details_view_model.dart';

/// IP panel (MG4I, older FogShield) details, laid out like the G4 details
/// page (mqtt_panel_details.dart). Site name, SIM and IP fields are edited
/// in place and saved with UPDATE DEVICE (same keys as the old EDIT screen).
/// Site address and admin number are also written to the panel, so they
/// keep their own flows (edit buttons → SMS / IP), as before.
class PanelDetailsScreen extends StatelessWidget {
  final PanelData panelData;

  const PanelDetailsScreen({super.key, required this.panelData});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PanelDetailsViewModel(panelData: panelData),
      child: const PanelDetailsContent(),
    );
  }
}

class PanelDetailsContent extends StatefulWidget {
  const PanelDetailsContent({super.key});

  @override
  State<PanelDetailsContent> createState() => _PanelDetailsContentState();
}

class _PanelDetailsContentState extends State<PanelDetailsContent> {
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
    _fill(context.read<PanelDetailsViewModel>().panelData);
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
    final siteNames = context.read<SiteCubit>().state;
    final simNumbers = context.read<PanelSimNumberCubit>().state;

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
    } else if (panel.isIpPanel) {
      final ipRegex = RegExp(r'^(\d{1,3}\.){3}\d{1,3}$');
      final port = portController.text.trim();
      final staticIp = staticIpController.text.trim();
      final staticPort = staticPortController.text.trim();
      final password = passwordController.text.trim();
      if (!ipRegex.hasMatch(ipController.text.trim())) {
        error = "Enter a valid IP Address (e.g., 192.168.1.1)";
      } else if ((int.tryParse(port) ?? 0) <= 0) {
        error = "Enter a valid Port Number";
      } else if (staticIp.isNotEmpty && !ipRegex.hasMatch(staticIp)) {
        error = "Enter a valid Static IP Address";
      } else if (staticPort.isNotEmpty &&
          (int.tryParse(staticPort) ?? 0) <= 0) {
        error = "Enter a valid Static Port Number";
      } else if (password.length != 4 || int.tryParse(password) == null) {
        error = "Password must be 4 digits";
      }
    }
    if (error != null) {
      SnackBarHelper.showSnackBar(context, error);
      return false;
    }
    return true;
  }

  void _savePanel(PanelData panel) {
    if (!_validate(panel)) return;
    context.read<PanelCubit>().updatePanelDataList(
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

  Future<void> _changeAddress(PanelDetailsViewModel vm) async {
    final updated = await showChangeAddressBottomSheet(context, vm.panelData);
    if (updated != null && mounted) {
      vm.updatePanelData(updated);
      siteAddressController.text = updated.siteAddress;
    }
  }

  Future<void> _changeAdmin(PanelDetailsViewModel vm) async {
    final updated = await showAdminMobileNumberChangeBottomSheet(
      context,
      vm.panelData,
    );
    if (updated != null && mounted) {
      vm.updatePanelData(updated);
      adminSimController.text = updated.adminMobileNumber;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PanelDetailsViewModel>();
    final panel = vm.panelData;

    return BlocListener<PanelCubit, PanelState>(
      listener: (context, state) async {
        if (state is DeletePanelsSuccess) {
          await showInfoDialog(
            context: context,
            message: "The device has been removed.",
            onOk: () {
              CustomNavigation.instance.pushReplace(
                context: context,
                screen: const PanelListPage(),
              );
            },
          );
        } else if (state is DeletePanelsFailure) {
          SnackBarHelper.showSnackBar(
            context,
            'Delete Device failed: ${state.message}',
          );
        } else if (state is UpdatePanelsSuccess &&
            state.panelData.pnlId == panel.pnlId) {
          vm.updatePanelData(state.panelData);
          _fill(state.panelData);
          SnackBarHelper.showSnackBar(context, 'Device updated successfully');
        } else if (state is UpdatePanelsFailure) {
          SnackBarHelper.showSnackBar(
            context,
            'Failed to update device: ${state.message}',
          );
        }
      },
      child: Scaffold(
        appBar: CustomAppBar(
          pageName: 'Device Details',
          isFilter: false,
          isDash: false,
          onBack: () => CustomNavigation.instance.pop(context),
        ),
        backgroundColor: const Color(0xFFF5F6F8),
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
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Modify the connection details below.",
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey,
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
                onEdit: () => _changeAddress(vm),
              ),
              const SizedBox(height: 24),

              _sectionTitle("DEVICE CONFIGURATION"),
              const SizedBox(height: 12),
              _buildTextField(
                label: "Device SIM Number",
                controller: panelSimController,
                icon: Icons.sim_card_outlined,
                keyboardType: TextInputType.phone,
                maxLength: 13,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: "Admin SIM Number",
                controller: adminSimController,
                icon: Icons.sim_card_outlined,
                readOnly: true,
                editKey: const ValueKey('edit-admin'),
                onEdit: () => _changeAdmin(vm),
              ),
              const SizedBox(height: 24),

              _sectionTitle("IP CONNECTION"),
              const SizedBox(height: 12),
              _buildTextField(
                label: "IP Address",
                controller: ipController,
                icon: Icons.lan_outlined,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: "Port Number",
                controller: portController,
                icon: Icons.settings_ethernet,
                keyboardType: TextInputType.number,
                maxLength: 5,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: "Static IP Address",
                controller: staticIpController,
                icon: Icons.public,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: "Static Port Number",
                controller: staticPortController,
                icon: Icons.settings_ethernet,
                keyboardType: TextInputType.number,
                maxLength: 5,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: "Password",
                controller: passwordController,
                icon: Icons.lock_outline,
                keyboardType: TextInputType.number,
                maxLength: 4,
              ),
              const SizedBox(height: 28),

              CustomButton(
                buttonText: 'UPDATE DEVICE',
                onPressed: () => _savePanel(panel),
                borderRadius: 12,
                backgroundColor: const Color(0xFF232323),
                foregroundColor: Colors.white,
              ),
              const SizedBox(height: 12),
              _outlinedButton(
                text: "MORE SETTINGS",
                icon: Icons.tune,
                color: const Color(0xFF232323),
                onPressed: () => CustomNavigation.instance.push(
                  context: context,
                  screen: MoreSettingsScreen(panelData: panel),
                ),
              ),
              const SizedBox(height: 12),
              _outlinedButton(
                text: "DELETE DEVICE",
                icon: Icons.delete,
                color: Colors.red,
                onPressed: () => vm.initiateDeletePanel(context),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modelBox(String panelName) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F1F3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300, width: 1.2),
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
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Icon(Icons.lock_outline, color: Colors.grey.shade400, size: 16),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 11.sp,
        fontWeight: FontWeight.w800,
        color: Colors.black54,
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
          backgroundColor: Colors.white,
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
    int? maxLength,
    Key? editKey,
    VoidCallback? onEdit,
  }) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: keyboardType,
      maxLength: maxLength,
      style: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 14.sp,
        fontWeight: FontWeight.w600,
        color: readOnly && onEdit == null
            ? Colors.grey.shade600
            : Colors.black87,
      ),
      decoration: InputDecoration(
        labelText: label,
        counterText: "",
        filled: true,
        fillColor: readOnly && onEdit == null
            ? const Color(0xFFF0F1F3)
            : Colors.white,
        labelStyle: TextStyle(
          color: readOnly ? Colors.grey.shade400 : Colors.grey,
          fontFamily: 'Montserrat',
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Icon(
          icon,
          color: readOnly ? Colors.grey.shade400 : Colors.grey.shade600,
          size: 20,
        ),
        suffixIcon: onEdit == null
            ? null
            : IconButton(
                key: editKey,
                icon: const Icon(Icons.edit_outlined, size: 20),
                color: AppColors.colorPrimary,
                tooltip: 'Change $label',
                onPressed: onEdit,
              ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: readOnly ? Colors.grey.shade300 : AppColors.colorPrimary,
            width: readOnly ? 1 : 1.5,
          ),
        ),
      ),
    );
  }
}
