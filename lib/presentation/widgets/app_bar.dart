import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// Flagship adaptive app bar: crisp elevated surface with a subtle bottom
/// hairline, tonal back/menu button, clear page title, and trailing actions.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String pageName;
  final String? subtitle;
  final bool isFilter;
  final bool isDash;
  final VoidCallback? onBack;
  final VoidCallback? onFilterTap;
  final VoidCallback? onMoreTaps;
  final bool isProfile;

  /// Page actions shown on the right (refresh, export, notifications…).
  final List<Widget>? extraActions;

  const CustomAppBar({
    super.key,
    required this.pageName,
    this.subtitle,
    required this.isFilter,
    required this.isDash,
    this.onBack,
    this.onFilterTap,
    this.onMoreTaps,
    this.isProfile = false,
    this.extraActions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = t.ink;

    return AppBar(
      key: const ValueKey('app-bar'),
      iconTheme: IconThemeData(color: fg),
      actionsIconTheme: IconThemeData(color: fg),
      backgroundColor: t.surface,
      foregroundColor: fg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      automaticallyImplyLeading: false,
      titleSpacing: 12,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: t.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: t.isDark ? Brightness.dark : Brightness.light,
      ),
      leadingWidth: 56,
      leading: Center(
        child: _HeaderIconButton(
          icon: isDash ? Icons.menu_rounded : Icons.arrow_back_ios_new_rounded,
          tooltip: isDash ? 'Menu' : 'Back',
          iconSize: isDash ? 20 : 17,
          onPressed: isDash
              ? () => Scaffold.of(context).openDrawer()
              : (onBack ?? () => Navigator.pop(context)),
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            pageName,
            overflow: TextOverflow.ellipsis,
            style: AppText.heading.copyWith(
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: -0.2,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty)
            Text(
              subtitle!,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: t.muted),
            ),
        ],
      ),
      actions: [
        if (isProfile)
          IconButton(
            onPressed: onMoreTaps,
            icon: Icon(Icons.more_vert_rounded, color: fg),
            tooltip: 'More',
          ),
        if (extraActions != null)
          Theme(
            data: Theme.of(context).copyWith(
              textButtonTheme: TextButtonThemeData(
                style: TextButton.styleFrom(
                  foregroundColor: fg,
                  textStyle: AppText.bodyStrong.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: extraActions!),
          ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: t.border),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 18,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: t.surfaceMuted,
        foregroundColor: t.ink,
        fixedSize: const Size(38, 38),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      icon: Icon(icon, size: iconSize, color: t.ink),
    );
  }
}
