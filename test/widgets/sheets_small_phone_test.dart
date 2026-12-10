import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/add_number.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_address.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_admin_mobile_number.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_email.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_user_mobile_number.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_user_name.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_user_passcode.dart';
import 'package:fog_gen_new/presentation/dialog/forgot_password_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/panel_filter.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../helpers/app_harness.dart';

/// UI-2.2: the sheets and dialogs that moved to AppTextField / AppButton
/// open without overflow on small phones.
void main() {
  setUp(setUpHarness);

  Future<void> open(
    WidgetTester tester,
    Size size,
    void Function(BuildContext) show,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      harness(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => show(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  void sheet(BuildContext c, Widget child) => showModalBottomSheet<void>(
    context: c,
    isScrollControlled: true,
    builder: (_) => child,
  );

  final cases = <String, void Function(BuildContext)>{
    'Add number': (c) => sheet(
      c,
      AddNumberBottomSheet(
        panel: testPanel(),
        index: 0,
        existingNumbers: const [],
      ),
    ),
    'Change address': (c) => showChangeAddressBottomSheet(c, testPanel()),
    'Change admin mobile': (c) =>
        showAdminMobileNumberChangeBottomSheet(c, testPanel()),
    'Change email': (c) => sheet(
      c,
      const ChangeEmailAddressBottomSheet(userId: '1', formKey: 'email'),
    ),
    'Change user mobile': (c) => sheet(
      c,
      const ChangeUserMobileBottomSheet(userId: '1', formKey: 'mobile'),
    ),
    'Change user name': (c) =>
        sheet(c, const ChangeUserName(userId: '1', formKey: 'name')),
    'Change password': (c) => sheet(
      c,
      const ChangeUserPasswordBottomSheet(
        userId: '1',
        formKey: 'pass',
        currentPassword: '1234',
      ),
    ),
    'Forgot password': forgotPasswordDialog,
    'Panel filter': (c) => showDialog<void>(
      context: c,
      builder: (_) => const PanelFilterDialog(),
    ),
  };

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    cases.forEach((name, show) {
      testWidgets('$name opens on ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        await open(tester, size, show);
        final kit = find.byWidgetPredicate(
          (w) => w is AppTextField || w is AppButton,
        );
        expect(kit, findsWidgets, reason: '$name uses the UI kit');
      });
    });
  }
}
