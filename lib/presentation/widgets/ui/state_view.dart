import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/app_button.dart';

enum _StateKind { loading, empty, error }

/// The one loading / empty / error view every list uses (UI-2.2): Home,
/// Notifications, Logs, Vendor.
///
/// Give [onRefresh] on lists that support pull-to-refresh: the view then
/// scrolls so the gesture still works when there is nothing to show.
class StateView extends StatelessWidget {
  const StateView.loading({super.key, this.message})
    : _kind = _StateKind.loading,
      title = null,
      icon = null,
      onRetry = null,
      onRefresh = null,
      actionLabel = null,
      onAction = null;

  const StateView.empty({
    super.key,
    required String this.title,
    this.message,
    this.icon,
    this.onRefresh,
    this.actionLabel,
    this.onAction,
  }) : _kind = _StateKind.empty,
       onRetry = null;

  const StateView.error({
    super.key,
    String this.title = 'Something went wrong',
    this.message = 'Check your internet connection and try again.',
    required VoidCallback this.onRetry,
    this.onRefresh,
  }) : _kind = _StateKind.error,
       icon = Icons.error_outline,
       actionLabel = null,
       onAction = null;

  final _StateKind _kind;
  final String? title;
  final String? message;
  final IconData? icon;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;

  /// Optional button on an empty view (e.g. "Show all" to clear a filter).
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.xl,
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: _children()),
      ),
    );

    final refresh = onRefresh;
    if (refresh == null) return content;
    return RefreshIndicator(
      onRefresh: refresh,
      color: AppPalette.ink,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: content,
          ),
        ),
      ),
    );
  }

  List<Widget> _children() {
    if (_kind == _StateKind.loading) {
      return [
        const CircularProgressIndicator(color: AppPalette.ink),
        if (message != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppPalette.muted),
          ),
        ],
      ];
    }
    final error = _kind == _StateKind.error;
    return [
      if (icon != null) ...[
        Icon(
          icon,
          size: 48,
          color: error ? AppPalette.danger : AppPalette.borderStrong,
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      Text(
        title!,
        textAlign: TextAlign.center,
        style: AppText.heading.copyWith(fontSize: 17),
      ),
      if (message != null) ...[
        const SizedBox(height: 6),
        Text(
          message!,
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(fontSize: 13, color: AppPalette.muted),
        ),
      ],
      if (error) ...[
        const SizedBox(height: AppSpacing.lg),
        AppButton.secondary(label: 'Retry', onPressed: onRetry, expand: false),
      ],
      if (actionLabel != null) ...[
        const SizedBox(height: AppSpacing.lg),
        AppButton.secondary(
          label: actionLabel!,
          onPressed: onAction,
          expand: false,
        ),
      ],
    ];
  }
}
