import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import '../../../constants/app_colors.dart';
import '../../../utils/responsive.dart';
import '../../../utils/snackbar_helper.dart';
import '../../cubit/panel/panel_cubit.dart';
import '../../dialog/panel_type.dart';
import '../../dialog/progress.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/panel_item.dart';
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

    final topInset = MediaQuery.of(context).padding.top;
    final headerHeight = topInset + _Header.bodyHeight;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.homeBackground,
        drawer: const AppDrawer(),
        // Always reachable, whatever the list length.
        // White all the way down (under the home indicator too).
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 10,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: _GradientButton(
                text: 'ADD NEW PANEL',
                onPressed: () => _showPanelTypeDialog(context),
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
          // Dark header behind the top of the list; cards scroll over it.
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _Header(
                  height: headerHeight,
                  topInset: topInset,
                  panelCount: viewModel.filteredPanelList.length,
                ),
              ),
              // The list starts where the cards overlap the header, so the
              // header (menu) above it stays tappable.
              Positioned(
                top: headerHeight - _Header.overlap,
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildContent(context, viewModel, spacing, listTop: 0),
              ),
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
    double spacing, {
    required double listTop,
  }) {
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
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.colorAccent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tap ADD NEW PANEL below to add your first FogShield device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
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
      color: AppColors.colorPrimary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, listTop, 16, 8),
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

/// Modern header in place of an app bar: one gradient block from under the
/// status bar — menu, logo and "Home" on top, then "Your Panels" and the
/// panel count. Cards overlap its rounded bottom by [overlap].
class _Header extends StatelessWidget {
  const _Header({
    required this.height,
    required this.topInset,
    required this.panelCount,
  });

  final double height;
  final double topInset;
  final int panelCount;

  /// Height below the status bar.
  static const double bodyHeight = 164;
  static const double overlap = 30;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: EdgeInsets.fromLTRB(8, topInset + 4, 20, 0),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.homeGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: () => Scaffold.of(context).openDrawer(),
                tooltip: 'Menu',
              ),
              Image.asset(
                'assets/images/logo.png',
                width: 56,
                height: 30,
                fit: BoxFit.contain,
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Home',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  'Your Panels',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brandRed.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    panelCount == 1 ? '1 panel' : '$panelCount panels',
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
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

/// Full-width button in the header gradient (ADD NEW PANEL).
class _GradientButton extends StatelessWidget {
  const _GradientButton({required this.text, required this.onPressed});

  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: AppColors.homeGradient),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandRedDark.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: SizedBox(
            height: 50,
            child: Center(
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
