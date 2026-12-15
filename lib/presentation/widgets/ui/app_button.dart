import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

enum _ButtonKind { primary, secondary, brand, tonal }

/// The app's shared button set (flagship UI kit).
///
/// * [AppButton.primary]: high-contrast primary fill (`ink` in light, crisp light in dark).
/// * [AppButton.brand]: security crimson fill for critical actions (e.g. Trigger Fogger).
/// * [AppButton.secondary]: outlined button for Back, Cancel, Retry.
/// * [AppButton.tonal]: soft tinted surface button for secondary dashboard actions.
///
/// While [loading] is true the button shows a spinner and ignores taps.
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

  const AppButton.brand({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : _kind = _ButtonKind.brand;

  const AppButton.tonal({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : _kind = _ButtonKind.tonal;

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
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.4,
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    final minimumSize = Size(expand ? double.infinity : 0, height);
    final pressed = loading ? null : onPressed;

    final (Color bg, Color fg) = switch (_kind) {
      _ButtonKind.primary => (t.ink, t.onInk),
      _ButtonKind.brand => (t.brand, Colors.white),
      _ButtonKind.tonal => (t.surfaceMuted, t.ink),
      _ButtonKind.secondary => (t.surface, t.ink),
    };

    final child = loading
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        // A long label shrinks a little to fit instead of ending in "…".
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );

    if (_kind == _ButtonKind.secondary) {
      return OutlinedButton(
        onPressed: pressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledForegroundColor: t.muted,
          side: BorderSide(color: t.borderStrong),
          minimumSize: minimumSize,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: shape,
          textStyle: _textStyle,
        ),
        child: child,
      );
    }

    return FilledButton(
      onPressed: pressed,
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        disabledBackgroundColor: loading ? bg : t.border,
        disabledForegroundColor: loading ? fg : t.muted,
        elevation: 0,
        minimumSize: minimumSize,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        shape: shape,
        textStyle: _textStyle,
      ),
      child: child,
    );
  }
}
