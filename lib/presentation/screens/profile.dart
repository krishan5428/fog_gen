import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/auth_provider.dart';
import '../../utils/responsive.dart';
import '../bottom_sheet_dialog/change_email.dart';
import '../bottom_sheet_dialog/change_user_mobile_number.dart';
import '../bottom_sheet_dialog/change_user_name.dart';
import '../widgets/app_bar.dart';
import '../widgets/contact_item.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(authProvider.notifier).loadCachedUser();
      }
    });
  }

  void _showMoreOptions(String userId) {
    final fontSize = Responsive.fontSize(context);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            'More Options',
            style: AppText.title.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildOption(
                'Update Username',
                () => _openBottomSheet(
                  ChangeUserName(userId: userId, formKey: 'name'),
                ),
              ),
              _buildOption(
                'Update Mobile Number',
                () => _openBottomSheet(
                  ChangeUserMobileBottomSheet(
                    userId: userId,
                    formKey: 'mobile',
                  ),
                ),
              ),
              _buildOption(
                'Update Email',
                () => _openBottomSheet(
                  ChangeEmailAddressBottomSheet(
                    userId: userId,
                    formKey: 'email',
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: AppText.body),
            ),
          ],
        );
      },
    );
  }

  void _openBottomSheet(Widget bottomSheet) {
    Navigator.pop(context);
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
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final userId = user?.usrId.toString() ?? '';
    final name = user?.name ?? 'N/A';
    final phone = user?.mobile ?? 'N/A';
    final email = user?.email ?? 'N/A';
    final isLoading = !auth.hydrated && user == null;

    return Scaffold(
      backgroundColor: AppPalette.page,
      appBar: CustomAppBar(
        pageName: 'Profile',
        isFilter: false,
        isProfile: true,
        isDash: false,
        onMoreTaps: userId.isEmpty ? null : () => _showMoreOptions(userId),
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
                          text: name,
                        ),
                        const Divider(),
                        buildContactItem(
                          context,
                          icon: Icons.phone,
                          text: phone,
                        ),
                        const Divider(),
                        buildContactItem(
                          context,
                          icon: Icons.email,
                          text: email,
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
          style: AppText.bodyStrong.copyWith(
            fontSize: fontSize * 1.1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
