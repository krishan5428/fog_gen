import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../../../core/repo/user_repo.dart';
import '../../../utils/auth_helper.dart';
import '../../../utils/navigation.dart';
import '../../../utils/responsive.dart';
import '../../cubit/panel/panel_cubit.dart';
import '../../cubit/user/user_cubit.dart';
import '../../dialog/progress.dart';

/// Account actions shared by the drawer and the Settings page (UI-3.1).

/// Ends the session: server logout (drops this phone's push token), the
/// panel list forgotten, the saved login cleared. The caller then goes to
/// Login. Takes the repo and cubit up front, so it still works after the
/// calling sheet has closed.
Future<void> endSession({
  required UserRepo userRepo,
  required PanelCubit panelCubit,
}) async {
  final userId = await SharedPreferenceHelper.getUserId();
  final deviceToken = await SharedPreferenceHelper.getDeviceToken();
  await userRepo.logout(userId: userId?.toString(), deviceToken: deviceToken);
  panelCubit.resetState();
  await SharedPreferenceHelper.clearLoginState();
}

/// After a password / email / name / mobile change: close the sheet and
/// log in again. The session is really ended, so a restart doesn't skip
/// the login.
void closeSheetAndLogInAgain(BuildContext sheetContext) {
  final navigator = Navigator.of(sheetContext);
  final router = GoRouter.of(sheetContext);
  final userRepo = sheetContext.read<UserRepo>();
  final panelCubit = sheetContext.read<PanelCubit>();
  navigator.pop();
  unawaited(() async {
    await endSession(userRepo: userRepo, panelCubit: panelCubit);
    router.go(AppRoutes.login);
  }());
}

/// Logs out on the server (drops this phone's push token), clears the
/// session and goes to Login.
Future<void> logOut(BuildContext context) async {
  ProgressDialog.show(context, message: 'Logging you out!');
  await endSession(
    userRepo: context.read<UserRepo>(),
    panelCubit: context.read<PanelCubit>(),
  );

  if (!context.mounted) return;

  ProgressDialog.dismiss(context);

  context.go(AppRoutes.login);
}

/// Two-step confirm (Proceed → password → Delete), then deletes the
/// account on the server and logs out. Moved here from Profile.
void showDeleteAccountDialog(BuildContext context, {required String mobile}) {
  final TextEditingController passwordController = TextEditingController();
  bool isProceedStep = false;
  String actionButtonText = 'Proceed';
  String? errorMessage;
  final spacing = Responsive.spacingBwtView(context);
  final fontSize = Responsive.fontSize(context);

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          return BlocListener<UserCubit, UserState>(
            listener: (context, state) {
              if (!context.mounted) return;
              if (state is UserLoading) {
                ProgressDialog.show(context);
              } else if (state is UserDeleteSuccess) {
                setState(() {
                  errorMessage = 'User deleted successfully!';
                });
                ProgressDialog.dismiss(context);
                _finishDelete(context);
              } else if (state is UserDeleteFailure) {
                ProgressDialog.dismiss(context);
                setState(() {
                  errorMessage = state.message;
                });
              }
            },
            child: Dialog(
              insetPadding: EdgeInsets.all(spacing * 3),
              backgroundColor: Colors.white,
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
                      style: TextStyle(fontSize: fontSize * 1.3),
                    ),
                    SizedBox(height: spacing),
                    Text(
                      'Are you sure you want to delete your profile?\nThis action cannot be undone.',
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: spacing),

                    if (isProceedStep) ...[
                      AppTextField(
                        label: 'Enter Password',
                        controller: passwordController,
                        obscureText: true,
                        validator: (value) => value == null || value.isEmpty
                            ? 'Invalid entry'
                            : null,
                      ),
                      if (errorMessage != null && errorMessage!.isNotEmpty)
                        Align(
                          alignment: Alignment.center,
                          child: Padding(
                            padding: EdgeInsets.only(top: spacing / 2),
                            child: Text(
                              errorMessage!,
                              style: const TextStyle(
                                color: AppPalette.danger,
                                fontSize: 14,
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
                          onPressed: () =>
                              CustomNavigation.instance.pop(context),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(color: AppPalette.ink),
                          ),
                        ),
                        SizedBox(width: spacing),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: AppPalette.ink,
                          ),
                          child: Text(
                            actionButtonText,
                            style: TextStyle(fontSize: fontSize),
                          ),
                          onPressed: () {
                            if (!isProceedStep) {
                              setState(() {
                                isProceedStep = true;
                                actionButtonText = 'Delete';
                                errorMessage = null;
                              });
                            } else {
                              final password = passwordController.text.trim();
                              if (password.isEmpty) {
                                setState(() {
                                  errorMessage = 'Please enter your password.';
                                });
                                return;
                              }
                              setState(() {
                                errorMessage = null;
                              });
                              context.read<UserCubit>().deleteUser(
                                mobile: mobile,
                                password: password,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> _finishDelete(BuildContext context) async {
  final userRepo = context.read<UserRepo>();
  final panelCubit = context.read<PanelCubit>();
  await Future.delayed(const Duration(seconds: 1));
  await endSession(userRepo: userRepo, panelCubit: panelCubit);
  if (!context.mounted) return;
  CustomNavigation.instance.pop(context);
  context.go(AppRoutes.login);
}
