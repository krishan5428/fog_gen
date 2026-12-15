import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/presentation/screens/main/main_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/main_viewmodel.dart';

import '../helpers/app_harness.dart';

/// Lets the test drive the dashboard's connection state directly.
class _FakeMain extends MainNotifier {
  _FakeMain(super.panel);

  @override
  MainState build() => MainState(panel: panel);

  void set({bool? connected, MainViewEvent? event}) => state = state.copyWith(
    isConnected: connected,
    event: event,
    eventSeq: event == null ? null : state.eventSeq + 1,
  );

  @override
  void resetEvent() => state = state.copyWith(event: MainViewEvent.none);

  @override
  Future<void> disconnect({bool notify = true}) async => set(connected: false);
}

void main() {
  setUp(setUpHarness);

  testWidgets('Session Timeout closes itself when the panel disconnects, '
      'and the dashboard stays open', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final panel = testPanel();
    late _FakeMain fake;
    await tester.pumpWidget(
      harness(
        MainScreen(panelData: panel),
        overrides: [
          mainProvider(panel).overrideWith(() => fake = _FakeMain(panel)),
        ],
      ),
    );
    await tester.pump();

    fake.set(connected: true);
    await tester.pump();
    fake.set(event: MainViewEvent.showInactivityWarningDialog);
    await tester.pumpAndSettle();
    expect(find.text('Session Timeout'), findsOneWidget);

    // The 1-minute timer (or anything else) disconnects the panel.
    fake.set(connected: false);
    await tester.pumpAndSettle();
    expect(find.text('Session Timeout'), findsNothing);
    expect(find.byType(MainScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}
