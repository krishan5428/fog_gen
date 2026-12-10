import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

/// UI-2.4: the one control layout both panel dashboards use (SR1 over the
/// local/IP socket, G4 over MQTT):
///
///   [ControlHeader]  site, panel, link state, Sounder off, Connect
///   [ControlSection] STATUS · INPUTS · OUTPUTS (same order on both)
///   [ControlFooter]  LOGS · SETTINGS
///
/// These widgets only lay things out; every button calls back into the
/// screen, which keeps sending exactly the commands it sent before.

/// Where the dashboard's link to the panel stands.
enum ControlLink { connected, connecting, reconnecting, waiting, disconnected }

class ControlHeader extends StatelessWidget {
  const ControlHeader({
    super.key,
    required this.siteName,
    required this.panelName,
    required this.link,
    required this.onConnectToggle,
    this.onSounderOff,
  });

  final String siteName;
  final String panelName;
  final ControlLink link;

  /// Connect when disconnected, disconnect when connected. Ignored while
  /// connecting / reconnecting / waiting.
  final VoidCallback? onConnectToggle;

  /// Hidden when null (e.g. G4 communicators have no sounder).
  final VoidCallback? onSounderOff;

  bool get _busy =>
      link == ControlLink.connecting || link == ControlLink.reconnecting;

  @override
  Widget build(BuildContext context) {
    final connectLabel = switch (link) {
      ControlLink.connected => 'Disconnect',
      ControlLink.waiting => 'Waiting…',
      _ => 'Connect',
    };
    final canToggle = !_busy && link != ControlLink.waiting;

    return AppCard(
      key: const ValueKey('control-header'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      siteName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.heading,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      panelName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.small.copyWith(color: AppPalette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ControlLinkBadge(link: link),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              if (onSounderOff != null) ...[
                Expanded(
                  child: AppButton.secondary(
                    label: 'Sounder off',
                    icon: Icons.volume_off,
                    onPressed: onSounderOff,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: AppButton.primary(
                  key: const ValueKey('connect-toggle'),
                  label: connectLabel,
                  icon: link == ControlLink.connected
                      ? Icons.link_off
                      : Icons.link,
                  loading: _busy,
                  onPressed: canToggle ? onConnectToggle : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dot + word for the link: CONNECTED (green), CONNECTING / RECONNECTING
/// (amber), WAITING (grey), DISCONNECTED (red).
class ControlLinkBadge extends StatelessWidget {
  const ControlLinkBadge({super.key, required this.link});

  final ControlLink link;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (link) {
      ControlLink.connected => ('CONNECTED', AppPalette.success),
      ControlLink.connecting => ('CONNECTING', AppPalette.warning),
      ControlLink.reconnecting => ('RECONNECTING', AppPalette.warning),
      ControlLink.waiting => ('WAITING', AppPalette.muted),
      ControlLink.disconnected => ('DISCONNECTED', AppPalette.danger),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: AppText.caption.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

/// A titled block of the dashboard: capital label, then a white card.
class ControlSection extends StatelessWidget {
  const ControlSection({
    super.key,
    required this.title,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  final String title;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title),
        AppCard(padding: padding, child: child),
      ],
    );
  }
}

/// LOGS and SETTINGS, side by side, at the bottom of both dashboards.
class ControlFooter extends StatelessWidget {
  const ControlFooter({
    super.key,
    required this.onLogs,
    required this.onSettings,
  });

  final VoidCallback onLogs;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Row(
        children: [
          Expanded(
            child: AppButton.secondary(
              label: 'Logs',
              icon: Icons.history,
              onPressed: onLogs,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppButton.secondary(
              label: 'Settings',
              icon: Icons.settings_outlined,
              onPressed: onSettings,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown under the header while the dashboard has no live data
/// (disconnected or the link failed).
class ControlOffline extends StatelessWidget {
  const ControlOffline({
    super.key,
    this.title = 'Panel disconnected',
    this.message = 'Press Connect to see its status and controls.',
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xxl,
        ),
        child: Column(
          children: [
            const Icon(
              Icons.link_off,
              size: 40,
              color: AppPalette.borderStrong,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: AppText.title, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: AppPalette.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Spinner + line under the header while data is on its way.
class ControlLoading extends StatelessWidget {
  const ControlLoading({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: StateView.loading(message: message),
    );
  }
}
