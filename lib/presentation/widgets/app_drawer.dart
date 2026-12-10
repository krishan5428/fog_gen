import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fog_gen_new/presentation/cubit/panel/panel_cubit.dart';
import 'package:fog_gen_new/constants/app_colors.dart';
import 'package:fog_gen_new/constants/urls.dart';
import 'package:fog_gen_new/presentation/dialog/url_dialog.dart';
import 'package:flutter/material.dart';
import 'package:fog_gen_new/presentation/dialog/progress.dart';
import 'package:fog_gen_new/presentation/screens/about_us.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/screens/vendor_profile.dart';
import 'package:fog_gen_new/utils/app_info.dart';
import 'package:fog_gen_new/utils/navigation.dart';

import '../../core/repo/user_repo.dart';
import '../../utils/auth_helper.dart';
import '../dialog/panel_type.dart';
import '../screens/login.dart';

class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AddDrawerState();
}

class _AddDrawerState extends State<AppDrawer> {
  String _version = '';
  String _name = '';
  String _mobile = '';

  // Design N (minimal): greys + one brand accent.
  static const _ink = Color(0xFF17171A);
  static const _muted = Color(0xFF6B7280);
  static const _hairline = Color(0xFFECECEC);
  static const _soft = Color(0xFFF2F2F3);

  @override
  void initState() {
    super.initState();
    _version = AppInfo.instance.version;
    _loadUser();
  }

  Future<void> _loadUser() async {
    final user = await SharedPreferenceHelper.getUserData();
    if (!mounted || user == null) return;
    setState(() {
      _name = user.name;
      _mobile = user.mobile;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      // The dark header runs up under the status bar.
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Signed-in user on a dark block, so it stands apart from the
            // white menu below: name, mobile, brand underline.
            Container(
              key: const ValueKey('drawer-header'),
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.paddingOf(context).top + 24,
                24,
                22,
              ),
              decoration: const BoxDecoration(color: _ink),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _name.isEmpty ? 'FogShield' : _name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  if (_mobile.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      _mobile,
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xB3FFFFFF),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    width: 22,
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppColors.brandRed,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _section('Panels', first: true),
                  _item(
                    'Home',
                    selected: true,
                    onTap: () => CustomNavigation.instance.pop(context),
                  ),
                  _item(
                    'Add panel',
                    onTap: () {
                      showDialog(
                        barrierDismissible: false,
                        context: context,
                        builder: (BuildContext context) {
                          return const PanelTypeDialog();
                        },
                      );
                    },
                  ),
                  _section('Account'),
                  _item(
                    'Profile',
                    onTap: () => CustomNavigation.instance.popAndPush(
                      context: context,
                      screen: ProfilePage(),
                    ),
                  ),
                  _item(
                    'Vendor details',
                    onTap: () => CustomNavigation.instance.popAndPush(
                      context: context,
                      screen: VendorProfilePage(),
                    ),
                  ),
                  _section('Support'),
                  _item(
                    'Technical support',
                    onTap: () => CustomNavigation.instance.popAndPush(
                      context: context,
                      screen: AboutUsPage(),
                    ),
                  ),
                  _item(
                    'Contact us',
                    onTap: () =>
                        showUrlDialog(context, contactUsUrl, "Contact Us"),
                  ),
                  _item(
                    'Enquiry',
                    onTap: () =>
                        showUrlDialog(context, contactUsUrl, "Enquiry"),
                  ),
                  _section('Company'),
                  _item(
                    'About us',
                    onTap: () => showUrlDialog(context, aboutUsUrl, "About Us"),
                  ),
                  _item(
                    'Official website',
                    onTap: () => showUrlDialog(
                      context,
                      contactUsUrl,
                      "Official Website",
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 24, 16),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _hairline)),
              ),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => _logout(context),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.brandRed,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      'Log out',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Version $_version',
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 12,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Section heading: brand red, bold and spaced, with a hairline above
  /// (not for the first), so it never reads like a menu entry.
  Widget _section(String title, {bool first = false}) {
    return Container(
      margin: EdgeInsets.only(top: first ? 4 : 12),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
      decoration: first
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: _hairline)),
            ),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.brandRed,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _item(
    String text, {
    required VoidCallback onTap,
    bool selected = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      child: Material(
        color: selected ? _soft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 46,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: _ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void _logout(BuildContext context) async {
  ProgressDialog.show(context, message: 'Logging you out!');
  final userRepo = context.read<UserRepo>();
  final panelCubit = context.read<PanelCubit>();
  final userId = await SharedPreferenceHelper.getUserId();
  final deviceToken = await SharedPreferenceHelper.getDeviceToken();
  await userRepo.logout(userId: userId?.toString(), deviceToken: deviceToken);
  panelCubit.resetState();
  await SharedPreferenceHelper.clearLoginState();

  if (!context.mounted) return;

  ProgressDialog.dismiss(context);

  CustomNavigation.instance.pushAndRemove(
    context: context,
    screen: LoginScreen(),
  );
}
