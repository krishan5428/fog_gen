import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import '../../../utils/snackbar_helper.dart';
import '../../cubit/panel/panel_cubit.dart';
import '../../cubit/vendor/vendor_cubit.dart';
import '../../../utils/auth_helper.dart';
import '../add_vendor.dart';
import '../../dialog/panel_type.dart';
import '../../dialog/progress.dart';
import '../../widgets/app_bar.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/panel_item.dart';
import '../../../core/data/pojo/panel_data.dart';
import '../logs/logs_screen.dart';
import '../notifications/notifications_screen.dart';
import '../../../core/notifications/push_tap.dart';
import '../../../core/notifications/alert_inbox.dart';
import '../../../core/notifications/notification_manager.dart';
import 'panel_list_view_model.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

class PanelListPage extends StatelessWidget {
  const PanelListPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Only inject the View Model.
    // PanelCubit will be found automatically from the global provider in main.dart.
    return ChangeNotifierProvider(
      create: (_) => PanelListViewModel(),
      child: const PanelListUI(),
    );
  }
}

class PanelListUI extends StatefulWidget {
  const PanelListUI({super.key});

  @override
  State<PanelListUI> createState() => _PanelListUIState();
}

class _PanelListUIState extends State<PanelListUI> with WidgetsBindingObserver {
  Completer<void>? _refreshCompleter;
  bool _isSwipeRefreshing = false;

  /// Some list is shown (maybe only the copy saved on the phone).
  bool _listReady = false;

  /// The server has answered (or failed), so a panel missing from the list
  /// really isn't this user's.
  bool _listFinal = false;

  /// The server says this user has no vendor yet (they skipped that step).
  bool _needsVendor = false;

  /// Newest alert per panel account number, for the cards' "Last alert".
  Map<String, AlertItem> _lastAlerts = const {};

  @override
  void initState() {
    super.initState();
    PushTap.changes.addListener(_openTappedPush);
    WidgetsBinding.instance.addObserver(this);
    AlertInbox.changes.addListener(_loadLocalAlerts);
    unawaited(_loadAlerts());
    unawaited(_checkVendor());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // This uses the global PanelCubit found via context
      context.read<PanelListViewModel>().initialLoad(context);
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
    if (state == AppLifecycleState.resumed) unawaited(_loadAlerts());
  }

  Future<void> _loadAlerts() async {
    final snapshot = await NotificationManager.instance.loadInbox();
    final latest = AlertInbox.latestByPanel(snapshot.items);
    if (mounted) setState(() => _lastAlerts = latest);
  }

  Future<void> _loadLocalAlerts() async {
    final items = await AlertInbox.list();
    final latest = AlertInbox.latestByPanel(items);
    if (mounted) setState(() => _lastAlerts = latest);
  }

  /// Shows the "Add your vendor" banner only when the server confirms there
  /// is no vendor. A vendor saved on the phone, or no answer from the
  /// server, means no banner (never nag on a guess).
  Future<void> _checkVendor() async {
    if (await SharedPreferenceHelper.getVendorData() != null) return;
    final userId = await SharedPreferenceHelper.getUserId();
    if (userId == null || !mounted) return;
    final repo = context.read<VendorCubit>().vendorRepo;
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
    final panels = context.read<PanelListViewModel>().allPanels;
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

    // Trigger the data fetch
    context.read<PanelListViewModel>().fetchPanels(context);

    // Keep spinner active until data returns
    return _refreshCompleter!.future;
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PanelListViewModel>();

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
            _NotificationBell(panels: viewModel.allPanels),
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
        // Listen to the global PanelCubit state changes
        body: BlocListener<PanelCubit, PanelState>(
          listener: (context, state) {
            final vm = context.read<PanelListViewModel>();

            if (state is PanelLoading) {
              vm.handleLoading();
              if (!_isSwipeRefreshing) {
                ProgressDialog.show(
                  context,
                  message: 'Getting updated Panel Data ready',
                );
              }
            } else {
              if (!_isSwipeRefreshing) {
                ProgressDialog.dismiss(context);
              }
            }

            if (state is GetPanelsSuccess) {
              vm.handleSuccess(context, state.panelsData);
              _completeRefresh();
              _listReady = true;
              if (state.fromServer) _listFinal = true;
              _openTappedPush();
            } else if (state is GetPanelsFailure) {
              vm.handleFailure();
              _completeRefresh();
              SnackBarHelper.showSnackBar(
                context,
                'Something went wrong! Please try again.',
              );
              _listReady = true;
              _listFinal = true;
              _openTappedPush();
            }
          },
          child: Column(
            children: [
              if (_needsVendor) _VendorBanner(onTap: _openAddVendor),
              Expanded(child: _buildContent(context, viewModel)),
            ],
          ),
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

  Widget _buildContent(BuildContext context, PanelListViewModel vm) {
    // 1. Handle Failure
    if (vm.loadFailed) {
      return StateView.error(
        title: 'Could not load panels',
        onRetry: () => vm.fetchPanels(context),
        onRefresh: _onRefresh,
      );
    }

    // 2. No panels at all
    if (vm.allPanels.isEmpty) {
      return StateView.empty(
        icon: Icons.shield_outlined,
        title: 'No panels yet',
        message:
            'Tap "Add new panel" below to add your first FogShield device.',
        onRefresh: _onRefresh,
      );
    }

    final sites = vm.sites;
    return Column(
      children: [
        if (sites.length > 1)
          _SiteChips(
            sites: sites,
            selected: vm.siteFilter,
            onSelected: vm.setSite,
          ),
        Expanded(
          // 3. A filter hides every panel
          child: vm.filteredPanelList.isEmpty
              ? StateView.empty(
                  title: 'No panels here',
                  message: 'No panel matches this filter.',
                  actionLabel: 'Show all',
                  onAction: vm.clearFilters,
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
                      for (final panel in vm.filteredPanelList)
                        PanelCard(
                          panelData: panel,
                          lastAlert: _lastAlerts[panel.pnlAccNo.trim()],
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
class _NotificationBell extends StatefulWidget {
  const _NotificationBell({required this.panels});

  final List<PanelData> panels;

  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell>
    with WidgetsBindingObserver {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AlertInbox.changes.addListener(_refreshLocal);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AlertInbox.changes.removeListener(_refreshLocal);
    super.dispose();
  }

  // Pushes that came in while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final snapshot = await NotificationManager.instance.loadInbox();
    if (mounted && snapshot.unreadCount != _unread) {
      setState(() => _unread = snapshot.unreadCount);
    }
  }

  Future<void> _refreshLocal() async {
    final n = await AlertInbox.unreadCount();
    if (mounted && n != _unread) {
      setState(() => _unread = n);
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotificationsScreen(panels: widget.panels),
      ),
    );
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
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
          onPressed: _open,
        ),
        if (_unread > 0)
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
                  _unread > 99 ? '99+' : '$_unread',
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
