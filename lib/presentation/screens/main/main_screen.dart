import 'package:flutter/material.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_fragment.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_viewmodel.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/input_controls_widget.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/output_controls_widget.dart';
import 'package:fog_gen_new/presentation/screens/more_settings/more_settings.dart';
import 'package:fog_gen_new/presentation/widgets/control/control_layout.dart';
import 'package:logger/logger.dart';

import '../../widgets/app_bar.dart';
import 'control_choice_dialog.dart';
import 'main_viewmodel.dart';
import 'sr1_toasts.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key, required this.panelData});
  final PanelData panelData;

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  final log = Logger();

  /// The open "Session Timeout" dialog, so it can be closed when the panel
  /// disconnects (it must not stay saying "disconnected in 1 minute").
  BuildContext? _inactivityDialog;

  void _closeInactivityDialog() {
    final dialog = _inactivityDialog;
    _inactivityDialog = null;
    if (dialog != null && dialog.mounted) Navigator.of(dialog).pop();
  }

  void _showToast(ToastSpec? spec) {
    if (spec == null || !mounted) return;
    ToastHelper.show(
      context,
      spec.description,
      type: spec.type,
      title: spec.title,
      color: spec.primaryColor,
      icon: spec.icon,
      duration: const Duration(seconds: 4),
    );
  }

  void _handleMainEvent(MainState next) {
    if (!mounted || next.event == MainViewEvent.none) return;

    log.d("Handling Main UI Event: ${next.event.name}");

    switch (next.event) {
      case MainViewEvent.dismissInactivityDialog:
        _closeInactivityDialog();
        break;
      case MainViewEvent.showInactivityWarningDialog:
        _showInactivityWarningDialog();
        break;
      case MainViewEvent.showAlreadyConnectedDialog:
        _showAlreadyConnectedDialog();
        break;
      default:
        _showToast(toastForMainEvent(next.event));
    }

    ref.read(mainProvider(widget.panelData).notifier).resetEvent();
  }

  void _showAlreadyConnectedDialog() {
    showDialog(
      context: context,
      builder: (_) => ControlChoiceDialog(
        title: "Connection Status",
        message: "This panel appears to be already connected.",
        actionLabel: "Force Disconnect",
        onAction: () => ref
            .read(mainProvider(widget.panelData).notifier)
            .forceDisconnectAndAllowReconnect(),
      ),
    );
  }

  void _showInactivityWarningDialog() {
    if (!mounted || _inactivityDialog != null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        _inactivityDialog = dialogContext;
        return ControlChoiceDialog(
          title: "Session Timeout",
          message:
              "You were inactive for 3 minutes.\n\n"
              "You will be disconnected in 1 minute unless you stay connected.",
          actionLabel: "Stay Connected",
          onAction: () =>
              ref.read(mainProvider(widget.panelData).notifier).stayConnected(),
        );
      },
    ).whenComplete(() => _inactivityDialog = null);
  }

  /// Closes the panel connection, then goes back to the screen that opened
  /// this one (Home), which keeps its list and scroll position.
  void _leave(BuildContext context) {
    ref.read(mainProvider(widget.panelData).notifier).disconnect();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final mainState = ref.watch(mainProvider(widget.panelData));
    final notifier = ref.read(mainProvider(widget.panelData).notifier);

    ref.listen<MainState>(mainProvider(widget.panelData), (prev, next) {
      // Disconnected (timeout or any other reason): the warning is over.
      if (prev?.isConnected == true && !next.isConnected) {
        _closeInactivityDialog();
      }
      if (next.eventSeq != prev?.eventSeq && next.event != MainViewEvent.none) {
        _handleMainEvent(next);
      }
    });

    final activeSocket = mainState.activeSocketRepository;
    if (activeSocket != null) {
      ref.listen<PanelSR1State>(panelSR1Provider(activeSocket), (prev, next) {
        if (!mounted ||
            next.eventSeq == prev?.eventSeq ||
            next.event == PanelSR1ViewEvent.none) {
          return;
        }
        log.d("Handling Panel SR1 UI Event: ${next.event.name}");
        if (next.event == PanelSR1ViewEvent.showConnectionTimeout) {
          notifier.disconnect();
        }
        _showToast(toastForPanelEvent(next.event, next.eventData));
        ref.read(panelSR1Provider(activeSocket).notifier).resetEvent();
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _leave(context);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: notifier.onUserInteraction,
        child: Scaffold(
          backgroundColor: context.tokens.page,
          appBar: CustomAppBar(
            pageName: 'Dashboard',
            isFilter: false,
            isProfile: false,
            onBack: () => _leave(context),
          ),
          body: _buildDashboard(mainState, notifier, context),
        ),
      ),
    );
  }

  ControlLink _link(MainState state) {
    if (state.isForceCooldownActive) return ControlLink.waiting;
    if (state.isConnecting) return ControlLink.connecting;
    if (state.isConnected) return ControlLink.connected;
    return ControlLink.disconnected;
  }

  /// UI-2.4 layout, same as the G4 dashboard: header, STATUS / INPUTS /
  /// OUTPUTS, then LOGS · SETTINGS. The buttons send the same commands as
  /// before.
  Widget _buildDashboard(
    MainState mainState,
    MainNotifier notifier,
    BuildContext context,
  ) {
    final activeSocket = mainState.activeSocketRepository;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        ControlHeader(
          siteName: mainState.panel.siteName,
          panelName: mainState.panel.panelName,
          link: _link(mainState),
          onConnectToggle: () {
            if (mainState.isConnected) {
              notifier.disconnect();
            } else {
              notifier.connect();
            }
          },
          onSounderOff: () {
            HapticFeedback.lightImpact();
            notifier.sendSounderOffAckCommand();
          },
        ),
        if (mainState.isConnected && mainState.isInitializing)
          const ControlLoading(message: 'Fetching latest status and controls…')
        else if (mainState.isConnected && activeSocket != null)
          ProviderScope(
            overrides: [
              currentSr1SocketProvider.overrideWithValue(activeSocket),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ControlSection(
                  title: 'Status',
                  child: PanelSR1Fragment(isUserEvent: mainState.isUserEvent),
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
              builder: (_) => LogsScreen(panelData: mainState.panel),
            ),
          ),
          onSettings: () => _openSettings(mainState, notifier),
        ),
      ],
    );
  }

  /// Panel settings talk to the panel themselves, so the dashboard's live
  /// link is closed first (asked, when connected).
  Future<void> _openSettings(MainState mainState, MainNotifier notifier) async {
    if (mainState.isConnected) {
      final ok = await showConfirmationDialog(
        context: context,
        title: 'Open settings?',
        message: 'This disconnects the dashboard from the panel first.',
        confirmText: 'OPEN',
        cancelText: 'CANCEL',
      );
      if (ok != true || !mounted) return;
      // Wait for the panel to get the disconnect packet (≤ 2 s); disconnect()
      // closes the socket itself afterwards, so settings start clean. No
      // "Disconnected" toast: the user is opening settings, not leaving.
      await notifier.disconnect(notify: false);
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MoreSettingsScreen(panelData: mainState.panel),
      ),
    );
  }
}
