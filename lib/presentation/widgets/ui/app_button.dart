import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

enum _ButtonKind { primary, secondary }

/// The app's one button (UI-2.2).
///
/// * [AppButton.primary]: ink fill, white text: the main action of a screen.
/// * [AppButton.secondary]: white with an outline: Back, Cancel, Retry.
///
/// Labels are shown in capitals. While [loading] is true the button shows a
/// spinner and can't be pressed again.
class AppButton extends StatelessWidget {
  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : _kind = _ButtonKind.primary;

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : _kind = _ButtonKind.secondary;

  /// Touch height for every button (Material minimum is 48).
  static const double height = 48;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  /// Full width when true; fits its label when false.
  final bool expand;
  final _ButtonKind _kind;

  static const _textStyle = TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.4,
  );

  @override
  Widget build(BuildContext context) {
    final primary = _kind == _ButtonKind.primary;
    final foreground = primary ? Colors.white : AppPalette.ink;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    final minimumSize = Size(expand ? double.infinity : 0, height);

    final child = loading
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );

    final pressed = loading ? null : onPressed;

    if (primary) {
      return FilledButton(
        onPressed: pressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppPalette.ink,
          foregroundColor: Colors.white,
          disabledBackgroundColor: loading ? AppPalette.ink : AppPalette.border,
          disabledForegroundColor: loading ? Colors.white : AppPalette.muted,
          minimumSize: minimumSize,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: shape,
          textStyle: _textStyle,
        ),
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: pressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.ink,
        disabledForegroundColor: AppPalette.muted,
        side: const BorderSide(color: AppPalette.borderStrong),
        minimumSize: minimumSize,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        shape: shape,
        textStyle: _textStyle,
      ),
      child: child,
    );
  }
}
