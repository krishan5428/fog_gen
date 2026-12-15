import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

/// Shared control console layout used by both SR1 and G4 dashboards:
///
///   [ControlHeader]  site, panel, link pill, Sounder off, Connect
///   [ControlSection] STATUS · INPUTS · OUTPUTS
///   [ControlFooter]  LOGS · SETTINGS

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
    final t = context.tokens;
    final connectLabel = switch (link) {
      ControlLink.connected => 'Disconnect',
      ControlLink.waiting => 'Waiting…',
      _ => 'Connect',
    };
    final canToggle = !_busy && link != ControlLink.waiting;
    final isConnected = link == ControlLink.connected;

    return AppCard(
      key: const ValueKey('control-header'),
      borderColor: isConnected ? t.success.withValues(alpha: 0.35) : t.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isConnected ? t.successTint : t.surfaceMuted,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  isConnected ? Icons.sensors_rounded : Icons.shield_outlined,
                  size: 21,
                  color: isConnected ? t.success : t.ink,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      siteName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.heading.copyWith(color: t.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      panelName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.small.copyWith(color: t.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ControlLinkBadge(link: link),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              if (onSounderOff != null) ...[
                Expanded(
                  child: AppButton.secondary(
                    label: 'Sounder off',
                    icon: Icons.volume_off_rounded,
                    onPressed: onSounderOff,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: AppButton.primary(
                  key: const ValueKey('connect-toggle'),
                  label: connectLabel,
                  icon: isConnected
                      ? Icons.link_off_rounded
                      : Icons.link_rounded,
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

/// Pill badge for the link: CONNECTED (green), CONNECTING / RECONNECTING
/// (amber), WAITING (grey), DISCONNECTED (red).
class ControlLinkBadge extends StatelessWidget {
  const ControlLinkBadge({super.key, required this.link});

  final ControlLink link;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (text, fg, bg) = switch (link) {
      ControlLink.connected => ('CONNECTED', t.success, t.successTint),
      ControlLink.connecting => ('CONNECTING', t.warning, t.warningTint),
      ControlLink.reconnecting => ('RECONNECTING', t.warning, t.warningTint),
      ControlLink.waiting => ('WAITING', t.muted, t.surfaceMuted),
      ControlLink.disconnected => ('DISCONNECTED', t.danger, t.dangerTint),
    };
    return StatusPill(
      label: text,
      foreground: fg,
      background: bg,
      showDot: true,
    );
  }
}

/// A titled block of the dashboard: capital label, then an elevated card.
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
              icon: Icons.history_rounded,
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

/// Shown under the header while the dashboard has no live data.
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
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xxl,
        ),
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: t.surfaceMuted,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.link_off_rounded, size: 28, color: t.muted),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: AppText.title.copyWith(color: t.ink),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: t.muted),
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
