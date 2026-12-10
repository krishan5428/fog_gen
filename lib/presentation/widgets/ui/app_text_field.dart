import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// The app's one text field (UI-2.2). Works inside a [Form] ([validator])
/// and on its own ([errorText]).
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

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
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
      style: AppText.body.copyWith(
        color: editable ? AppPalette.ink : AppPalette.muted,
      ),
      decoration: InputDecoration(
        labelText: label,
        errorText: errorText,
        labelStyle: AppText.body.copyWith(color: AppPalette.muted),
        floatingLabelStyle: AppText.body.copyWith(color: AppPalette.ink),
        prefixIcon: prefixIcon == null
            ? null
            : Icon(prefixIcon, color: AppPalette.muted, size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: editable ? AppPalette.surface : AppPalette.surfaceMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        border: _border(AppPalette.borderStrong),
        enabledBorder: _border(AppPalette.borderStrong),
        disabledBorder: _border(AppPalette.border),
        focusedBorder: _border(
          readOnly ? AppPalette.borderStrong : AppPalette.ink,
          readOnly ? 1 : 1.5,
        ),
        errorBorder: _border(AppPalette.danger),
        focusedErrorBorder: _border(AppPalette.danger, 1.5),
        counterText: showCounter ? null : '',
      ),
    );
  }
}
