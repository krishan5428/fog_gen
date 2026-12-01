import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import '../../../utils/responsive.dart';
import '../../../utils/snackbar_helper.dart';
import '../../cubit/panel/panel_cubit.dart';
import '../../dialog/panel_type.dart';
import '../../dialog/progress.dart';
import '../../widgets/app_bar.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/panel_item.dart';
import '../../../core/data/pojo/panel_data.dart';
import '../../../utils/navigation.dart';
import '../logs/logs_screen.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // This uses the global PanelCubit found via context
      context.read<PanelListViewModel>().initialLoad(context);
    });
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
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _N.page,
        drawer: const AppDrawer(),
        appBar: CustomAppBar(
          pageName: 'Home',
          isFilter: false,
          isDash: true,
          extraActions: [
            IconButton(
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: CustomAppBar.ink,
                size: 24,
              ),
              tooltip: 'Notifications',
              onPressed: () =>
                  _showEventHistory(context, viewModel.filteredPanelList),
            ),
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
            } else if (state is GetPanelsFailure) {
              vm.handleFailure();
              _completeRefresh();
              SnackBarHelper.showSnackBar(
                context,
                'Something went wrong! Please try again.',
              );
            }
          },
          child: _buildContent(context, viewModel, spacing),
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

/// Design N colours (minimal: greys + one brand accent).
class _N {
  static const page = Color(0xFFF7F7F8);
  static const ink = Color(0xFF17171A);
  static const muted = Color(0xFF6B7280);
  static const hairline = Color(0xFFECECEC);
}

/// Bell → "Event history": pick a panel to open its alert log (LogsScreen).
void _showEventHistory(BuildContext context, List<PanelData> panels) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Event history',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _N.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              panels.isEmpty
                  ? 'No panels yet.'
                  : 'Choose a panel to see its alerts.',
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13,
                color: _N.muted,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in panels)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        key: const ValueKey('history-panel'),
                        color: const Color(0xFFF4F5F7),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            CustomNavigation.instance.push(
                              context: context,
                              screen: LogsScreen(panelData: p),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.siteName.toUpperCase(),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: _N.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  p.panelName,
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                    color: _N.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
