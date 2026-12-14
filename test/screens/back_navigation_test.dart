import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/panels_provider.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/repo/panel_repo.dart';
import 'package:fog_gen_new/core/responses/delete_panel_response.dart';
import 'package:fog_gen_new/core/responses/panel_response.dart';
import 'package:fog_gen_new/presentation/screens/add_panel/add_ip_gprs_panel.dart';
import 'package:fog_gen_new/presentation/screens/main/main_screen.dart';
import 'package:fog_gen_new/presentation/screens/panel_details/panel_details.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';

import '../helpers/app_harness.dart';

/// UI-1.1: leaving a panel screen goes *back* to the screen below it,
/// instead of building a fresh Home on top (which lost the list and scroll).

/// Deletes succeed; the list is always [panels].
class DeleteRepo extends Fake implements PanelRepo {
  DeleteRepo(this.panels);
  final List<PanelData> panels;

  @override
  Future<DeletePanelResponse> deletePanel(
    String userId,
    int panelId, {
    bool permanent = false,
  }) async => DeletePanelResponse(status: true, msg: 'Deleted');

  @override
  Future<PanelResponse> getPanels(String userId) async =>
      PanelResponse(status: true, panelsData: panels, msg: '');
}

const _below = 'SCREEN BELOW';

/// A plain page with one button that opens [screen] on top of it.
class _Below extends StatelessWidget {
  const _Below(this.screen);
  final Widget screen;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => screen)),
        child: const Text(_below),
      ),
    ),
  );
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Opens [screen] on top of [_Below].
Future<void> openOnTop(
  WidgetTester tester,
  Widget screen, {
  PanelRepo? panelRepo,
}) async {
  phone(tester);
  await tester.pumpWidget(harness(_Below(screen), panelRepo: panelRepo));
  await tester.pump();
  await tester.tap(find.text(_below));
  await settle(tester);
  expect(find.text(_below), findsNothing);
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  setUp(setUpHarness);

  testWidgets('Home → SR1 CONNECT → back: same Home (not rebuilt), '
      'control screen closed', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      harness(const PanelListPage(), panels: [testPanel()]),
    );
    await settle(tester);
    final homeBefore = tester.element(find.byType(PanelListPage));

    await tester.tap(find.text('CONNECT'));
    await settle(tester);
    expect(find.byType(MainScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await settle(tester);

    expect(find.byType(MainScreen), findsNothing);
    expect(find.byType(PanelListPage), findsOneWidget);
    expect(
      identical(tester.element(find.byType(PanelListPage)), homeBefore),
      isTrue,
      reason: 'back must return to the same Home, not a new one',
    );
    await leave(tester);
  });

  testWidgets('SR1 control: app-bar back returns to the screen below', (
    tester,
  ) async {
    await openOnTop(tester, MainScreen(panelData: testPanel()));
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);
    expect(find.byType(MainScreen), findsNothing);
    expect(find.byType(PanelListPage), findsNothing);
    expect(find.text(_below), findsOneWidget);
    await leave(tester);
  });

  testWidgets('SR1 control: phone back button returns to the screen below', (
    tester,
  ) async {
    await openOnTop(tester, MainScreen(panelData: testPanel()));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(MainScreen), findsNothing);
    expect(find.byType(PanelListPage), findsNothing);
    expect(find.text(_below), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Add panel form: back returns to the screen below', (
    tester,
  ) async {
    await openOnTop(
      tester,
      const AddPanelFormScreen(panelType: 'FOGGER PANEL', panelName: 'Pro'),
    );
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);
    expect(find.byType(AddPanelFormScreen), findsNothing);
    expect(find.byType(PanelListPage), findsNothing);
    expect(find.text(_below), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Panel details: after delete + OK, returns to the screen below', (
    tester,
  ) async {
    await openOnTop(
      tester,
      PanelDetailsScreen(panelData: testPanel()),
      panelRepo: DeleteRepo(const []),
    );
    ProviderScope.containerOf(
      tester.element(find.byType(PanelDetailsScreen)),
    ).read(panelsProvider.notifier).deletePanel(userId: '3', panelId: 1);
    await settle(tester);
    expect(find.text('The device has been removed.'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.byType(PanelDetailsScreen), findsNothing);
    expect(find.byType(PanelListPage), findsNothing);
    expect(find.text(_below), findsOneWidget);
    await leave(tester);
  });
}
