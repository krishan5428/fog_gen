import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../app/providers/auth_provider.dart';
import '../bottom_sheet_dialog/change_email.dart';
import '../bottom_sheet_dialog/change_user_mobile_number.dart';
import '../bottom_sheet_dialog/change_user_name.dart';
import '../widgets/app_bar.dart';
import '../widgets/contact_item.dart';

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
    final t = context.tokens;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            'Edit Profile',
            style: AppText.title.copyWith(
              fontWeight: FontWeight.w700,
              color: t.ink,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildOption(
                Icons.person_outline_rounded,
                'Update Username',
                () => _openBottomSheet(
                  ChangeUserName(userId: userId, formKey: 'name'),
                ),
              ),
              _buildOption(
                Icons.phone_outlined,
                'Update Mobile Number',
                () => _openBottomSheet(
                  ChangeUserMobileBottomSheet(
                    userId: userId,
                    formKey: 'mobile',
                  ),
                ),
              ),
              _buildOption(
                Icons.email_outlined,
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
              child: Text(
                'Cancel',
                style: AppText.body.copyWith(color: t.muted),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openBottomSheet(Widget bottomSheet) {
    Navigator.pop(context);
    _showEditSheet(bottomSheet);
  }

  void _showEditSheet(Widget bottomSheet) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => bottomSheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final userId = user?.usrId.toString() ?? '';
    final name = user?.name ?? 'N/A';
    final phone = user?.mobile ?? 'N/A';
    final email = user?.email ?? 'N/A';
    final isLoading = !auth.hydrated && user == null;

    return Scaffold(
      backgroundColor: t.page,
      appBar: CustomAppBar(
        pageName: 'Profile',
        isFilter: false,
        isProfile: true,
        onMoreTaps: userId.isEmpty ? null : () => _showMoreOptions(userId),
      ),
      body: isLoading
          ? const StateView.loading()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader('Personal Info'),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        buildContactItem(
                          context,
                          itemKey: const ValueKey('profile-name-row'),
                          icon: Icons.person_outline_rounded,
                          label: 'Full Name',
                          text: name,
                          onTap: userId.isEmpty
                              ? null
                              : () => _showEditSheet(
                                  ChangeUserName(
                                    userId: userId,
                                    formKey: 'name',
                                  ),
                                ),
                        ),
                        Divider(height: 1, indent: 64, color: t.border),
                        buildContactItem(
                          context,
                          itemKey: const ValueKey('profile-mobile-row'),
                          icon: Icons.phone_outlined,
                          label: 'Mobile Number',
                          text: phone,
                          onTap: userId.isEmpty
                              ? null
                              : () => _showEditSheet(
                                  ChangeUserMobileBottomSheet(
                                    userId: userId,
                                    formKey: 'mobile',
                                  ),
                                ),
                        ),
                        Divider(height: 1, indent: 64, color: t.border),
                        buildContactItem(
                          context,
                          itemKey: const ValueKey('profile-email-row'),
                          icon: Icons.email_outlined,
                          label: 'Email Address',
                          text: email,
                          onTap: userId.isEmpty
                              ? null
                              : () => _showEditSheet(
                                  ChangeEmailAddressBottomSheet(
                                    userId: userId,
                                    formKey: 'email',
                                  ),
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

  Widget _buildOption(IconData icon, String text, VoidCallback onTap) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Row(
          children: [
            Icon(icon, size: 19, color: t.inkSoft),
            const SizedBox(width: AppSpacing.md),
            Text(text, style: AppText.bodyStrong.copyWith(color: t.ink)),
          ],
        ),
      ),
    );
  }
}
