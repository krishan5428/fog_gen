import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/constants/urls.dart';
import 'package:fog_gen_new/presentation/dialog/url_dialog.dart';
import 'package:fog_gen_new/presentation/screens/about_us.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/screens/settings/account_actions.dart';
import 'package:fog_gen_new/presentation/screens/settings/settings_screen.dart';
import 'package:fog_gen_new/presentation/screens/vendor_profile.dart';
import 'package:fog_gen_new/utils/app_info.dart';

import '../dialog/panel_type.dart';

class AppDrawer extends ConsumerStatefulWidget {
  const AppDrawer({super.key});

  @override
  ConsumerState<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends ConsumerState<AppDrawer> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    _version = AppInfo.instance.version;
    Future.microtask(() {
      if (!mounted) return;
      if (ref.read(authProvider).user == null) {
        ref.read(authProvider.notifier).loadCachedUser();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.user));
    final name = user?.name ?? '';
    final mobile = user?.mobile ?? '';

    return Drawer(
      backgroundColor: context.tokens.surface,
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
              // Stays dark in both themes, like the other hero headers.
              decoration: BoxDecoration(color: context.tokens.heroStart),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isEmpty ? 'FogShield' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  if (mobile.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      mobile,
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppPalette.onInkMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    width: 22,
                    height: 3,
                    decoration: BoxDecoration(
                      color: context.tokens.brand,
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
                    onTap: () => Navigator.pop(context),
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
                    onTap: () => Navigator.of(context)
                      ..pop()
                      ..push(
                        MaterialPageRoute(builder: (_) => const ProfilePage()),
                      ),
                  ),
                  _item(
                    'Vendor details',
                    onTap: () => Navigator.of(context)
                      ..pop()
                      ..push(
                        MaterialPageRoute(
                          builder: (_) => const VendorProfilePage(),
                        ),
                      ),
                  ),
                  _item(
                    'Settings',
                    onTap: () => Navigator.of(context)
                      ..pop()
                      ..push(
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                  ),
                  _section('Support'),
                  _item(
                    'Technical support',
                    onTap: () => Navigator.of(context)
                      ..pop()
                      ..push(MaterialPageRoute(builder: (_) => AboutUsPage())),
                  ),
                  _item(
                    'Contact us',
                    onTap: () =>
                        showUrlDialog(context, contactUsUrl, 'Contact Us'),
                  ),
                  _item(
                    'Enquiry',
                    onTap: () =>
                        showUrlDialog(context, contactUsUrl, 'Enquiry'),
                  ),
                  _section('Company'),
                  _item(
                    'About us',
                    onTap: () => showUrlDialog(context, aboutUsUrl, 'About Us'),
                  ),
                  _item(
                    'Official website',
                    onTap: () => showUrlDialog(
                      context,
                      contactUsUrl,
                      'Official Website',
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 24, 16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.tokens.border)),
              ),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => confirmLogOut(context),
                    style: TextButton.styleFrom(
                      foregroundColor: context.tokens.brand,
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
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 12,
                      color: context.tokens.muted,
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
          : BoxDecoration(
              border: Border(top: BorderSide(color: context.tokens.border)),
            ),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: context.tokens.brand,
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
        color: selected ? context.tokens.surfaceMuted : Colors.transparent,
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
                color: context.tokens.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
