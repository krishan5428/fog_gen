import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/repo/panel_repo.dart';
import 'package:fog_gen_new/core/responses/panel_response.dart';
import 'package:fog_gen_new/core/responses/update_panel_response.dart';
import 'package:fog_gen_new/presentation/screens/mqtt_panel_details.dart';
import 'package:fog_gen_new/presentation/screens/panel_details/panel_details.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

import '../helpers/app_harness.dart';

/// Records what UPDATE DEVICE sends to the server.
class UpdateRepo extends Fake implements PanelRepo {
  final List<Map<String, dynamic>> updates = [];

  @override
  Future<UpdatePanelResponse> updatePanelDataInList(
    String userId,
    int panelId,
    List<String> keys,
    List<dynamic> values,
  ) async {
    updates.add(Map.fromIterables(keys, values));
    return UpdatePanelResponse(status: true, msg: 'Updated', panelData: null);
  }

  @override
  Future<PanelResponse> getPanels(String userId) async =>
      PanelResponse(status: true, panelsData: const [], msg: '');
}

PanelData ipPanel() => PanelData.fromJson({
  'pnl_id': 1,
  'usr_id': '3',
  'pnl_acc_no': '200351',
  'site_name': 'Test Site',
  'site_address': 'Addr',
  'panel_name': 'FogShield Pro 4590 cu ft (MG4I)',
  'pnl_type': 'FOGGER PANEL',
  'panel_sim_number': '9876543210',
  'admin_mobile_number': '9999999999',
  'ip_add': '127.0.0.1',
  'port_no': '5002',
  'static_ip': '',
  'static_port': '',
  'pass': '1234',
  'is_ip_gsm_panel': true,
});

Future<UpdateRepo> open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = UpdateRepo();
  await tester.pumpWidget(
    harness(PanelDetailsScreen(panelData: ipPanel()), panelRepo: repo),
  );
  await tester.pump(const Duration(milliseconds: 100));
  return repo;
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

Finder field(String label) => find.widgetWithText(TextField, label);

/// Scroll the page itself (each TextField has its own Scrollable too).
Future<void> scrollTo(WidgetTester tester, Finder target) => tester
    .scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).first);

void main() {
  setUp(setUpHarness);

  testWidgets('IP panel details look like the G4 details page', (tester) async {
    await open(tester);
    expect(find.text('Device Details'), findsOneWidget); // app bar
    expect(find.text('Update Device Details'), findsOneWidget);
    expect(find.text('FOGSHIELD PRO 4590 CU FT (MG4I)'), findsOneWidget);
    expect(find.text('IDENTIFICATION'), findsOneWidget);
    expect(find.text('DEVICE CONFIGURATION'), findsOneWidget);
    for (final label in ['Device ID', 'Site Name', 'Site Address']) {
      expect(field(label), findsOneWidget, reason: label);
    }
    await scrollTo(tester, find.text('DELETE DEVICE'));
    expect(find.text('IP CONNECTION'), findsOneWidget);
    for (final label in [
      'Device SIM Number',
      'Admin SIM Number',
      'IP Address',
      'Port Number',
      'Static IP Address',
      'Static Port Number',
      'Password',
    ]) {
      expect(field(label), findsOneWidget, reason: label);
    }
    expect(find.text('UPDATE DEVICE'), findsOneWidget);
    // A thin line between the three sections.
    for (final next in ['DEVICE CONFIGURATION', 'IP CONNECTION']) {
      expect(
        find.byKey(ValueKey('section-divider-$next'), skipOffstage: false),
        findsOneWidget,
        reason: next,
      );
    }
    expect(find.text('MORE SETTINGS'), findsNothing);
    expect(find.text('DELETE DEVICE'), findsOneWidget);
    // The old tabbed layout is gone.
    expect(find.text('GSM Dialer'), findsNothing);
    expect(find.text('EDIT'), findsNothing);
    await leave(tester);
  });

  testWidgets('Device ID is read-only; address and admin number change '
      'through the panel (edit buttons), not by typing', (tester) async {
    await open(tester);
    TextField tf(String label) => tester.widget<TextField>(field(label));
    expect(tf('Device ID').readOnly, isTrue);
    expect(tf('Site Address').readOnly, isTrue);
    expect(tf('Site Name').readOnly, isFalse);
    expect(find.byKey(const ValueKey('edit-address')), findsOneWidget);
    await scrollTo(tester, find.byKey(const ValueKey('edit-admin')));
    expect(tf('Admin SIM Number').readOnly, isTrue);
    expect(tf('Port Number').readOnly, isFalse);
    await leave(tester);
  });

  testWidgets('UPDATE DEVICE saves the edited fields (same keys as before)', (
    tester,
  ) async {
    final repo = await open(tester);
    await tester.enterText(field('Site Name'), 'New Site');
    await scrollTo(tester, field('Port Number'));
    await tester.enterText(field('Port Number'), '6000');
    // Close the keyboard and let the field's scroll-into-view settle.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('UPDATE DEVICE'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('UPDATE DEVICE'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 4)); // let the message close

    expect(repo.updates.single, {
      'site_name': 'New Site',
      'panel_sim_number': '9876543210',
      'ip_add': '127.0.0.1',
      'port_no': '6000',
      'static_ip': '',
      'static_port': '',
      'pass': '1234',
    });
    await leave(tester);
  });

  testWidgets('UPDATE DEVICE with an empty site name sends nothing', (
    tester,
  ) async {
    final repo = await open(tester);
    await tester.enterText(field('Site Name'), '');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('UPDATE DEVICE'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('UPDATE DEVICE'));
    // The toast is added after a frame, then slides in.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(repo.updates, isEmpty);
    expect(find.text('Site Name cannot be empty'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4)); // let the message close
    await leave(tester);
  });

  group('UPDATE DEVICE is on only after a change', () {
    bool updateOn(WidgetTester tester) =>
        tester
            .widget<AppButton>(find.byKey(const ValueKey('update-device')))
            .onPressed !=
        null;

    testWidgets('IP panel: off, on after an edit, off again when undone', (
      tester,
    ) async {
      final repo = await open(tester);
      expect(updateOn(tester), isFalse, reason: 'nothing changed yet');

      await scrollTo(tester, field('Port Number'));
      await tester.enterText(field('Port Number'), '6000');
      await tester.pump();
      expect(updateOn(tester), isTrue);

      await tester.enterText(field('Port Number'), '5002'); // back to saved
      await tester.pump();
      expect(updateOn(tester), isFalse);

      // Spaces only are no change either.
      await tester.enterText(field('Port Number'), ' 5002 ');
      await tester.pump();
      expect(updateOn(tester), isFalse);

      await tester.ensureVisible(find.text('UPDATE DEVICE'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('UPDATE DEVICE'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.updates, isEmpty, reason: 'a disabled button sends nothing');
      await leave(tester);
    });

    testWidgets('G4 device: off, on after an edit, off again when undone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        harness(
          MqttPanelDetailsScreen(
            panelData: testPanel(imei: '861919084418721', type: '4GCOM'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(updateOn(tester), isFalse, reason: 'nothing changed yet');

      await tester.enterText(field('Site Name'), 'New Site');
      await tester.pump();
      expect(updateOn(tester), isTrue);

      await tester.enterText(field('Site Name'), 'Test Site');
      await tester.pump();
      expect(updateOn(tester), isFalse);
      await leave(tester);
    });
  });
}
