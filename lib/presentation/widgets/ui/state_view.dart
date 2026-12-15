import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/app_button.dart';

enum _StateKind { loading, empty, error }

/// The one loading / empty / error view every list uses: Home,
/// Notifications, Logs, Vendor.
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
    final t = context.tokens;
    final content = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.xl,
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: _children(t)),
      ),
    );

    final refresh = onRefresh;
    if (refresh == null) return content;
    return RefreshIndicator(
      onRefresh: refresh,
      color: t.ink,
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

  List<Widget> _children(AppTokens t) {
    if (_kind == _StateKind.loading) {
      return [
        CircularProgressIndicator(color: t.ink, strokeWidth: 2.5),
        if (message != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: t.muted),
          ),
        ],
      ];
    }
    final error = _kind == _StateKind.error;
    return [
      if (icon != null) ...[
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: error ? t.dangerTint : t.surfaceMuted,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 32, color: error ? t.danger : t.muted),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
      Text(
        title!,
        textAlign: TextAlign.center,
        style: AppText.heading.copyWith(fontSize: 17, color: t.ink),
      ),
      if (message != null) ...[
        const SizedBox(height: 6),
        Text(
          message!,
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(
            fontSize: 13.5,
            height: 1.4,
            color: t.muted,
          ),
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
