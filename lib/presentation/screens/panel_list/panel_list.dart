import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import '../../../utils/responsive.dart';
import '../../../utils/snackbar_helper.dart';
import '../../cubit/panel/panel_cubit.dart';
import '../../cubit/vendor/vendor_cubit.dart';
import '../../../utils/auth_helper.dart';
import '../add_vendor.dart';
import '../../dialog/panel_type.dart';
import '../../dialog/progress.dart';
import '../../widgets/app_bar.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/panel_item.dart';
import '../../../core/data/pojo/panel_data.dart';
import '../../../utils/navigation.dart';
import '../logs/logs_screen.dart';
import '../notifications/notifications_screen.dart';
import '../../../core/notifications/push_tap.dart';
import '../../../constants/app_colors.dart';
import '../../../core/notifications/alert_inbox.dart';
import 'panel_list_view_model.dart';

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

class _PanelListUIState extends State<PanelListUI> {
  Completer<void>? _refreshCompleter;
  bool _isSwipeRefreshing = false;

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
    unawaited(_checkVendor());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // This uses the global PanelCubit found via context
      context.read<PanelListViewModel>().initialLoad(context);
    });
  }

  @override
  void dispose() {
    PushTap.changes.removeListener(_openTappedPush);
    super.dispose();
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
    final added = await CustomNavigation.instance.push<bool>(
      context: context,
      screen: const AddVendorPage(),
    );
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
    CustomNavigation.instance.push(
      context: context,
      screen: panel != null
          ? LogsScreen(panelData: panel)
          : NotificationsScreen(panels: panels),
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
    final spacing = Responsive.spacingBwtView(context);
    final viewModel = context.watch<PanelListViewModel>();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _N.page,
        drawer: const AppDrawer(),
        appBar: CustomAppBar(
          pageName: 'Home',
          isFilter: false,
          isDash: true,
          extraActions: [
            _NotificationBell(panels: viewModel.filteredPanelList),
          ],
        ),
        // Always reachable, whatever the list length; white to the bottom.
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: _N.hairline)),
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
                    backgroundColor: _N.ink,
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
              Expanded(child: _buildContent(context, viewModel, spacing)),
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

  Widget _buildContent(
    BuildContext context,
    PanelListViewModel vm,
    double spacing,
  ) {
    // 1. Handle Failure
    if (vm.loadFailed) {
      return RefreshIndicator(
        onRefresh: _onRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.8,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Failed to load panel data.',
                    style: TextStyle(fontSize: 16, color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: spacing * 30,
                    child: CustomButton(
                      buttonText: 'RETRY LOADING',
                      borderRadius: 12,
                      onPressed: () => vm.fetchPanels(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // 2. Handle Empty List
    if (vm.filteredPanelList.isEmpty) {
      return RefreshIndicator(
        onRefresh: _onRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.8,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'No panels yet',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _N.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tap "Add new panel" below to add your first FogShield device.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 13,
                        color: _N.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 3. Handle Main Content
    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: _N.ink,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        children: [
          ...vm.filteredPanelList.map((panel) => PanelCard(panelData: panel)),
        ],
      ),
    );
  }

  void _showPanelTypeDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => const PanelTypeDialog());
  }
}

/// "Add your vendor" reminder at the top of Home, for users who skipped the
/// vendor step. Tap → Add Vendor.
class _VendorBanner extends StatelessWidget {
  const _VendorBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.litePrimary,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: const [
            Icon(Icons.storefront_outlined, color: AppColors.colorPrimary),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Add your vendor so we know who installs and services '
                'your panels.',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13,
                  color: _N.ink,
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
                color: AppColors.colorPrimary,
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.colorPrimary),
          ],
        ),
      ),
    ),
  );
}

/// Design N colours (minimal: greys + one brand accent).
class _N {
  static const page = Color(0xFFF7F7F8);
  static const ink = Color(0xFF17171A);
  static const muted = Color(0xFF6B7280);
  static const hairline = Color(0xFFECECEC);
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
    AlertInbox.changes.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AlertInbox.changes.removeListener(_refresh);
    super.dispose();
  }

  // Pushes that came in while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final n = await AlertInbox.unreadCount();
    if (mounted && n != _unread) setState(() => _unread = n);
  }

  Future<void> _open() async {
    await CustomNavigation.instance.push(
      context: context,
      screen: NotificationsScreen(panels: widget.panels),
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
                    color: AppColors.colorPrimary,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
