import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_fragment.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/input_controls_widget.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/output_controls_widget.dart';
import 'package:logger/logger.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../../core/responses/socket_repository.dart';
import '../../widgets/app_bar.dart';
import 'main_viewmodel.dart';
import 'control_choice_dialog.dart';
import 'sr1_toasts.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/screens/more_settings/more_settings.dart';
import 'package:fog_gen_new/presentation/widgets/control/control_layout.dart';

class MainScreen extends StatelessWidget {
  const MainScreen({super.key, required this.panelData});
  final PanelData panelData;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          MainViewModel(panel: panelData, socketRepository: SocketRepository()),
      child: _MainView(panelData: panelData),
    );
  }
}

class _MainView extends StatefulWidget {
  const _MainView({required this.panelData});
  final PanelData panelData;

  @override
  State<_MainView> createState() => _MainViewState();
}

class _MainViewState extends State<_MainView> {
  final log = Logger();
  PanelSR1ViewModel? _panelSR1ViewModel;
  Timer? _inactivityTimer;
  Timer? _warningTimer;
  late MainViewModel mainViewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      mainViewModel = Provider.of<MainViewModel>(context, listen: false);
      mainViewModel.addListener(_handleMainViewModelEvents);
    });
  }

  @override
  void dispose() {
    if (mounted) {
      final viewModel = mainViewModel;
      viewModel.removeListener(_handleMainViewModelEvents);
    }
    _panelSR1ViewModel?.removeListener(_handlePanelSR1ViewModelEvents);
    _panelSR1ViewModel?.dispose();
    super.dispose();
  }

  void _showToast(ToastSpec? spec) {
    if (spec == null || !mounted) return;
    toastification.show(
      context: context,
      type: spec.type,
      style: ToastificationStyle.fillColored,
      alignment: Alignment.center,
      title: Text(
        spec.title,
        style: const TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
      description: Text(
        spec.description,
        style: const TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w400,
        ),
      ),
      autoCloseDuration: const Duration(seconds: 4),
      showProgressBar: false,
      primaryColor: spec.primaryColor,
      icon: spec.icon != null ? Icon(spec.icon, color: Colors.white) : null,
    );
  }

  // ---------------- Event Handlers ----------------
  void _handleMainViewModelEvents() {
    if (!mounted) return;
    final viewModel = mainViewModel;

    if (viewModel.panelSR1ViewModel != _panelSR1ViewModel) {
      _panelSR1ViewModel?.removeListener(_handlePanelSR1ViewModelEvents);
      _panelSR1ViewModel = viewModel.panelSR1ViewModel;
      _panelSR1ViewModel?.addListener(_handlePanelSR1ViewModelEvents);
    }

    if (viewModel.event == MainViewEvent.none) return;

    log.d("Handling Main UI Event: ${viewModel.event.name}");

    switch (viewModel.event) {
      case MainViewEvent.dismissInactivityDialog:
        if (viewModel.isConnected) {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        }
        break;
      case MainViewEvent.showInactivityWarningDialog:
        _showInactivityWarningDialog();
        break;
      case MainViewEvent.showAlreadyConnectedDialog:
        _showAlreadyConnectedDialog();
        break;
      default:
        _showToast(toastForMainEvent(viewModel.event));
    }
    viewModel.resetEvent();

    _handleConnectionStateChange();
  }

  void _showAlreadyConnectedDialog() {
    final viewModel = mainViewModel;
    showDialog(
      context: context,
      builder: (_) => ControlChoiceDialog(
        title: "Connection Status",
        message: "This panel appears to be already connected.",
        actionLabel: "Force Disconnect",
        onAction: viewModel.forceDisconnectAndAllowReconnect,
      ),
    );
  }

  void _handlePanelSR1ViewModelEvents() {
    if (!mounted) return;
    if (_panelSR1ViewModel == null) return;
    final event = _panelSR1ViewModel!.event;
    if (event == PanelSR1ViewEvent.none) return;

    log.d("Handling Panel SR1 UI Event: ${event.name}");

    if (event == PanelSR1ViewEvent.showConnectionTimeout) {
      Provider.of<MainViewModel>(context, listen: false).disconnect();
    }
    _showToast(toastForPanelEvent(event, _panelSR1ViewModel!.eventData));
    _panelSR1ViewModel!.resetEvent();
  }

  void _handleConnectionStateChange() {
    if (!mounted) return;
    final viewModel = mainViewModel;

    if (viewModel.isConnected) {
      _resetInactivityTimer();
    } else {
      _inactivityTimer?.cancel();
      _warningTimer?.cancel();
    }
  }

  void _resetInactivityTimer() {
    final viewModel = mainViewModel;

    if (!viewModel.isConnected) return;

    _inactivityTimer?.cancel();
    _warningTimer?.cancel();

    _inactivityTimer = Timer(
      const Duration(minutes: 3),
      _showInactivityWarningDialog,
    );
  }

  void _showInactivityWarningDialog() {
    if (!mounted) return;

    final viewModel = mainViewModel;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => ControlChoiceDialog(
        title: "Session Timeout",
        message:
            "You were inactive for 3 minutes.\n\n"
            "You will be disconnected in 1 minute unless you stay connected.",
        actionLabel: "Stay Connected",
        onAction: viewModel.stayConnected,
      ),
    );
  }

  /// Closes the panel connection, then goes back to the screen that opened
  /// this one (Home), which keeps its list and scroll position.
  void _leave(BuildContext context) {
    final vm = Provider.of<MainViewModel>(context, listen: false);
    final wasConnected = vm.isConnected;
    vm.disconnect();
    if (wasConnected) {
      vm.socketRepository.stopAllActivity();
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MainViewModel>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _leave(context);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          Provider.of<MainViewModel>(
            context,
            listen: false,
          ).onUserInteraction();
        },
        child: Scaffold(
          backgroundColor: AppPalette.page,
          appBar: CustomAppBar(
            pageName: 'Dashboard',
            isFilter: false,
            isDash: false,
            isProfile: false,
            onBack: () => _leave(context),
          ),
          body: _buildDashboard(viewModel, context),
        ),
      ),
    );
  }

  ControlLink _link(MainViewModel vm) {
    if (vm.isForceCooldownActive) return ControlLink.waiting;
    if (vm.isConnecting) return ControlLink.connecting;
    if (vm.isConnected) return ControlLink.connected;
    return ControlLink.disconnected;
  }

  /// UI-2.4 layout, same as the G4 dashboard: header, STATUS / INPUTS /
  /// OUTPUTS, then LOGS · SETTINGS. The buttons send the same commands as
  /// before.
  Widget _buildDashboard(MainViewModel viewModel, BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        ControlHeader(
          siteName: viewModel.panel.siteName,
          panelName: viewModel.panel.panelName,
          link: _link(viewModel),
          onConnectToggle: () {
            if (viewModel.isConnected) {
              viewModel.disconnect();
              viewModel.socketRepository.stopAllActivity();
            } else {
              viewModel.connect();
            }
          },
          onSounderOff: () {
            HapticFeedback.lightImpact();
            viewModel.sendSounderOffAckCommand();
          },
        ),
        if (viewModel.isConnected && viewModel.isInitializing)
          const ControlLoading(message: 'Fetching latest status and controls…')
        else if (viewModel.isConnected)
          ChangeNotifierProvider.value(
            value: viewModel.panelSR1ViewModel!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ControlSection(
                  title: 'Status',
                  child: PanelSR1Fragment(isUserEvent: viewModel.isUserEvent),
                ),
                const ControlSection(
                  title: 'Inputs',
                  child: InputControlsWidget(),
                ),
                const ControlSection(
                  title: 'Outputs',
                  child: OutputControlsWidget(),
                ),
              ],
            ),
          )
        else
          const ControlOffline(),
        ControlFooter(
          onLogs: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => LogsScreen(panelData: viewModel.panel),
            ),
          ),
          onSettings: () => _openSettings(viewModel),
        ),
      ],
    );
  }

  /// Panel settings talk to the panel themselves, so the dashboard's live
  /// link is closed first (asked, when connected).
  Future<void> _openSettings(MainViewModel viewModel) async {
    if (viewModel.isConnected) {
      final ok = await showConfirmationDialog(
        context: context,
        title: 'Open settings?',
        message: 'This disconnects the dashboard from the panel first.',
        confirmText: 'OPEN',
        cancelText: 'CANCEL',
      );
      if (ok != true || !mounted) return;
      // Wait for the panel to get the disconnect packet (≤ 2 s); disconnect()
      // closes the socket itself afterwards, so settings start clean.
      await viewModel.disconnect();
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MoreSettingsScreen(panelData: viewModel.panel),
      ),
    );
  }
}
