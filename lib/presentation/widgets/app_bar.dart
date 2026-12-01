import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The app bar on every page: a white rounded bar floating above the grey
/// page — menu (dashboard) or back, the logo in a dark tile, the page name,
/// and the page's own actions on the right. Not an [AppBar].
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

  static const Color ink = Color(0xFF17171A);

  @override
  Size get preferredSize => const Size.fromHeight(74);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Container(
            key: const ValueKey('app-bar'),
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                isDash
                    ? IconButton(
                        icon: const Icon(Icons.menu, color: ink, size: 22),
                        onPressed: () => Scaffold.of(context).openDrawer(),
                        tooltip: 'Menu',
                      )
                    : IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new,
                          color: ink,
                          size: 18,
                        ),
                        onPressed: onBack ?? () => Navigator.pop(context),
                        tooltip: 'Back',
                      ),
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Image.asset(
                    'assets/images/logo.png',
                    width: 30,
                    height: 26,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    pageName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ),
                if (isProfile)
                  IconButton(
                    onPressed: onMoreTaps,
                    icon: const Icon(Icons.more_vert, color: ink),
                    tooltip: 'More',
                  ),
                if (extraActions != null) ...extraActions!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
