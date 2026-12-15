import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/core/data/pojo/vendor_data.dart';
import 'package:fog_gen_new/core/repo/user_repo.dart';
import 'package:fog_gen_new/core/responses/del_user_response.dart';
import 'package:fog_gen_new/core/responses/update_user_response.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_user_name.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_user_passcode.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/account/account_hub_screen.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/screens/settings/settings_screen.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';

import '../helpers/app_harness.dart';

/// Records logout / delete calls; delete answers with [deleteOk].
class _FakeUserRepo extends NoUserRepo {
  _FakeUserRepo({this.deleteOk = true, this.updateOk = true});
  final bool deleteOk;
  final bool updateOk;
  int logouts = 0;
  final deletes = <List<String>>[];

  @override
  Future<void> logout({String? userId, String? deviceToken}) async {
    logouts++;
  }

  String? lastCurrentPassword;

  @override
  Future<UpdateUserResponse> updateValue(
    String userId,
    String value,
    String key, {
    String? currentPassword,
  }) async {
    lastCurrentPassword = currentPassword;
    return UpdateUserResponse(
      status: updateOk,
      msg: updateOk ? 'Updated' : 'Current password is incorrect',
    );
  }

  @override
  Future<DeleteUserResponse> deleteUser(String mobile, String password) async {
    deletes.add([mobile, password]);
    return DeleteUserResponse(
      status: deleteOk,
      msg: deleteOk ? 'Deleted' : 'Wrong password',
    );
  }
}

Future<void> pumpSettings(
  WidgetTester tester, {
  Future<bool> Function()? status,
  Future<void> Function()? open,
  UserRepo? repo,
  Size size = const Size(360, 800),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    harness(
      SettingsScreen(
        notificationStatus: status ?? () async => true,
        openNotificationSettings: open ?? () async {},
      ),
      userRepo: repo,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(setUpHarness);

  testWidgets('shows every row: password, notifications, version, '
      'log out, delete', (tester) async {
    await pumpSettings(tester);
    for (final t in [
      'ACCOUNT',
      'Change password',
      'NOTIFICATIONS',
      'Alert notifications',
      'On',
      'ABOUT',
      'App version',
      '1.1.0 (14)',
      'LOG OUT',
      'Delete account',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });

  testWidgets('Account tab: no Change password or Delete account (only in '
      'Settings)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness(const Scaffold(body: AccountHubScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    final list = find.byType(Scrollable).first;
    await tester.drag(list, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('LOG OUT'), findsOneWidget, reason: 'scrolled to the end');
    expect(find.text('Change password'), findsNothing);
    expect(find.text('Delete account'), findsNothing);
  });

  testWidgets('notifications off: red "Off" and a warning', (tester) async {
    await pumpSettings(tester, status: () async => false);
    final off = tester.widget<Text>(find.text('Off'));
    expect(off.style!.color, AppPalette.danger);
    expect(find.textContaining('fire alerts will not show'), findsOneWidget);
  });

  testWidgets('status unknown (plugin error): no value, row still works', (
    tester,
  ) async {
    var opened = 0;
    await pumpSettings(
      tester,
      status: () async => throw Exception('no plugin'),
      open: () async => opened++,
    );
    expect(find.text('On'), findsNothing);
    expect(find.text('Off'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('settings-notifications')));
    expect(opened, 1);
  });

  testWidgets('tapping the notification row opens the phone settings; '
      'coming back re-reads the status', (tester) async {
    var on = false;
    var opened = 0;
    await pumpSettings(
      tester,
      status: () async => on,
      open: () async => opened++,
    );
    expect(find.text('Off'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-notifications')));
    expect(opened, 1);

    on = true; // user switched it on in the phone's settings
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('Change password opens the password sheet', (tester) async {
    await pumpSettings(tester);
    await tester.tap(find.byKey(const ValueKey('settings-password')));
    await tester.pumpAndSettle();
    expect(find.byType(ChangeUserPasswordBottomSheet), findsOneWidget);
  });

  testWidgets('password changed: really logged out (server logout, saved '
      'login cleared), Login is the only page', (tester) async {
    final repo = _FakeUserRepo();
    await pumpSettings(tester, repo: repo);
    await tester.tap(find.byKey(const ValueKey('settings-password')));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(ChangeUserPasswordBottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'secret');
    await tester.enterText(fields.at(1), 'newpass');
    await tester.enterText(fields.at(2), 'newpass');
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(repo.lastCurrentPassword, 'secret');
    expect(repo.logouts, 1);
    expect(await SharedPreferenceHelper.getLoginState(), isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(
      Navigator.of(tester.element(find.byType(LoginScreen))).canPop(),
      isFalse,
    ); // Let the "Updated Successfully" snackbar (3 s + fade) finish.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'wrong current password: stays on sheet, shows error, no logout',
    (tester) async {
      final repo = _FakeUserRepo(updateOk: false);
      await pumpSettings(tester, repo: repo);
      await tester.tap(find.byKey(const ValueKey('settings-password')));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(ChangeUserPasswordBottomSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'wrongpw');
      await tester.enterText(fields.at(1), 'newpass');
      await tester.enterText(fields.at(2), 'newpass');
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();

      expect(repo.logouts, 0);
      expect(await SharedPreferenceHelper.getLoginState(), isTrue);
      expect(find.byType(ChangeUserPasswordBottomSheet), findsOneWidget);
      expect(find.text('Current password is incorrect'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Log out: server logout, session cleared, Login screen', (
    tester,
  ) async {
    final repo = _FakeUserRepo();
    await pumpSettings(tester, repo: repo);
    await tester.tap(find.byKey(const ValueKey('settings-logout')));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    expect(repo.logouts, 0); // nothing happens before the user confirms
    await tester.tap(find.widgetWithText(ElevatedButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(repo.logouts, 1);
    expect(await SharedPreferenceHelper.getLoginState(), isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('Log out → Cancel: still logged in, still on Settings', (
    tester,
  ) async {
    final repo = _FakeUserRepo();
    await pumpSettings(tester, repo: repo);
    await tester.tap(find.byKey(const ValueKey('settings-logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsNothing);
    expect(repo.logouts, 0);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('Delete account: Proceed → password → Delete; server error '
      'stays on the dialog', (tester) async {
    final repo = _FakeUserRepo(deleteOk: false);
    await pumpSettings(tester, repo: repo);
    await tester.tap(find.byKey(const ValueKey('settings-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Confirmation'), findsOneWidget);

    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    // Empty password is caught before the server.
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your password.'), findsOneWidget);
    expect(repo.deletes, isEmpty);

    await tester.enterText(find.byType(TextFormField), 'secret');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repo.deletes, [
      ['9999999999', 'secret'],
    ]);
    expect(find.text('Wrong password'), findsOneWidget);
    expect(repo.logouts, 0);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('Delete account success: logged out, Login screen', (
    tester,
  ) async {
    final repo = _FakeUserRepo();
    await pumpSettings(tester, repo: repo);
    await tester.tap(find.byKey(const ValueKey('settings-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'secret');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(repo.logouts, 1);
    expect(await SharedPreferenceHelper.getLoginState(), isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    testWidgets('fits a ${size.width.toInt()}x${size.height.toInt()} phone '
        'with large text', (tester) async {
      await pumpSettings(
        tester,
        status: () async => false, // longest subtitle
        size: size,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Account tab: App settings & alerts opens the Settings page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness(const Scaffold(body: AccountHubScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    final row = find.text('App settings & alerts');
    await tester.scrollUntilVisible(row, 100);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('Profile no longer has password or delete', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness(const ProfilePage()));
    await tester.pumpAndSettle();
    expect(find.text('DELETE PROFILE'), findsNothing);
    expect(find.text('Delete Profile'), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Update Username'), findsOneWidget);
    expect(find.text('Update Password'), findsNothing);
  });

  testWidgets('Profile row tap opens edit sheet directly', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness(const ProfilePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-name-row')));
    await tester.pumpAndSettle();
    expect(find.byType(ChangeUserName), findsOneWidget);
  });

  testWidgets(
    'Account hub omits duplicate Profile row and shows vendor status',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        harness(const Scaffold(body: AccountHubScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Profile details'), findsNothing);
      expect(find.text('Not added yet'), findsOneWidget);
    },
  );

  testWidgets('Account hub shows cached vendor name when vendor exists', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await SharedPreferenceHelper.saveVendorData(
      VendorData(
        user_id: '3',
        vendor_name: 'Securico Partner',
        vendor_mobile: '9876543210',
        vendor_email: 'partner@securico.com',
        vendor_address: 'Delhi',
      ),
    );
    await tester.pumpWidget(harness(const Scaffold(body: AccountHubScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Securico Partner'), findsOneWidget);
  });
}
