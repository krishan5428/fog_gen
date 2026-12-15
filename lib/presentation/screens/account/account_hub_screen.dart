import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/theme_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/constants/urls.dart';
import 'package:fog_gen_new/presentation/dialog/url_dialog.dart';
import 'package:fog_gen_new/presentation/screens/about_us.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/screens/settings/account_actions.dart';
import 'package:fog_gen_new/presentation/screens/settings/settings_screen.dart';
import 'package:fog_gen_new/presentation/screens/vendor_profile.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:fog_gen_new/utils/app_info.dart';

/// Flagship Account & Settings hub (opened from the Home top-right avatar).
class AccountHubScreen extends ConsumerStatefulWidget {
  const AccountHubScreen({super.key, this.standalone = false});

  /// When true, wraps the hub in a [Scaffold] with a [CustomAppBar] back bar.
  final bool standalone;

  @override
  ConsumerState<AccountHubScreen> createState() => _AccountHubScreenState();
}

class _AccountHubScreenState extends ConsumerState<AccountHubScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      if (ref.read(authProvider).user == null) {
        ref.read(authProvider.notifier).loadCachedUser();
      }
      if (!ref.read(vendorProvider).hasLoaded) {
        ref.read(vendorProvider.notifier).loadCached();
      }
    });
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'F';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final user = ref.watch(authProvider.select((s) => s.user));
    final vendorState = ref.watch(vendorProvider);
    final themeMode = ref.watch(themeModeProvider);
    final name = user?.name ?? 'FogShield User';
    final mobile = user?.mobile ?? '';
    final email = user?.email ?? '';
    final vendorName = vendorState.vendor?.vendor_name.trim() ?? '';
    final vendorSubtitle = !vendorState.hasLoaded
        ? 'Installer & service partner'
        : (vendorName.isNotEmpty ? vendorName : 'Not added yet');
    final version = AppInfo.instance.version;
    final buildNumber = AppInfo.instance.buildNumber;

    final versionLabel = buildNumber.isEmpty
        ? 'v$version'
        : 'v$version ($buildNumber)';

    void openProfile() => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ProfilePage()));

    final content = ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        // ── User Hero Card ──
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [t.heroStart, t.heroEnd],
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: t.isDark
                ? null
                : const [
                    BoxShadow(
                      color: AppPalette.shadowStrong,
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: openProfile,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initials(name),
                  style: AppText.heading.copyWith(
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (mobile.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        mobile,
                        style: AppText.small.copyWith(
                          color: AppPalette.onInkMuted,
                        ),
                      ),
                    ],
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(
                          color: AppPalette.onInkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton(
                onPressed: openProfile,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Profile',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
              ),
            ),
          ),
        ),

        // ── Appearance ──
        const SectionHeader('Appearance'),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _IconBadge(
                    icon: t.isDark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    color: t.info,
                    bg: t.infoTint,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Theme Mode',
                      style: AppText.bodyStrong.copyWith(color: t.ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _ThemeSegmentedControl(
                selected: themeMode,
                onChanged: (mode) =>
                    ref.read(themeModeProvider.notifier).setMode(mode),
              ),
            ],
          ),
        ),

        // ── Account & Security ──
        const SectionHeader('Account & Security'),
        _HubGroup(
          children: [
            _HubRow(
              icon: Icons.storefront_outlined,
              title: 'Vendor details',
              subtitle: vendorSubtitle,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const VendorProfilePage()),
              ),
            ),
            _HubRow(
              icon: Icons.tune_rounded,
              title: 'App settings & alerts',
              subtitle: 'Password, notifications, delete account',
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ],
        ),

        // ── Support & Company ──
        const SectionHeader('Support & Info'),
        _HubGroup(
          children: [
            _HubRow(
              icon: Icons.support_agent_rounded,
              title: 'Technical support',
              subtitle: 'Regional helplines & email',
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const AboutUsPage())),
            ),
            _HubRow(
              icon: Icons.phone_in_talk_outlined,
              title: 'Contact & enquiry',
              onTap: () => showUrlDialog(context, contactUsUrl, 'Contact Us'),
            ),
            _HubRow(
              icon: Icons.info_outline_rounded,
              title: 'About Securico',
              onTap: () => showUrlDialog(context, aboutUsUrl, 'About Us'),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.xl),
        AppButton.secondary(
          label: 'Log out',
          icon: Icons.logout_rounded,
          onPressed: () => confirmLogOut(context),
        ),
      ],
    );

    if (widget.standalone) {
      return Scaffold(
        backgroundColor: t.page,
        appBar: CustomAppBar(
          pageName: 'Account',
          isFilter: false,
          extraActions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Center(
                child: StatusPill(
                  label: versionLabel,
                  foreground: t.muted,
                  background: t.surfaceMuted,
                  uppercase: false,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(top: false, child: content),
      );
    }

    return ColoredBox(
      color: t.page,
      child: Column(
        children: [
          _HubHeader(title: 'Account', versionLabel: versionLabel),
          Expanded(child: content),
        ],
      ),
    );
  }
}

class _HubHeader extends StatelessWidget {
  const _HubHeader({required this.title, required this.versionLabel});

  final String title;
  final String versionLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        MediaQuery.paddingOf(context).top + AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppText.display.copyWith(fontSize: 22, color: t.ink),
            ),
          ),
          StatusPill(
            label: versionLabel,
            foreground: t.muted,
            background: t.surfaceMuted,
            uppercase: false,
          ),
        ],
      ),
    );
  }
}

class _ThemeSegmentedControl extends StatelessWidget {
  const _ThemeSegmentedControl({
    required this.selected,
    required this.onChanged,
  });

  final ThemeMode selected;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const items = [
      (ThemeMode.light, 'Light', Icons.light_mode_outlined),
      (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
      (ThemeMode.system, 'System', Icons.brightness_auto_outlined),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          for (final (mode, label, icon) in items)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(mode),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: selected == mode ? t.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    boxShadow: selected == mode && !t.isDark
                        ? const [
                            BoxShadow(
                              color: AppPalette.shadow,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 15,
                        color: selected == mode ? t.ink : t.muted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        style: AppText.small.copyWith(
                          fontWeight: selected == mode
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected == mode ? t.ink : t.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color, required this.bg});

  final IconData icon;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

class _HubGroup extends StatelessWidget {
  const _HubGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 56, color: t.border),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _HubRow extends StatelessWidget {
  const _HubRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        child: Row(
          children: [
            _IconBadge(icon: icon, color: t.inkSoft, bg: t.surfaceMuted),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.bodyStrong.copyWith(color: t.ink)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppText.caption.copyWith(color: t.muted),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.muted, size: 20),
          ],
        ),
      ),
    );
  }
}
