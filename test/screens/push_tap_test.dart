import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/core/notifications/push_tap.dart';
import 'package:fog_gen_new/presentation/cubit/panel/panel_cubit.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/notifications/notifications_screen.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';

/// UI-1.2: tapping a push opens that panel's logs.

PanelData panel(String accNo, {String name = 'FogShield Pro'}) =>
    PanelData.fromJson({
      'pnl_id': int.parse(accNo),
      'usr_id': '3',
      'pnl_acc_no': accNo,
      'site_name': 'Site $accNo',
      'site_address': 'Addr',
      'panel_name': name,
      'pnl_type': 'FOGGER PANEL',
      'panel_sim_number': '9876543210',
      'admin_mobile_number': '9999999999',
      'ip_add': '127.0.0.1',
      'port_no': '1',
      'pass': '1234',
      'is_ip_gsm_panel': true,
    });

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> openHome(WidgetTester tester, List<PanelData> panels) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(harness(const PanelListPage(), panels: panels));
  await settle(tester);
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

LogsScreen? openLogs(WidgetTester tester) {
  final f = find.byType(LogsScreen);
  return f.evaluate().isEmpty ? null : tester.widget<LogsScreen>(f);
}

void main() {
  setUp(() async {
    PushTap.reset();
    await setUpHarness();
  });

  group('PushTap', () {
    test('take() returns the tapped panel once, then nothing', () {
      PushTap.record({'panel_id': ' 200351 '});
      expect(PushTap.take(), '200351');
      expect(PushTap.take(), isNull);
    });

    test('a push without panel_id is still a tap (empty id)', () {
      PushTap.record({'event': 'X'});
      expect(PushTap.take(), '');
    });

    test('every tap notifies, even the same panel twice', () {
      final before = PushTap.changes.value;
      PushTap.record({'panel_id': '1'});
      PushTap.record({'panel_id': '1'});
      expect(PushTap.changes.value, before + 2);
    });

    test('find() matches the account number, else null', () {
      final ps = [panel('200351'), panel('200352')];
      expect(PushTap.find('200352', ps)?.pnlAccNo, '200352');
      expect(PushTap.find('999', ps), isNull);
      expect(PushTap.find('', ps), isNull);
    });
  });

  testWidgets('app closed: tap waits, Home opens that panel\'s logs '
      'once the list loads', (tester) async {
    PushTap.record({'panel_id': '200352'});
    await openHome(tester, [panel('200351'), panel('200352', name: 'Hall')]);

    expect(openLogs(tester)?.panelData.pnlAccNo, '200352');
    expect(PushTap.take(), isNull, reason: 'the tap is used up');
    await leave(tester);
  });

  testWidgets('app open on Home: a tap opens that panel\'s logs', (
    tester,
  ) async {
    await openHome(tester, [panel('200351')]);
    expect(find.byType(LogsScreen), findsNothing);

    PushTap.record({'panel_id': '200351'});
    await settle(tester);

    expect(openLogs(tester)?.panelData.pnlAccNo, '200351');
    await leave(tester);
  });

  testWidgets('panel missing from the phone\'s saved list but on the server '
      '→ waits for the server list, then opens its logs', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      PanelCubit.CACHED_PANELS_KEY,
      jsonEncode([panel('200351').toJson()]),
    );
    PushTap.record({'panel_id': '200353'});
    await openHome(tester, [panel('200351'), panel('200353', name: 'New')]);

    expect(find.byType(NotificationsScreen), findsNothing);
    expect(openLogs(tester)?.panelData.pnlAccNo, '200353');
    await leave(tester);
  });

  testWidgets('unknown panel → Notifications list instead', (tester) async {
    PushTap.record({'panel_id': '777777'});
    await openHome(tester, [panel('200351')]);

    expect(find.byType(LogsScreen), findsNothing);
    expect(find.byType(NotificationsScreen), findsOneWidget);
    await leave(tester);
  });

  testWidgets('no tap → Home stays as it is', (tester) async {
    await openHome(tester, [panel('200351')]);
    expect(find.byType(LogsScreen), findsNothing);
    expect(find.byType(NotificationsScreen), findsNothing);
    await leave(tester);
  });
}
