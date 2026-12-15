import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/theme_provider.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../utils/app_info.dart';
import '../../../utils/auth_helper.dart';
import '../../bottom_sheet_dialog/change_user_passcode.dart';
import '../../widgets/app_bar.dart';
import 'account_actions.dart';

/// Whether the phone lets FogShield show notifications.
typedef NotificationStatusReader = Future<bool> Function();

Future<bool> _systemNotificationsOn() async =>
    (await Permission.notification.status).isGranted;

Future<void> _openSystemSettings() async {
  await openAppSettings();
}

/// Settings screen: change password, theme mode, notification status,
/// app version, log out, delete account.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.notificationStatus = _systemNotificationsOn,
    this.openNotificationSettings = _openSystemSettings,
  });

  final NotificationStatusReader notificationStatus;
  final Future<void> Function() openNotificationSettings;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  String? _userId;
  String? _mobile;
  bool? _notificationsOn;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUser();
    _readNotificationStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _readNotificationStatus();
  }

  Future<void> _loadUser() async {
    final user = await SharedPreferenceHelper.getUserData();
    if (!mounted) return;
    setState(() {
      _userId = user?.usrId.toString();
      _mobile = user?.mobile;
    });
  }

  Future<void> _readNotificationStatus() async {
    bool? on;
    try {
      on = await widget.notificationStatus();
    } catch (_) {
      on = null;
    }
    if (!mounted) return;
    setState(() => _notificationsOn = on);
  }

  void _changePassword() {
    final userId = _userId;
    if (userId == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          ChangeUserPasswordBottomSheet(userId: userId, formKey: 'password'),
    );
  }

  void _deleteAccount() {
    final mobile = _mobile;
    if (mobile == null || mobile.isEmpty) return;
    showDeleteAccountDialog(context, mobile: mobile);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final info = AppInfo.instance;
    final themeMode = ref.watch(themeModeProvider);
    final status = switch (_notificationsOn) {
      true => 'On',
      false => 'Off',
      null => '',
    };
    return Scaffold(
      backgroundColor: t.page,
      appBar: const CustomAppBar(
        pageName: 'Settings',
        isFilter: false,
        isDash: false,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          children: [
            const SectionHeader('Account'),
            _SettingsGroup(
              children: [
                _SettingsRow(
                  key: const ValueKey('settings-password'),
                  title: 'Change password',
                  onTap: _changePassword,
                ),
              ],
            ),
            const SectionHeader('Appearance'),
            _SettingsGroup(
              children: [
                _SettingsRow(
                  key: const ValueKey('settings-theme'),
                  title: 'Theme',
                  value: switch (themeMode) {
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                    ThemeMode.system => 'System',
                  },
                  onTap: () {
                    final next = switch (themeMode) {
                      ThemeMode.light => ThemeMode.dark,
                      ThemeMode.dark => ThemeMode.system,
                      ThemeMode.system => ThemeMode.light,
                    };
                    ref.read(themeModeProvider.notifier).setMode(next);
                  },
                ),
              ],
            ),
            const SectionHeader('Notifications'),
            _SettingsGroup(
              children: [
                _SettingsRow(
                  key: const ValueKey('settings-notifications'),
                  title: 'Alert notifications',
                  subtitle: _notificationsOn == false
                      ? 'Off for FogShield. Turn on in phone settings, '
                            'or fire alerts will not show.'
                      : 'Managed in phone settings',
                  value: status,
                  valueColor: _notificationsOn == false ? t.danger : t.success,
                  onTap: widget.openNotificationSettings,
                ),
              ],
            ),
            const SectionHeader('About'),
            _SettingsGroup(
              children: [
                _SettingsRow(
                  key: const ValueKey('settings-version'),
                  title: 'App version',
                  value: '${info.version} (${info.buildNumber})',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton.secondary(
              key: const ValueKey('settings-logout'),
              label: 'Log out',
              onPressed: () => confirmLogOut(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              key: const ValueKey('settings-delete'),
              onPressed: _deleteAccount,
              style: TextButton.styleFrom(
                foregroundColor: t.danger,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                'Delete account',
                style: AppText.bodyStrong.copyWith(color: t.danger),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rows in one card, split by hairlines.
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: t.border),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.valueColor,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppText.bodyStrong.copyWith(color: t.ink),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: AppText.small.copyWith(color: t.muted),
                      ),
                    ],
                  ],
                ),
              ),
              if (value != null && value!.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.md),
                Text(
                  value!,
                  style: AppText.bodyStrong.copyWith(
                    color: valueColor ?? t.inkSoft,
                  ),
                ),
              ],
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Icon(Icons.chevron_right_rounded, color: t.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
