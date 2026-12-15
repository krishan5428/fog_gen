import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/notifications_provider.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../../core/data/pojo/panel_data.dart';
import '../../../core/notifications/alert_inbox.dart';
import '../../../core/notifications/push_tap.dart';
import '../../../utils/auth_helper.dart';
import '../../dialog/panel_type.dart';
import '../../dialog/progress.dart';
import '../../widgets/app_bar.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/panel_item.dart';
import '../add_vendor.dart';
import '../logs/logs_screen.dart';
import '../notifications/notifications_screen.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

class PanelListPage extends StatelessWidget {
  const PanelListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PanelListUI();
  }
}

class PanelListUI extends ConsumerStatefulWidget {
  const PanelListUI({super.key});

  @override
  ConsumerState<PanelListUI> createState() => _PanelListUIState();
}

class _PanelListUIState extends ConsumerState<PanelListUI>
    with WidgetsBindingObserver {
  Completer<void>? _refreshCompleter;
  bool _isSwipeRefreshing = false;
  int? _userId;

  /// Some list is shown (maybe only the copy saved on the phone).
  bool _listReady = false;

  /// The server has answered (or failed), so a panel missing from the list
  /// really isn't this user's.
  bool _listFinal = false;

  /// The server says this user has no vendor yet (they skipped that step).
  bool _needsVendor = false;

  @override
  void initState() {
    super.initState();
    PushTap.changes.addListener(_openTappedPush);
    WidgetsBinding.instance.addObserver(this);
    AlertInbox.changes.addListener(_loadLocalAlerts);
    unawaited(_checkVendor());
    Future.microtask(() {
      if (!mounted) return;
      unawaited(ref.read(notificationsProvider.notifier).loadInbox());
      unawaited(_initialLoad());
    });
  }

  @override
  void dispose() {
    PushTap.changes.removeListener(_openTappedPush);
    WidgetsBinding.instance.removeObserver(this);
    AlertInbox.changes.removeListener(_loadLocalAlerts);
    super.dispose();
  }

  // Pushes saved by the background handler while the app was away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(notificationsProvider.notifier).loadInbox(reloadLocal: true),
      );
    }
  }

  Future<void> _initialLoad() async {
    final fetchedId = await SharedPreferenceHelper.getUserId();
    if (!mounted || fetchedId == null) return;
    AppLogger.d('used userId: $fetchedId');
    _userId = fetchedId;
    await ref
        .read(panelsProvider.notifier)
        .getPanels(userId: fetchedId.toString());
  }

  Future<void> _fetchPanels() async {
    final id = _userId ?? await SharedPreferenceHelper.getUserId();
    if (!mounted || id == null) {
      _completeRefresh();
      return;
    }
    _userId = id;
    await ref.read(panelsProvider.notifier).getPanels(userId: id.toString());
  }

  void _loadLocalAlerts() {
    if (!mounted) return;
    unawaited(ref.read(notificationsProvider.notifier).refreshFromLocal());
  }

  /// Shows the "Add your vendor" banner only when the server confirms there
  /// is no vendor. A vendor saved on the phone, or no answer from the
  /// server, means no banner (never nag on a guess).
  Future<void> _checkVendor() async {
    if (await SharedPreferenceHelper.getVendorData() != null) return;
    final userId = await SharedPreferenceHelper.getUserId();
    if (userId == null || !mounted) return;
    final repo = ref.read(vendorRepoProvider);
    bool missing;
    try {
      final r = await repo.getVendor(userId.toString());
      if (r.vendorData.isNotEmpty) {
        await SharedPreferenceHelper.saveVendorData(r.vendorData.last);
      }
      missing = r.vendorData.isEmpty;
    } catch (_) {
      return;
    }
    if (mounted && missing != _needsVendor) {
      setState(() => _needsVendor = missing);
    }
  }

  Future<void> _openAddVendor() async {
    final added = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const AddVendorPage()));
    if (added == true && mounted) setState(() => _needsVendor = false);
  }

  /// Opens a tapped push: that panel's logs, or the Notifications list when
  /// the panel isn't one of this user's. A panel missing from the phone's
  /// saved copy (e.g. just added) waits for the server's list.
  void _openTappedPush() {
    if (!mounted || !_listReady) return;
    final panelId = PushTap.pending;
    if (panelId == null) return;
    final panels = ref.read(panelsProvider).panels;
    final panel = PushTap.find(panelId, panels);
    if (panel == null && !_listFinal) return;
    PushTap.take();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => panel != null
            ? LogsScreen(panelData: panel)
            : NotificationsScreen(panels: panels),
      ),
    );
  }

  Future<void> _onRefresh() async {
    _refreshCompleter = Completer<void>();
    _isSwipeRefreshing = true;

    unawaited(_fetchPanels());

    return _refreshCompleter!.future;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;

      if (prev?.isLoading != true && next.isLoading && !_isSwipeRefreshing) {
        ProgressDialog.show(
          context,
          message: 'Getting updated Panel Data ready',
        );
      } else if (prev?.isLoading == true &&
          !next.isLoading &&
          !_isSwipeRefreshing) {
        ProgressDialog.dismiss(context);
      }

      if (next.eventSeq != prev?.eventSeq) {
        if (next.event == PanelEvent.loadSuccess) {
          ref.read(panelSimMapProvider.notifier).updateFromPanels(next.panels);
          _completeRefresh();
          _listReady = true;
          if (next.fromServer) _listFinal = true;
          _openTappedPush();
        } else if (next.event == PanelEvent.loadFailure) {
          _completeRefresh();
          ToastHelper.show(
            context,
            'Something went wrong! Please try again.',
          );
          _listReady = true;
          _listFinal = true;
          _openTappedPush();
        }
      }
    });

    final panelsState = ref.watch(panelsProvider);
    final siteFilter = ref.watch(siteFilterProvider);
    final typeFilter = ref.watch(panelTypeFilterProvider);
    final notificationsState = ref.watch(notificationsProvider);
    final lastAlerts = AlertInbox.latestByPanel(notificationsState.items);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppPalette.page,
        drawer: const AppDrawer(),
        appBar: CustomAppBar(
          pageName: 'Home',
          isFilter: false,
          isDash: true,
          extraActions: [
            // Every panel, so a tapped alert finds its panel whatever chip
            // is selected.
            _NotificationBell(panels: panelsState.panels),
          ],
        ),
        // Always reachable, whatever the list length; white to the bottom.
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppPalette.border)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: () => _showPanelTypeDialog(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.ink,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Add new panel',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: Column(
          children: [
            if (_needsVendor) _VendorBanner(onTap: _openAddVendor),
            Expanded(
              child: _buildContent(
                context,
                panelsState: panelsState,
                siteFilter: siteFilter,
                typeFilter: typeFilter,
                lastAlerts: lastAlerts,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _completeRefresh() {
    if (_refreshCompleter != null && !_refreshCompleter!.isCompleted) {
      _refreshCompleter!.complete();
    }
    _refreshCompleter = null;
    _isSwipeRefreshing = false;
  }

  Widget _buildContent(
    BuildContext context, {
    required PanelsState panelsState,
    required String? siteFilter,
    required String typeFilter,
    required Map<String, AlertItem> lastAlerts,
  }) {
    // 1. Handle Failure
    if (panelsState.loadFailed) {
      return StateView.error(
        title: 'Could not load panels',
        onRetry: _fetchPanels,
        onRefresh: _onRefresh,
      );
    }

    // 2. No panels at all
    if (panelsState.panels.isEmpty) {
      return StateView.empty(
        icon: Icons.shield_outlined,
        title: 'No panels yet',
        message:
            'Tap "Add new panel" below to add your first FogShield device.',
        onRefresh: _onRefresh,
      );
    }

    final sites = panelsState.siteNames;
    final effectiveSite =
        (siteFilter != null && sites.contains(siteFilter)) ? siteFilter : null;
    final filteredPanelList = panelsState.filtered(
      effectiveSite,
      typeFilter: typeFilter,
    );

    return Column(
      children: [
        if (sites.length > 1)
          _SiteChips(
            sites: sites,
            selected: effectiveSite,
            onSelected: (site) {
              if (site == null) {
                ref.read(siteFilterProvider.notifier).clear();
              } else {
                ref.read(siteFilterProvider.notifier).setFilter(site);
              }
            },
          ),
        Expanded(
          // 3. A filter hides every panel
          child: filteredPanelList.isEmpty
              ? StateView.empty(
                  title: 'No panels here',
                  message: 'No panel matches this filter.',
                  actionLabel: 'Show all',
                  onAction: () {
                    ref.read(siteFilterProvider.notifier).clear();
                    ref.read(panelTypeFilterProvider.notifier).clear();
                  },
                  onRefresh: _onRefresh,
                )
              // 4. The list
              : RefreshIndicator(
                  onRefresh: _onRefresh,
                  color: AppPalette.ink,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    children: [
                      for (final panel in filteredPanelList)
                        PanelCard(
                          panelData: panel,
                          lastAlert: lastAlerts[panel.pnlAccNo.trim()],
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  void _showPanelTypeDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => const PanelTypeDialog());
  }
}

/// Site chips above the list (only when the user has 2+ sites): "All"
/// plus one per site. Scrolls sideways when there are many.
class _SiteChips extends StatelessWidget {
  const _SiteChips({
    required this.sites,
    required this.selected,
    required this.onSelected,
  });

  final List<String> sites;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, String? value) {
      final on = selected == value;
      return Padding(
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        child: ChoiceChip(
          label: Text(label),
          selected: on,
          showCheckmark: false,
          onSelected: (_) => onSelected(value),
          labelStyle: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 13,
            fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            color: on ? Colors.white : AppPalette.inkSoft,
          ),
          backgroundColor: AppPalette.surface,
          selectedColor: AppPalette.ink,
          side: BorderSide(
            color: on ? AppPalette.ink : AppPalette.borderStrong,
          ),
          shape: const StadiumBorder(),
        ),
      );
    }

    return SizedBox(
      key: const ValueKey('site-chips'),
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
        children: [
          chip('All', null),
          for (final site in sites) chip(site, site),
        ],
      ),
    );
  }
}

/// "Add your vendor" reminder at the top of Home, for users who skipped the
/// vendor step. Tap → Add Vendor.
class _VendorBanner extends StatelessWidget {
  const _VendorBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppPalette.borderStrong,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: const [
            Icon(Icons.storefront_outlined, color: AppPalette.ink),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Add your vendor so we know who installs and services '
                'your panels.',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13,
                  color: AppPalette.ink,
                ),
              ),
            ),
            SizedBox(width: 8),
            Text(
              'Add',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppPalette.ink,
              ),
            ),
            Icon(Icons.chevron_right, color: AppPalette.ink),
          ],
        ),
      ),
    ),
  );
}

/// Bell (top right) with the unread count; opens Notifications.
class _NotificationBell extends ConsumerWidget {
  const _NotificationBell({required this.panels});

  final List<PanelData> panels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(
      notificationsProvider.select((s) => s.unreadCount),
    );

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: CustomAppBar.ink,
            size: 24,
          ),
          tooltip: 'Notifications',
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => NotificationsScreen(panels: panels),
              ),
            );
            if (!context.mounted) return;
            unawaited(ref.read(notificationsProvider.notifier).loadInbox());
          },
        ),
        if (unread > 0)
          Positioned(
            right: 6,
            top: 6,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('bell-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                alignment: Alignment.center,
                // White on the dark bar.
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
