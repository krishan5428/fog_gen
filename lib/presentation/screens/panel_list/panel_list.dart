import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/notifications_provider.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/screens/account/account_hub_screen.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../../core/notifications/alert_inbox.dart';
import '../../../core/notifications/push_tap.dart';
import '../../../utils/auth_helper.dart';
import '../../dialog/panel_type.dart';
import '../../widgets/panel_item.dart';
import '../add_vendor.dart';
import '../logs/logs_screen.dart';
import '../notifications/notifications_screen.dart';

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
  int _tabIndex = 0;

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

  void _completeRefresh() {
    if (_refreshCompleter != null && !_refreshCompleter!.isCompleted) {
      _refreshCompleter!.complete();
    }
    _refreshCompleter = null;
    _isSwipeRefreshing = false;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    ref.listen<PanelsState>(panelsProvider, (prev, next) {
      if (!mounted) return;
      if (next.eventSeq != prev?.eventSeq) {
        if (next.event == PanelEvent.loadSuccess) {
          ref.read(panelSimMapProvider.notifier).updateFromPanels(next.panels);
          _completeRefresh();
          _listReady = true;
          if (next.fromServer) _listFinal = true;
          _openTappedPush();
        } else if (next.event == PanelEvent.loadFailure) {
          _completeRefresh();
          ToastHelper.show(context, 'Something went wrong! Please try again.');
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
    final unreadCount = notificationsState.unreadCount;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: t.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: t.isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: t.page,
        body: IndexedStack(
          index: _tabIndex,
          children: [
            _buildPanelsTab(
              context,
              t: t,
              panelsState: panelsState,
              siteFilter: siteFilter,
              typeFilter: typeFilter,
              lastAlerts: lastAlerts,
              unreadCount: unreadCount,
            ),
            NotificationsScreen(panels: panelsState.panels, embedded: true),
            const AccountHubScreen(),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(top: BorderSide(color: t.border)),
          ),
          child: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (idx) {
              setState(() => _tabIndex = idx);
              if (idx == 1) {
                unawaited(ref.read(notificationsProvider.notifier).loadInbox());
              }
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.shield_outlined),
                selectedIcon: Icon(Icons.shield_rounded),
                label: 'Panels',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: unreadCount > 0,
                  backgroundColor: t.brand,
                  textColor: Colors.white,
                  label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                  child: const Icon(Icons.notifications_none_rounded),
                ),
                selectedIcon: Badge(
                  isLabelVisible: unreadCount > 0,
                  backgroundColor: t.brand,
                  textColor: Colors.white,
                  label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                  child: const Icon(Icons.notifications_rounded),
                ),
                label: 'Alerts',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Account',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPanelsTab(
    BuildContext context, {
    required AppTokens t,
    required PanelsState panelsState,
    required String? siteFilter,
    required String typeFilter,
    required Map<String, AlertItem> lastAlerts,
    required int unreadCount,
  }) {
    return Column(
      children: [
        _HomeHeader(
          panelCount: panelsState.panels.length,
          unreadCount: unreadCount,
          isSyncing: panelsState.isLoading && !_isSwipeRefreshing,
          onAddPanel: () => _showPanelTypeDialog(context),
          onOpenAlerts: () {
            setState(() => _tabIndex = 1);
            unawaited(ref.read(notificationsProvider.notifier).loadInbox());
          },
        ),
        if (panelsState.isLoading &&
            panelsState.panels.isNotEmpty &&
            !_isSwipeRefreshing)
          LinearProgressIndicator(
            minHeight: 2,
            color: t.brand,
            backgroundColor: t.surfaceMuted,
          ),
        if (_needsVendor) _VendorBanner(onTap: _openAddVendor),
        Expanded(
          child: _buildContent(
            context,
            t: t,
            panelsState: panelsState,
            siteFilter: siteFilter,
            typeFilter: typeFilter,
            lastAlerts: lastAlerts,
          ),
        ),
      ],
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required AppTokens t,
    required PanelsState panelsState,
    required String? siteFilter,
    required String typeFilter,
    required Map<String, AlertItem> lastAlerts,
  }) {
    if (panelsState.isLoading && panelsState.panels.isEmpty) {
      return const StateView.loading(message: 'Syncing your panels…');
    }

    if (panelsState.loadFailed && panelsState.panels.isEmpty) {
      return StateView.error(
        title: 'Could not load panels',
        onRetry: _fetchPanels,
        onRefresh: _onRefresh,
      );
    }

    if (panelsState.panels.isEmpty) {
      return StateView.empty(
        icon: Icons.shield_outlined,
        title: 'No panels yet',
        message:
            'Add your first FogShield security device to monitor alerts and control it remotely.',
        actionLabel: 'Add new panel',
        onAction: () => _showPanelTypeDialog(context),
        onRefresh: _onRefresh,
      );
    }

    final sites = panelsState.siteNames;
    final effectiveSite = (siteFilter != null && sites.contains(siteFilter))
        ? siteFilter
        : null;
    final hasFourG = panelsState.panels.any(
      (p) => p.panelImei.trim().isNotEmpty,
    );
    final hasSr1 = panelsState.panels.any((p) => p.panelImei.trim().isEmpty);
    final showTypeFilter = hasFourG && hasSr1;

    final filteredPanelList = panelsState.filtered(
      effectiveSite,
      typeFilter: typeFilter,
    );

    return Column(
      children: [
        if (sites.length > 1 || showTypeFilter)
          _FilterRibbon(
            sites: sites,
            selectedSite: effectiveSite,
            onSiteSelected: (site) {
              if (site == null) {
                ref.read(siteFilterProvider.notifier).clear();
              } else {
                ref.read(siteFilterProvider.notifier).setFilter(site);
              }
            },
            showTypeFilter: showTypeFilter,
            selectedType: typeFilter,
            onTypeSelected: (type) {
              ref.read(panelTypeFilterProvider.notifier).setFilter(type);
            },
          ),
        Expanded(
          child: filteredPanelList.isEmpty
              ? StateView.empty(
                  icon: Icons.filter_list_off_rounded,
                  title: 'No panels here',
                  message: 'No panel matches this filter.',
                  actionLabel: 'Show all',
                  onAction: () {
                    ref.read(siteFilterProvider.notifier).clear();
                    ref.read(panelTypeFilterProvider.notifier).clear();
                  },
                  onRefresh: _onRefresh,
                )
              : RefreshIndicator(
                  onRefresh: _onRefresh,
                  color: t.ink,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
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

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.panelCount,
    required this.unreadCount,
    required this.isSyncing,
    required this.onAddPanel,
    required this.onOpenAlerts,
  });

  final int panelCount;
  final int unreadCount;
  final bool isSyncing;
  final VoidCallback onAddPanel;
  final VoidCallback onOpenAlerts;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const ValueKey('home-header'),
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
          Container(
            width: 38,
            height: 38,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: t.surfaceMuted,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FogShield',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.heading.copyWith(
                    fontSize: 18,
                    color: t.ink,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  panelCount == 0
                      ? 'Security Command'
                      : '$panelCount ${panelCount == 1 ? 'device' : 'devices'} monitored',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: t.muted),
                ),
              ],
            ),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'Notifications',
                onPressed: onOpenAlerts,
                style: IconButton.styleFrom(
                  backgroundColor: t.surfaceMuted,
                  fixedSize: const Size(38, 38),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
                icon: Icon(
                  Icons.notifications_none_rounded,
                  size: 20,
                  color: t.ink,
                ),
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 3,
                  top: 3,
                  child: IgnorePointer(
                    child: Container(
                      key: const ValueKey('bell-badge'),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.brand,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          FilledButton.icon(
            key: const ValueKey('add-panel-btn'),
            onPressed: onAddPanel,
            style: FilledButton.styleFrom(
              backgroundColor: t.ink,
              foregroundColor: t.onInk,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
              minimumSize: const Size(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              textStyle: AppText.small.copyWith(fontWeight: FontWeight.w700),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

/// Site chips + optional SR1/4G filter above the panel list.
class _FilterRibbon extends StatelessWidget {
  const _FilterRibbon({
    required this.sites,
    required this.selectedSite,
    required this.onSiteSelected,
    required this.showTypeFilter,
    required this.selectedType,
    required this.onTypeSelected,
  });

  final List<String> sites;
  final String? selectedSite;
  final ValueChanged<String?> onSiteSelected;
  final bool showTypeFilter;
  final String selectedType;
  final ValueChanged<String> onTypeSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    Widget chip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => onTap(),
          labelStyle: AppText.small.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? (t.onInk) : t.inkSoft,
          ),
          backgroundColor: t.surface,
          selectedColor: t.ink,
          side: BorderSide(color: selected ? t.ink : t.borderStrong),
          shape: const StadiumBorder(),
        ),
      );
    }

    return SizedBox(
      key: const ValueKey('site-chips'),
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.sm,
          0,
        ),
        children: [
          if (sites.length > 1) ...[
            chip(
              label: 'All',
              selected: selectedSite == null,
              onTap: () => onSiteSelected(null),
            ),
            for (final site in sites)
              chip(
                label: site,
                selected: selectedSite == site,
                onTap: () => onSiteSelected(site),
              ),
          ],
          if (showTypeFilter) ...[
            if (sites.length > 1)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: Center(
                  child: Container(width: 1, height: 20, color: t.borderStrong),
                ),
              ),
            chip(
              label: '4G',
              selected: selectedType == '4GCOM',
              onTap: () =>
                  onTypeSelected(selectedType == '4GCOM' ? 'ALL' : '4GCOM'),
            ),
            chip(
              label: 'IP / GSM',
              selected: selectedType == 'SR1',
              onTap: () =>
                  onTypeSelected(selectedType == 'SR1' ? 'ALL' : 'SR1'),
            ),
          ],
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
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: AppCard(
        onTap: onTap,
        color: t.warningTint,
        borderColor: t.warning.withValues(alpha: 0.35),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.warning.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                Icons.storefront_outlined,
                color: t.warning,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Add your vendor so we know who installs and services '
                'your panels.',
                style: AppText.small.copyWith(
                  color: t.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(
              label: 'Add',
              foreground: t.onInk,
              background: t.warning,
              uppercase: false,
            ),
          ],
        ),
      ),
    );
  }
}
