import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// The app's shared text field (flagship UI kit). Works inside a [Form]
/// ([validator]) and standalone ([errorText]).
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.errorText,
    this.keyboardType = TextInputType.text,
    this.maxLength,
    this.maxLines = 1,
    this.inputFormatters,
    this.validator,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.showCounter = false,
    this.textInputAction,
    this.onSubmitted,
  });

  /// Digits with a dot: mobile numbers, IP addresses, ports.
  static const TextInputType numeric = TextInputType.numberWithOptions(
    decimal: true,
  );

  final String label;
  final TextEditingController? controller;
  final String? errorText;
  final TextInputType keyboardType;
  final int? maxLength;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;

  /// Shows "3/10" under the field when [maxLength] is set.
  final bool showCounter;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final editable = enabled && !readOnly;
    return TextFormField(
      controller: controller,
      enabled: enabled,
      readOnly: readOnly,
      showCursor: editable,
      obscureText: obscureText,
      maxLines: obscureText ? 1 : maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      style: AppText.body.copyWith(
        color: editable ? t.ink : t.muted,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        errorText: errorText,
        labelStyle: AppText.body.copyWith(color: t.muted),
        floatingLabelStyle: AppText.body.copyWith(
          color: t.ink,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: prefixIcon == null
            ? null
            : Icon(prefixIcon, color: t.muted, size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: editable ? t.surface : t.surfaceMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 15,
        ),
        border: _border(t.borderStrong),
        enabledBorder: _border(t.borderStrong),
        disabledBorder: _border(t.border),
        focusedBorder: _border(
          readOnly ? t.borderStrong : t.ink,
          readOnly ? 1 : 1.6,
        ),
        errorBorder: _border(t.danger),
        focusedErrorBorder: _border(t.danger, 1.6),
        counterText: showCounter ? null : '',
      ),
    );
  }
}
