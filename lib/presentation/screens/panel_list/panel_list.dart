import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/notifications_provider.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:fog_gen_new/presentation/screens/account/account_hub_screen.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../../core/notifications/alert_inbox.dart';
import '../../../core/notifications/push_tap.dart';
import '../../../utils/auth_helper.dart';
import '../../dialog/panel_filter.dart';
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

    // Vendor deleted / added elsewhere (Account → Vendor): keep the reminder
    // banner in step without reopening Home.
    ref.listen<VendorViewState>(vendorProvider, (prev, next) {
      if (!mounted || next.eventSeq == prev?.eventSeq) return;
      if (next.event == VendorEvent.deleteSuccess && !_needsVendor) {
        setState(() => _needsVendor = true);
      } else if (next.event == VendorEvent.addSuccess && _needsVendor) {
        setState(() => _needsVendor = false);
      }
    });

    final panelsState = ref.watch(panelsProvider);
    final siteFilter = ref.watch(siteFilterProvider);
    final typeFilter = ref.watch(panelTypeFilterProvider);
    final notificationsState = ref.watch(notificationsProvider);
    final unreadCount = notificationsState.unreadCount;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: t.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: t.isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: t.page,
        // Add device: bottom-right on the Panels tab, in thumb reach. Hidden
        // while the list is empty (the empty state has its own button).
        floatingActionButton: _tabIndex == 0 && panelsState.panels.isNotEmpty
            ? FloatingActionButton.extended(
                key: const ValueKey('add-panel-btn'),
                onPressed: () => _showPanelTypeDialog(context),
                backgroundColor: t.ink,
                foregroundColor: t.onInk,
                elevation: 2,
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  'Add device',
                  style: AppText.small.copyWith(fontWeight: FontWeight.w700),
                ),
              )
            : null,
        body: IndexedStack(
          index: _tabIndex,
          children: [
            _buildPanelsTab(
              context,
              t: t,
              panelsState: panelsState,
              siteFilter: siteFilter,
              typeFilter: typeFilter,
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
  }) {
    final sites = panelsState.siteNames;
    final site = (siteFilter != null && sites.contains(siteFilter))
        ? siteFilter
        : null;
    final hasFourG = panelsState.panels.any(
      (p) => p.panelImei.trim().isNotEmpty,
    );
    final hasSr1 = panelsState.panels.any((p) => p.panelImei.trim().isEmpty);
    final showType = hasFourG && hasSr1;
    final canFilter = sites.length > 1 || showType;
    final current = PanelFilterChoice(site: site, type: typeFilter);

    return Column(
      children: [
        _HomeHeader(
          panelCount: panelsState.panels.length,
          activeFilters:
              (site != null ? 1 : 0) + (current.type != 'ALL' ? 1 : 0),
          onFilter: canFilter
              ? () => _openFilter(
                  context,
                  sites: sites,
                  showType: showType,
                  current: current,
                )
              : null,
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
            current: current,
          ),
        ),
      ],
    );
  }

  Future<void> _openFilter(
    BuildContext context, {
    required List<String> sites,
    required bool showType,
    required PanelFilterChoice current,
  }) async {
    final choice = await showPanelFilterSheet(
      context,
      sites: sites,
      showType: showType,
      current: current,
    );
    if (choice == null || !mounted) return;
    _applyFilter(choice);
  }

  void _applyFilter(PanelFilterChoice choice) {
    ref.read(siteFilterProvider.notifier).setFilter(choice.site);
    ref.read(panelTypeFilterProvider.notifier).setFilter(choice.type);
  }

  Widget _buildContent(
    BuildContext context, {
    required AppTokens t,
    required PanelsState panelsState,
    required PanelFilterChoice current,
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

    final filteredPanelList = panelsState.filtered(
      current.site,
      typeFilter: current.type,
    );

    return Column(
      children: [
        if (current.isActive)
          _ActiveFilterBar(
            choice: current,
            onClear: () => _applyFilter(const PanelFilterChoice()),
          ),
        Expanded(
          child: filteredPanelList.isEmpty
              ? StateView.empty(
                  icon: Icons.filter_list_off_rounded,
                  title: 'No panels here',
                  message: 'No panel matches this filter.',
                  actionLabel: 'Show all',
                  onAction: () => _applyFilter(const PanelFilterChoice()),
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
                      // Room so the Add device button never hides the last
                      // card's buttons.
                      96,
                    ),
                    children: [
                      for (final panel in filteredPanelList)
                        PanelCard(panelData: panel),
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
    required this.activeFilters,
    required this.onFilter,
  });

  final int panelCount;

  /// How many filters are on (0, 1 or 2): shown as a badge on the button.
  final int activeFilters;

  /// Null when there is nothing to filter (one site, one panel type).
  final VoidCallback? onFilter;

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
          if (onFilter != null) ...[
            Badge(
              key: const ValueKey('filter-badge'),
              isLabelVisible: activeFilters > 0,
              backgroundColor: t.brand,
              textColor: Colors.white,
              label: Text('$activeFilters'),
              child: IconButton(
                key: const ValueKey('filter-btn'),
                tooltip: 'Filter',
                onPressed: onFilter,
                style: IconButton.styleFrom(
                  backgroundColor: t.surfaceMuted,
                  fixedSize: const Size(38, 38),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
                icon: Icon(Icons.tune_rounded, size: 20, color: t.ink),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One line under the header while a filter is on: what is shown + Clear.
class _ActiveFilterBar extends StatelessWidget {
  const _ActiveFilterBar({required this.choice, required this.onClear});

  final PanelFilterChoice choice;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final parts = [
      if (choice.site != null) choice.site!,
      if (choice.type == 'SR1') 'IP / GSM',
      if (choice.type == '4GCOM') '4G',
    ];
    return Padding(
      key: const ValueKey('active-filter'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        0,
      ),
      child: Row(
        children: [
          Icon(Icons.filter_list_rounded, size: 16, color: t.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Showing: ${parts.join(' · ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.small.copyWith(
                color: t.inkSoft,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('filter-clear'),
            onPressed: onClear,
            style: TextButton.styleFrom(foregroundColor: t.brand),
            child: const Text('Clear'),
          ),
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
