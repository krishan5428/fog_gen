import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/app/providers/notifications_provider.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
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
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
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

  /// The bottom "Add new device" card: hidden while scrolling down the list,
  /// back as soon as the user scrolls up, so it doesn't eat screen space.
  bool _showAddCard = true;

  bool _onUserScroll(UserScrollNotification n) {
    final show = switch (n.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => _showAddCard,
    };
    if (show != _showAddCard) setState(() => _showAddCard = show);
    return false;
  }

  @override
  void initState() {
    super.initState();
    PushTap.changes.addListener(_openTappedPush);
    WidgetsBinding.instance.addObserver(this);
    AlertInbox.changes.addListener(_loadLocalAlerts);
    unawaited(_checkVendor());
    Future.microtask(() {
      if (!mounted) return;
      if (ref.read(authProvider).user == null) {
        unawaited(ref.read(authProvider.notifier).loadCachedUser());
      }
      unawaited(ref.read(notificationsProvider.notifier).loadInbox());
      unawaited(_initialLoad());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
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
        // Account already open (or opened later) shows the vendor's name,
        // not "Not added yet".
        if (mounted) {
          unawaited(ref.read(vendorProvider.notifier).loadCached());
        }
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

  Future<void> _openNotifications(List<PanelData> panels) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => NotificationsScreen(panels: panels)),
    );
    if (mounted) {
      unawaited(ref.read(notificationsProvider.notifier).refreshFromLocal());
    }
  }

  void _openAccount() {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const AccountHubScreen()));
  }

  String _initials(String? name) {
    final parts = (name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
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

  void _clearSearchAndFilters() {
    if (_searchQuery.isNotEmpty || _searchController.text.isNotEmpty) {
      _searchController.clear();
      setState(() => _searchQuery = '');
    }
    _applyFilter(const PanelFilterChoice());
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
    final userName = ref.watch(authProvider.select((s) => s.user?.name));
    final initials = _initials(userName);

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
    final showSearch = panelsState.panels.isNotEmpty || _searchQuery.isNotEmpty;
    final current = PanelFilterChoice(site: site, type: typeFilter);
    final activeFilters =
        (site != null ? 1 : 0) + (current.type != 'ALL' ? 1 : 0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: t.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: t.isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: t.page,
        body: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                // Dark: the header sits on the page, so only the cards
                // stand out (a lighter band looked like another card).
                color: t.isDark ? t.page : t.surface,
                border: Border(bottom: BorderSide(color: t.border)),
              ),
              child: SafeArea(
                bottom: false,
                child: _HomeHeader(
                  panelCount: panelsState.panels.length,
                  unreadCount: unreadCount,
                  initials: initials,
                  onNotifications: () => _openNotifications(panelsState.panels),
                  onAccount: _openAccount,
                ),
              ),
            ),
            Expanded(
              child: NotificationListener<UserScrollNotification>(
                onNotification: _onUserScroll,
                child: RefreshIndicator(
                  onRefresh: _onRefresh,
                  color: t.ink,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    // Scrolling the list closes the search keyboard.
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      if (panelsState.isLoading &&
                          panelsState.panels.isNotEmpty &&
                          !_isSwipeRefreshing)
                        SliverToBoxAdapter(
                          child: LinearProgressIndicator(
                            minHeight: 2,
                            color: t.brand,
                            backgroundColor: t.surfaceMuted,
                          ),
                        ),
                      if (_needsVendor)
                        SliverToBoxAdapter(
                          child: _VendorBanner(onTap: _openAddVendor),
                        ),
                      if (showSearch || canFilter || current.isActive)
                        SliverToBoxAdapter(
                          child: _SearchAndFilterBar(
                            controller: _searchController,
                            query: _searchQuery,
                            onChanged: (v) =>
                                setState(() => _searchQuery = v.trim()),
                            onClearSearch: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            showFilter: canFilter || current.isActive,
                            choice: current,
                            activeFilters: activeFilters,
                            onOpenFilter: () => _openFilter(
                              context,
                              sites: sites,
                              showType: showType,
                              current: current,
                            ),
                            onClearFilter: () =>
                                _applyFilter(const PanelFilterChoice()),
                          ),
                        ),
                      ..._buildContentSlivers(
                        context,
                        t: t,
                        panelsState: panelsState,
                        current: current,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: panelsState.panels.isEmpty
            ? null
            : AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: !_showAddCard
                    ? const SizedBox(width: double.infinity)
                    : Container(
                        decoration: BoxDecoration(
                          color: t.page,
                          border: Border(top: BorderSide(color: t.border)),
                        ),
                        child: SafeArea(
                          top: false,
                          minimum: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            AppSpacing.md,
                          ),
                          child: _AddDeviceCard(
                            onTap: () => _showPanelTypeDialog(context),
                          ),
                        ),
                      ),
              ),
      ),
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

  List<Widget> _buildContentSlivers(
    BuildContext context, {
    required AppTokens t,
    required PanelsState panelsState,
    required PanelFilterChoice current,
  }) {
    if (panelsState.isLoading && panelsState.panels.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateView.loading(message: 'Syncing your panels…'),
        ),
      ];
    }

    if (panelsState.loadFailed && panelsState.panels.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateView.error(
            title: 'Could not load panels',
            onRetry: _fetchPanels,
          ),
        ),
      ];
    }

    if (panelsState.panels.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateView.empty(
            icon: Icons.shield_outlined,
            title: 'No panels yet',
            message:
                'Add your first FogShield security device to monitor alerts and control it remotely.',
            actionLabel: 'Add new panel',
            onAction: () => _showPanelTypeDialog(context),
          ),
        ),
      ];
    }

    var filteredPanelList = panelsState.filtered(
      current.site,
      typeFilter: current.type,
    );
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filteredPanelList = filteredPanelList.where((p) {
        return p.siteName.toLowerCase().contains(q) ||
            p.panelName.toLowerCase().contains(q) ||
            p.pnlAccNo.toLowerCase().contains(q);
      }).toList();
    }

    if (filteredPanelList.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateView.empty(
            icon: Icons.filter_list_off_rounded,
            title: 'No panels here',
            message: _searchQuery.isNotEmpty
                ? 'No panel matches "$_searchQuery".'
                : 'No panel matches this filter.',
            actionLabel: 'Show all',
            onAction: _clearSearchAndFilters,
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        sliver: SliverList.builder(
          itemCount: filteredPanelList.length,
          itemBuilder: (context, index) =>
              PanelCard(panelData: filteredPanelList[index]),
        ),
      ),
    ];
  }

  void _showPanelTypeDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => const PanelTypeDialog());
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.panelCount,
    required this.unreadCount,
    required this.initials,
    required this.onNotifications,
    required this.onAccount,
  });

  final int panelCount;
  final int unreadCount;
  final String initials;
  final VoidCallback onNotifications;
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const ValueKey('home-header'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      color: t.surface,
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
              mainAxisSize: MainAxisSize.min,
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
          Badge(
            key: const ValueKey('notifications-badge'),
            isLabelVisible: unreadCount > 0,
            backgroundColor: t.brand,
            textColor: Colors.white,
            label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
            child: IconButton(
              key: const ValueKey('notifications-btn'),
              tooltip: 'Notifications',
              onPressed: onNotifications,
              style: IconButton.styleFrom(
                backgroundColor: t.surfaceMuted,
                fixedSize: const Size(38, 38),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
              icon: Icon(
                unreadCount > 0
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none_rounded,
                size: 20,
                color: t.ink,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Tooltip(
            message: 'Account',
            child: Material(
              color: t.ink,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('account-btn'),
                onTap: onAccount,
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: initials.isEmpty
                        ? Icon(
                            Icons.person_outline_rounded,
                            size: 20,
                            color: t.onInk,
                          )
                        : Text(
                            initials,
                            style: AppText.small.copyWith(
                              fontWeight: FontWeight.w700,
                              color: t.onInk,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Combined Search (~9/10 width) + compact Filter button (~1/10 width) row
/// placed directly above the panel cards.
class _SearchAndFilterBar extends StatelessWidget {
  const _SearchAndFilterBar({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClearSearch,
    required this.showFilter,
    required this.choice,
    required this.activeFilters,
    required this.onOpenFilter,
    required this.onClearFilter,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClearSearch;
  final bool showFilter;
  final PanelFilterChoice choice;
  final int activeFilters;
  final VoidCallback onOpenFilter;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(color: t.borderStrong),
    );
    final parts = [
      if (choice.site != null) choice.site!,
      if (choice.type == 'SR1') 'IP / GSM',
      if (choice.type == '4GCOM') '4G',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('panel-search-field'),
                  controller: controller,
                  onChanged: onChanged,
                  style: AppText.body.copyWith(color: t.ink, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Search site or panel…',
                    hintStyle: AppText.small.copyWith(color: t.muted),
                    filled: true,
                    fillColor: t.surface,
                    isDense: true,
                    constraints: const BoxConstraints(minHeight: 44),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: t.muted,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 38,
                      minHeight: 44,
                    ),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            key: const ValueKey('panel-search-clear'),
                            tooltip: 'Clear search',
                            onPressed: onClearSearch,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: t.muted,
                            ),
                          ),
                    border: edge,
                    enabledBorder: edge,
                    focusedBorder: edge.copyWith(
                      borderSide: BorderSide(color: t.ink, width: 1.4),
                    ),
                  ),
                ),
              ),
              if (showFilter) ...[
                const SizedBox(width: AppSpacing.sm),
                Badge(
                  key: const ValueKey('filter-badge'),
                  isLabelVisible: activeFilters > 0,
                  backgroundColor: t.brand,
                  textColor: Colors.white,
                  label: Text('$activeFilters'),
                  child: Tooltip(
                    message: 'Filter devices',
                    child: Material(
                      color: activeFilters > 0 ? t.ink : t.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: InkWell(
                        key: const ValueKey('filter-btn'),
                        onTap: onOpenFilter,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: activeFilters > 0 ? t.ink : t.borderStrong,
                            ),
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            size: 20,
                            color: activeFilters > 0 ? t.onInk : t.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (choice.isActive)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Row(
                key: const ValueKey('active-filter'),
                children: [
                  Icon(Icons.filter_list_rounded, size: 16, color: t.brand),
                  const SizedBox(width: 6),
                  Flexible(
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
                  const SizedBox(width: 4),
                  TextButton(
                    key: const ValueKey('filter-clear'),
                    onPressed: onClearFilter,
                    style: TextButton.styleFrom(
                      foregroundColor: t.brand,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                    ),
                    child: Text(
                      'Clear',
                      style: AppText.small.copyWith(
                        color: t.brand,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Fixed bottom card for adding another device.
class _AddDeviceCard extends StatelessWidget {
  const _AddDeviceCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      key: const ValueKey('add-panel-btn'),
      onTap: onTap,
      color: t.surface,
      borderColor: t.borderStrong,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 12,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: t.surfaceMuted,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(Icons.add_rounded, size: 20, color: t.ink),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Add new device',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title.copyWith(
                    color: t.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Pair a 4G or IP/GSM FogShield panel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: t.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Icon(Icons.chevron_right_rounded, size: 20, color: t.muted),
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
