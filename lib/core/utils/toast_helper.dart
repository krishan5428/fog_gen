import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

import 'package:fog_gen_new/app/design_tokens.dart';

/// Single place for showing user feedback toasts across the app.
///
/// Every screen calls this instead of a SnackBar or a local toastification
/// call, so the look matches Securico X everywhere. Without a type, the type
/// (success / error / info) is read from the message wording.
class ToastHelper {
  ToastHelper._();

  static void show(
    BuildContext context,
    String message, {
    ToastificationType? type,
    String? title,
    Color? color,
    IconData? icon,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!context.mounted) return;

    final resolved = type != null
        ? _forType(type, title)
        : _infer(message, title);

    // Same look as Securico X: one toast at a time (a new one replaces the
    // old), filled colour, bottom centre, 3 s, no progress bar. A screen may
    // pick its own [color] / [icon] (SR1 events) or a longer [duration].
    toastification.dismissAll(delayForAnimation: false);
    toastification.show(
      context: context,
      type: resolved.type,
      style: ToastificationStyle.fillColored,
      alignment: Alignment.bottomCenter,
      title: Text(
        title ?? message,
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w600,
          fontSize: 14.sp,
          color: Colors.white,
        ),
      ),
      description: title == null
          ? null
          : Text(
              message,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.w500,
                fontSize: 12.sp,
                color: Colors.white,
              ),
            ),
      autoCloseDuration: duration,
      showProgressBar: false,
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      borderRadius: BorderRadius.circular(12),
      primaryColor: color ?? resolved.color,
      foregroundColor: Colors.white,
      icon: Icon(icon ?? resolved.icon, color: Colors.white),
    );
  }

  static void success(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) => show(
    context,
    message,
    type: ToastificationType.success,
    title: title,
    duration: duration,
  );

  static void error(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) => show(
    context,
    message,
    type: ToastificationType.error,
    title: title,
    duration: duration,
  );

  static void warning(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) => show(
    context,
    message,
    type: ToastificationType.warning,
    title: title,
    duration: duration,
  );

  static void info(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) => show(
    context,
    message,
    type: ToastificationType.info,
    title: title,
    duration: duration,
  );

  static _Resolved _forType(ToastificationType type, String? title) {
    switch (type) {
      case ToastificationType.success:
        return _Resolved(
          type,
          title ?? 'Success',
          AppPalette.success,
          Icons.check_circle_outline,
        );
      case ToastificationType.error:
        return _Resolved(
          type,
          title ?? 'Error',
          AppPalette.danger,
          Icons.error_outline,
        );
      case ToastificationType.warning:
        return _Resolved(
          type,
          title ?? 'Notice',
          AppPalette.warning,
          Icons.warning_amber_outlined,
        );
      default:
        return _Resolved(
          ToastificationType.info,
          title ?? 'Info',
          AppPalette.ink,
          Icons.info_outline,
        );
    }
  }

  /// Mirrors the message-sniffing convention already established in
  /// mqtt_control_screen.dart's `_showFeedback`, generalized so callers that
  /// never carried a severity (e.g. every old snackbar
  /// call site) still get a sensible type without touching each one.
  static _Resolved _infer(String message, String? title) {
    final m = message.toLowerCase();
    if (m.contains('success') ||
        m.contains('verified') ||
        m.contains('saved') ||
        m.contains('updated') ||
        m.contains('added') ||
        m.contains('submitted') ||
        m.contains('sent')) {
      return _Resolved(
        ToastificationType.success,
        title ?? 'Success',
        AppPalette.success,
        Icons.check_circle_outline,
      );
    }
    if (m.contains('fail') ||
        m.contains('error') ||
        m.contains('timeout') ||
        m.contains('denied') ||
        m.contains('invalid') ||
        m.contains('unexpected') ||
        m.contains('wrong') ||
        m.contains('please')) {
      return _Resolved(
        ToastificationType.error,
        title ?? 'Error',
        AppPalette.danger,
        Icons.error_outline,
      );
    }
    if (m.contains('cancel')) {
      return _Resolved(
        ToastificationType.info,
        title ?? 'Cancelled',
        AppPalette.inkSoft,
        Icons.close,
      );
    }
    if (m.contains('disconnect')) {
      return _Resolved(
        ToastificationType.info,
        title ?? 'Disconnected',
        AppPalette.inkSoft,
        Icons.link_off,
      );
    }
    return _Resolved(
      ToastificationType.info,
      title ?? 'Notice',
      AppPalette.ink,
      Icons.info_outline,
    );
  }
}

class _Resolved {
  final ToastificationType type;
  final String title;
  final Color color;
  final IconData icon;

  const _Resolved(this.type, this.title, this.color, this.icon);
}
