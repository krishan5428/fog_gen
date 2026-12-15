import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/responses/update_panel_response.dart';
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
      const ChangeUserPasswordBottomSheet(userId: '1', formKey: 'pass'),
    ),
    'Forgot password': forgotPasswordDialog,
    'Panel filter': (c) => showPanelFilterSheet(
      c,
      sites: const ['Home', 'Office', 'Warehouse', 'Shop'],
      showType: true,
    ),
  };

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    cases.forEach((name, show) {
      testWidgets(
        '$name opens on ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          await open(tester, size, show);
          final kit = find.byWidgetPredicate(
            (w) => w is AppTextField || w is AppButton,
          );
          expect(kit, findsWidgets, reason: '$name uses the UI kit');
        },
      );
    });
  }

  testWidgets(
    'AddNumberBottomSheet cancel in <PanelData> route pops null without TypeError',
    (tester) async {
      PanelData? result = testPanel();
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<PanelData>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => AddNumberBottomSheet(
                      panel: testPanel(),
                      index: 1,
                      existingNumbers: const [],
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(result, isNull);
    },
  );

  testWidgets('AddNumberBottomSheet closes with a toast when the server saves '
      'but the panel is not on the phone', (tester) async {
    await tester.pumpWidget(
      harness(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showModalBottomSheet<PanelData>(
                context: context,
                isScrollControlled: true,
                builder: (_) => AddNumberBottomSheet(
                  panel: testPanel(),
                  index: 1,
                  existingNumbers: const [],
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
        panelRepo: _SavedNoDataRepo(),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(AddNumberBottomSheet), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AddNumberBottomSheet)),
      listen: false,
    );
    // Panel 99 is in no cache: success comes with no updated panel.
    await tester.runAsync(
      () => container
          .read(panelsProvider.notifier)
          .updatePanelData(
            userId: '3',
            panelId: 99,
            key: 'mobile_number1',
            value: '9876543210',
            flow: PanelActionFlow.addNumber,
          ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AddNumberBottomSheet), findsNothing);
    expect(find.text('Number added successfully!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}

class _SavedNoDataRepo extends OfflinePanelRepo {
  _SavedNoDataRepo() : super(const []);

  @override
  Future<UpdatePanelResponse> updatePanelData(
    String userId,
    int panelId,
    String key,
    String value,
  ) async => UpdatePanelResponse(status: true, msg: '', panelData: null);
}
