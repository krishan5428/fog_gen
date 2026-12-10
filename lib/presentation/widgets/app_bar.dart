import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fog_gen_new/app/design_tokens.dart';


/// The app bar on every page: the dark FogShield bar (as before the
/// redesign) — menu (dashboard) or back, the logo, a thin divider, the page
/// name, and the page's own actions on the right.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String pageName;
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
    required this.isFilter,
    required this.isDash,
    this.onBack,
    this.onFilterTap,
    this.onMoreTaps,
    this.isProfile = false,
    this.extraActions,
  });

  /// Colour of icons and text on the bar (white on the dark bar).
  static const Color ink = Colors.white;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      key: const ValueKey('app-bar'),
      iconTheme: const IconThemeData(color: ink),
      actionsIconTheme: const IconThemeData(color: ink),
      backgroundColor: AppPalette.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      automaticallyImplyLeading: false,
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark, // iOS
      ),
      leading: isDash
          ? IconButton(
              icon: const Icon(Icons.menu, color: ink),
              onPressed: () => Scaffold.of(context).openDrawer(),
              tooltip: 'Menu',
            )
          : IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: ink, size: 20),
              onPressed: onBack ?? () => Navigator.pop(context),
              tooltip: 'Back',
            ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/logo.png',
            width: 70,
            height: 35,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 10),
          Container(width: 1, height: 25, color: Colors.white24),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              pageName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ],
      ),
      actions: [
        if (isProfile)
          IconButton(
            onPressed: onMoreTaps,
            icon: const Icon(Icons.more_vert, color: ink),
            tooltip: 'More',
          ),
        if (extraActions != null) ...extraActions!,
      ],
    );
  }
}
