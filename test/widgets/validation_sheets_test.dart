import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_admin_mobile_number.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/panel_id.dart';

import '../helpers/app_harness.dart';

void main() {
  setUp(setUpHarness);

  Future<void> openSheet(
    WidgetTester tester,
    void Function(BuildContext) show,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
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
  }

  testWidgets(
    'ChangeAdminMobile validates 10-digit current and 6-9 starting new mobile',
    (tester) async {
      await openSheet(
        tester,
        (c) => showAdminMobileNumberChangeBottomSheet(c, testPanel()),
      );

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '123');
      await tester.enterText(fields.at(1), '9123456789');
      await tester.enterText(fields.at(2), '9123456789');
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);

      await tester.enterText(fields.at(0), '9999999999');
      await tester.enterText(fields.at(1), '5123456789');
      await tester.enterText(fields.at(2), '5123456789');
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(
        find.text('Mobile number must start with 6, 7, 8 or 9'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Panel ID sheet requires 6 digits for R, L, and Panel ID', (
    tester,
  ) async {
    await openSheet(
      tester,
      (c) => showPanelIdDialog(c, 'S*001#000001#000002#123*E', SocketRepository()),
    );

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(find.text('All fields must be 6 digits'), findsOneWidget);
  });
}
