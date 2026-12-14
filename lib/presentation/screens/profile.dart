import 'package:flutter/material.dart';

import '../../utils/auth_helper.dart';
import '../../utils/navigation.dart';
import '../../utils/responsive.dart';
import '../bottom_sheet_dialog/change_email.dart';
import '../bottom_sheet_dialog/change_user_mobile_number.dart';
import '../bottom_sheet_dialog/change_user_name.dart';
import '../widgets/app_bar.dart';
import '../widgets/contact_item.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String? userId;
  String? name;
  String? phone;
  String? email;

  bool isLoading = true;
  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = await SharedPreferenceHelper.getUserData();

    setState(() {
      userId = user?.usrId.toString();
      name = user?.name ?? 'N/A';
      phone = user?.mobile ?? 'N/A';
      email = user?.email ?? 'N/A';
      isLoading = false;
    });
  }

  void _showMoreOptions() {
    final fontSize = Responsive.fontSize(context);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            'More Options',
            style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildOption(
                'Update Username',
                () => _openBottomSheet(
                  ChangeUserName(userId: userId!, formKey: 'name'),
                ),
              ),
              _buildOption(
                'Update Mobile Number',
                () => _openBottomSheet(
                  ChangeUserMobileBottomSheet(
                    userId: userId!,
                    formKey: 'mobile',
                  ),
                ),
              ),
              _buildOption(
                'Update Email',
                () => _openBottomSheet(
                  ChangeEmailAddressBottomSheet(
                    userId: userId!,
                    formKey: 'email',
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => CustomNavigation.instance.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppPalette.ink),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openBottomSheet(Widget bottomSheet) {
    CustomNavigation.instance.pop(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => bottomSheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.page,
      appBar: CustomAppBar(
        pageName: 'Profile',
        isFilter: false,
        isProfile: true,
        isDash: false,
        onMoreTaps: _showMoreOptions,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        buildContactItem(
                          context,
                          icon: Icons.person,
                          text: name ?? 'N/A',
                        ),
                        const Divider(),
                        buildContactItem(
                          context,
                          icon: Icons.phone,
                          text: phone ?? 'N/A',
                        ),
                        const Divider(),
                        buildContactItem(
                          context,
                          icon: Icons.email,
                          text: email ?? 'N/A',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildOption(String text, VoidCallback onTap) {
    final fontSize = Responsive.fontSize(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          alignment: Alignment.centerLeft,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: fontSize * 1.1,
            color: AppPalette.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
