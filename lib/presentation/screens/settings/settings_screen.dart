import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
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

/// UI-3.1 Settings (from the drawer): change password, notification status,
/// app version, log out, delete account.
///
/// Alerts are never muted by the app itself (fire alarms): the notification
/// row only shows the phone's setting and opens it.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.notificationStatus = _systemNotificationsOn,
    this.openNotificationSettings = _openSystemSettings,
  });

  final NotificationStatusReader notificationStatus;
  final Future<void> Function() openNotificationSettings;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  String? _userId;
  String? _mobile;
  String? _pass;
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

  // Back from the phone's settings: show the new state.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _readNotificationStatus();
  }

  Future<void> _loadUser() async {
    final user = await SharedPreferenceHelper.getUserData();
    final pass = await SharedPreferenceHelper.getPass();
    if (!mounted) return;
    setState(() {
      _userId = user?.usrId.toString();
      _mobile = user?.mobile;
      _pass = pass;
    });
  }

  Future<void> _readNotificationStatus() async {
    bool? on;
    try {
      on = await widget.notificationStatus();
    } catch (_) {
      on = null; // unknown: row still opens the phone's settings
    }
    if (!mounted) return;
    setState(() => _notificationsOn = on);
  }

  void _changePassword() {
    final userId = _userId;
    final pass = _pass;
    if (userId == null || pass == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => ChangeUserPasswordBottomSheet(
        userId: userId,
        formKey: 'password',
        currentPassword: pass,
      ),
    );
  }

  void _deleteAccount() {
    final mobile = _mobile;
    if (mobile == null || mobile.isEmpty) return;
    showDeleteAccountDialog(context, mobile: mobile);
  }

  @override
  Widget build(BuildContext context) {
    final info = AppInfo.instance;
    final status = switch (_notificationsOn) {
      true => 'On',
      false => 'Off',
      null => '',
    };
    return Scaffold(
      backgroundColor: AppPalette.page,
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
                  valueColor: _notificationsOn == false
                      ? AppPalette.danger
                      : AppPalette.success,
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
              onPressed: () => logOut(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              key: const ValueKey('settings-delete'),
              onPressed: _deleteAccount,
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.danger,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                'Delete account',
                style: AppText.bodyStrong.copyWith(color: AppPalette.danger),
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
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppPalette.border),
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
                    Text(title, style: AppText.bodyStrong),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.small),
                    ],
                  ],
                ),
              ),
              if (value != null && value!.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.md),
                Text(
                  value!,
                  style: AppText.bodyStrong.copyWith(
                    color: valueColor ?? AppPalette.inkSoft,
                  ),
                ),
              ],
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.sm),
                const Icon(Icons.chevron_right, color: AppPalette.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
