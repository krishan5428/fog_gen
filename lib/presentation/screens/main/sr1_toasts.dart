import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:toastification/toastification.dart';

import 'main_viewmodel.dart';
import 'panel_sr1/panel_sr1_viewmodel.dart';

/// What the SR1 dashboard shows for a view-model event (UI-4.3). Pure
/// data, so the wording can be tested without a panel.
class ToastSpec {
  const ToastSpec({
    required this.type,
    required this.title,
    required this.description,
    this.primaryColor,
    this.icon,
  });

  final ToastificationType type;
  final String title;
  final String description;
  final Color? primaryColor;
  final IconData? icon;
}

const _commandFailed = ToastSpec(
  type: ToastificationType.error,
  title: 'Command Failed',
  description: 'The panel did not respond as expected. Please try again.',
);

const _sounderSilenced = ToastSpec(
  type: ToastificationType.info,
  title: 'SOUNDER SILENCED',
  description: 'The sounder has been turned off.',
  primaryColor: AppPalette.ink,
  icon: Icons.volume_off,
);

/// The toast for a [MainViewEvent], or null when it shows none.
ToastSpec? toastForMainEvent(MainViewEvent event) {
  switch (event) {
    case MainViewEvent.showConnectionFailedToast:
      return const ToastSpec(
        type: ToastificationType.error,
        title: 'Connection Failed',
        description:
            'Could not connect to the panel. Please check the network and try again.',
      );
    case MainViewEvent.showDisconnectedToast:
      return const ToastSpec(
        type: ToastificationType.warning,
        title: 'Disconnected',
        description: 'The device has been disconnected.',
      );
    case MainViewEvent.showNoSiteSelectedToast:
      return const ToastSpec(
        type: ToastificationType.info,
        title: 'No Selection',
        description: 'Please select a panel to connect.',
      );
    case MainViewEvent.showSounderOffSuccessToast:
      return _sounderSilenced;
    case MainViewEvent.showCommandFailedToast:
      return _commandFailed;
    default:
      return null;
  }
}

/// The toast for a [PanelSR1ViewEvent] (with its [data], if any), or null
/// when it shows none.
ToastSpec? toastForPanelEvent(
  PanelSR1ViewEvent event,
  Map<String, dynamic>? data,
) {
  switch (event) {
    case PanelSR1ViewEvent.showFoggerPulseSuccessToast:
      return const ToastSpec(
        type: ToastificationType.error,
        title: 'FOGGER TRIGGERED',
        description: 'Fogger command sent.',
        primaryColor: AppPalette.brand,
        icon: Icons.local_fire_department,
      );
    case PanelSR1ViewEvent.showConnectionTimeout:
      return const ToastSpec(
        type: ToastificationType.error,
        title: 'Connection Lost',
        description:
            'No response from panel for over 1 minute. Please check network or power.',
        primaryColor: AppPalette.ink,
        icon: Icons.wifi_off,
      );
    case PanelSR1ViewEvent.showFoggerTriggerSuccessToast:
      return const ToastSpec(
        type: ToastificationType.success,
        title: 'FOGGER TRIGGERED',
        description: 'Fogger pulse command sent successfully.',
        primaryColor: AppPalette.warning,
        icon: Icons.flare,
      );
    case PanelSR1ViewEvent.showAlarmResetSuccessToast:
      return const ToastSpec(
        type: ToastificationType.success,
        title: 'ALARM RESET',
        description: 'All alarms have been reset.',
        primaryColor: AppPalette.success,
        icon: Icons.check_circle,
      );
    case PanelSR1ViewEvent.showSounderToggleSuccessToast:
      return const ToastSpec(
        type: ToastificationType.warning,
        title: 'SOUNDER ACTIVATED',
        description: 'The sounder has been turned on.',
        primaryColor: AppPalette.inkSoft,
        icon: Icons.volume_up,
      );
    case PanelSR1ViewEvent.showSounderOffSuccessToast:
      return _sounderSilenced;
    case PanelSR1ViewEvent.showZoneToggleSuccessToast:
      if (data == null) return null;
      final zone = data['zoneNumber'];
      final status = data['enabled'] ? "ENABLED" : "DISABLED";
      return ToastSpec(
        type: ToastificationType.info,
        title: 'Zone Status Updated',
        description: zone == 2
            ? 'Fogger (Zone 2) has been $status.'
            : 'Fire Zone $zone has been $status.',
        primaryColor: AppPalette.inkSoft,
        icon: Icons.sensors,
      );
    case PanelSR1ViewEvent.showAdminStatusUpdatedToast:
      final bool isActivated = data?['activated'] ?? false;
      return ToastSpec(
        type: isActivated
            ? ToastificationType.success
            : ToastificationType.warning,
        title: isActivated ? 'Panel Activated' : 'Panel Deactivated',
        description: isActivated
            ? 'The panel has been activated.'
            : 'The panel has been deactivated.',
        primaryColor: isActivated ? AppPalette.success : AppPalette.warning,
        icon: isActivated ? Icons.security : Icons.lock_open,
      );
    case PanelSR1ViewEvent.showDateTimeSyncSuccessToast:
      return const ToastSpec(
        type: ToastificationType.success,
        title: 'Date & Time Synced',
        description: 'Panel clock is now synced with your device.',
        primaryColor: AppPalette.success,
      );
    case PanelSR1ViewEvent.showCommandFailedToast:
      return _commandFailed;
    case PanelSR1ViewEvent.showFoggerArmedToast:
      return const ToastSpec(
        type: ToastificationType.success,
        title: 'Fogger Activated',
        description: 'The fogger system is now activated.',
        primaryColor: AppPalette.success,
        icon: Icons.shield,
      );
    case PanelSR1ViewEvent.showFoggerDisarmedToast:
      return const ToastSpec(
        type: ToastificationType.error,
        title: 'Fogger Deactivated',
        description: 'The fogger system is now deactivated.',
        primaryColor: AppPalette.ink,
        icon: Icons.shield_outlined,
      );
    case PanelSR1ViewEvent.showExhaustFanOnToast:
      return const ToastSpec(
        type: ToastificationType.warning,
        title: 'Exhaust Fan ON',
        description: 'The exhaust fan has been activated.',
        primaryColor: AppPalette.success,
        icon: Icons.air,
      );
    case PanelSR1ViewEvent.showExhaustFanOffToast:
      return const ToastSpec(
        type: ToastificationType.info,
        title: 'Exhaust Fan OFF',
        description: 'The exhaust fan has been deactivated.',
        primaryColor: AppPalette.inkSoft,
        icon: Icons.air_outlined,
      );
    case PanelSR1ViewEvent.showFoggerNotActiveToast:
      return const ToastSpec(
        type: ToastificationType.warning,
        title: 'System Deactivated',
        description: 'Please activate the panel system to use this feature.',
        primaryColor: AppPalette.warning,
        icon: Icons.lock_outline,
      );
    case PanelSR1ViewEvent.showInputPulseSuccessToast:
      if (data == null) return null;
      final int inputNumber = data['inputNumber'];
      final (String title, IconData icon, Color color) = switch (inputNumber) {
        1 => ("Panic Alarm", Icons.crisis_alert, AppPalette.ink),
        2 => ("Fogger Status", Icons.shield, AppPalette.inkSoft),
        3 => ("Low Fluid Reset", Icons.invert_colors_on, AppPalette.ink),
        4 => ("System Error Reset", Icons.error, AppPalette.ink),
        _ => ("Input $inputNumber", Icons.input, AppPalette.inkSoft),
      };
      return ToastSpec(
        type: ToastificationType.info,
        title: '$title Pulsed',
        description: 'Pulse command sent successfully.',
        primaryColor: color,
        icon: icon,
      );
    default:
      return null;
  }
}
