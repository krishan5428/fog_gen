import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/session_reset.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:go_router/go_router.dart';

import '../../../utils/responsive.dart';
import '../../dialog/progress.dart';
import '../../dialog/confirmation_dialog.dart';

/// Account actions shared by the drawer and the Settings page (UI-3.1).

Future<void> _endSession(ProviderContainer container) =>
    endUserSession(container);

/// After a password / email / name / mobile change: close the sheet and
/// log in again. The session is really ended, so a restart doesn't skip
/// the login.
void closeSheetAndLogInAgain(BuildContext sheetContext) {
  final navigator = Navigator.of(sheetContext);
  final router = GoRouter.of(sheetContext);
  final container = ProviderScope.containerOf(sheetContext, listen: false);
  navigator.pop();
  unawaited(() async {
    await _endSession(container);
    router.go(AppRoutes.login);
  }());
}

/// What the Log out buttons (drawer, Settings) call: asks first, so a
/// stray tap doesn't end the session.
Future<void> confirmLogOut(BuildContext context) async {
  final ok = await showConfirmationDialog(
    context: context,
    title: 'Log out?',
    message: 'You will need to log in again to see your panels and alerts.',
    confirmText: 'Log out',
    cancelText: 'Cancel',
  );
  if (ok != true || !context.mounted) return;
  await logOut(context);
}

/// Logs out on the server (drops this phone's push token), clears the
/// session and goes to Login. Callers with a button use [confirmLogOut].
Future<void> logOut(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  ProgressDialog.show(context, message: 'Logging you out!');
  await _endSession(container);

  if (!context.mounted) return;

  ProgressDialog.dismiss(context);

  context.go(AppRoutes.login);
}

/// Two-step confirm (Proceed → password → Delete), then deletes the
/// account on the server and logs out.
void showDeleteAccountDialog(BuildContext context, {required String mobile}) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeleteAccountDialog(mobile: mobile),
  );
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog({required this.mobile});

  final String mobile;

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final TextEditingController _passwordController = TextEditingController();
  bool _isProceedStep = false;
  String _actionButtonText = 'Proceed';
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = Responsive.spacingBwtView(context);
    final fontSize = Responsive.fontSize(context);

    ref.listen<AuthState>(authProvider, (prev, next) async {
      if (!mounted) return;
      if (next.flow != AuthFlow.deleteAccount) return;

      if (prev?.isLoading != true && next.isLoading) {
        ProgressDialog.show(context);
      } else if (prev?.isLoading == true && !next.isLoading) {
        ProgressDialog.dismiss(context);
      }

      if (next.eventSeq != prev?.eventSeq) {
        if (next.event == AuthEvent.deleteSuccess) {
          setState(() {
            _errorMessage = 'User deleted successfully!';
          });
          await _finishDelete();
        } else if (next.event == AuthEvent.deleteFailure) {
          setState(() {
            _errorMessage = next.message;
          });
        }
      }
    });

    return Dialog(
      insetPadding: EdgeInsets.all(spacing * 3),
      backgroundColor: context.tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(spacing),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: spacing * 2,
          vertical: spacing,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Confirmation',
              style: AppText.heading.copyWith(fontSize: fontSize * 1.3),
            ),
            SizedBox(height: spacing),
            Text(
              'Are you sure you want to delete your profile?\nThis action cannot be undone.',
              style: AppText.bodyStrong.copyWith(
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: spacing),
            if (_isProceedStep) ...[
              AppTextField(
                label: 'Enter Password',
                controller: _passwordController,
                obscureText: true,
                validator: (value) =>
                    value == null || value.isEmpty ? 'Invalid entry' : null,
              ),
              if (_errorMessage != null && _errorMessage!.isNotEmpty)
                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: EdgeInsets.only(top: spacing / 2),
                    child: Text(
                      _errorMessage!,
                      style: AppText.body.copyWith(
                        color: context.tokens.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
            SizedBox(height: spacing * 1.5),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: AppText.body),
                ),
                SizedBox(width: spacing),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    foregroundColor: context.tokens.onInk,
                    backgroundColor: context.tokens.ink,
                  ),
                  child: Text(
                    _actionButtonText,
                    style: AppText.body.copyWith(
                      color: context.tokens.onInk,
                      fontSize: fontSize,
                    ),
                  ),
                  onPressed: () {
                    if (!_isProceedStep) {
                      setState(() {
                        _isProceedStep = true;
                        _actionButtonText = 'Delete';
                        _errorMessage = null;
                      });
                    } else {
                      final password = _passwordController.text.trim();
                      if (password.isEmpty) {
                        setState(() {
                          _errorMessage = 'Please enter your password.';
                        });
                        return;
                      }
                      setState(() {
                        _errorMessage = null;
                      });
                      unawaited(
                        ref
                            .read(authProvider.notifier)
                            .deleteUser(
                              mobile: widget.mobile,
                              password: password,
                            ),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _finishDelete() async {
    final container = ProviderScope.containerOf(context, listen: false);
    await Future.delayed(const Duration(seconds: 1));
    await _endSession(container);
    if (!mounted) return;
    Navigator.pop(context);
    context.go(AppRoutes.login);
  }
}
