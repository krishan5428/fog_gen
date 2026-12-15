import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/presentation/screens/logs/log_entry.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_pdf.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';

import '../helpers/app_harness.dart';
import '../view_models/main_and_logs_vm_test.dart' show FakeLogs;

LogEntry entry(String m, DateTime t) => LogEntry(message: m, timestamp: t);

void main() {
  setUp(setUpHarness);

  group('groupLogsByDay', () {
    test('one group per day, order kept', () {
      final groups = groupLogsByDay([
        entry('a', DateTime(2026, 12, 15, 10)),
        entry('b', DateTime(2026, 12, 15, 9)),
        entry('c', DateTime(2026, 12, 14, 23)),
      ]);
      expect(groups.map((g) => g.day), [
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 14),
      ]);
      expect(groups.first.logs.map((l) => l.message), ['a', 'b']);
      expect(groups.last.logs.single.message, 'c');
    });
  });

  test('dayLabel: Today, Yesterday, then the date', () {
    final now = DateTime(2026, 12, 15, 16);
    expect(dayLabel(DateTime(2026, 12, 15), now: now), 'Today');
    expect(dayLabel(DateTime(2026, 12, 14), now: now), 'Yesterday');
    expect(dayLabel(DateTime(2026, 12, 1), now: now), '01 Dec 2026');
  });

  testWidgets('one card per day with a line between its events', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      harness(
        LogsScreen(panelData: PanelData.fromJson({'pnl_id': 1})),
        overrides: [
          logsServiceProvider.overrideWithValue(
            FakeLogs([
              {'event_name': 'Fire', 'event_time': '01-12-2026 10:09:15'},
              {'event_name': 'Reset', 'event_time': '01-12-2026 09:00:00'},
              {'event_name': 'Power', 'event_time': '01-12-2026 08:00:00'},
              {'event_name': 'Tamper', 'event_time': '30-11-2026 22:00:00'},
            ]),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('01 DEC 2026'), findsOneWidget);
    expect(find.text('30 NOV 2026'), findsOneWidget);
    expect(find.text('3 events'), findsOneWidget);
    expect(find.text('1 event'), findsOneWidget);
    final dec1 = find.byKey(
      ValueKey('log-day-${DateTime(2026, 12, 1).toIso8601String()}'),
    );
    final nov30 = find.byKey(
      ValueKey('log-day-${DateTime(2026, 11, 30).toIso8601String()}'),
    );
    expect(
      find.descendant(of: dec1, matching: find.byType(Divider)),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: nov30, matching: find.byType(Divider)),
      findsNothing,
    );
    expect(find.text('10:09:15 AM'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  test('PDF file name has the site and the time, safe characters only', () {
    final p = PanelData.fromJson({'pnl_id': 1, 'site_name': 'Main Office/2'});
    expect(
      logsPdfFileName(p, DateTime(2026, 12, 15, 14, 32)),
      'FogShield_Logs_Main_Office_2_20261215_1432.pdf',
    );
    expect(
      logsPdfFileName(
        PanelData.fromJson({'pnl_id': 1}),
        DateTime(2026, 1, 2, 3, 4),
      ),
      'FogShield_Logs_20260102_0304.pdf',
    );
  });

  testWidgets('Export builds a PDF and opens the share sheet, no dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final shared = <(Uint8List, String)>[];
    await tester.pumpWidget(
      harness(
        LogsScreen(
          panelData: PanelData.fromJson({'pnl_id': 1, 'site_name': 'TEST'}),
        ),
        overrides: [
          logsServiceProvider.overrideWithValue(
            FakeLogs([
              {'event_name': 'Fire', 'event_time': '01-12-2026 10:09:15'},
              {'event_name': 'Tamper', 'event_time': '30-11-2026 22:00:00'},
            ]),
          ),
          pdfSharerProvider.overrideWithValue((bytes, name) async {
            shared.add((bytes, name));
          }),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('logs-export')));
      for (var i = 0; i < 100 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    expect(find.byType(Dialog), findsNothing);
    expect(shared, hasLength(1));
    final (bytes, name) = shared.single;
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(name, startsWith('FogShield_Logs_TEST_'));
    expect(name, endsWith('.pdf'));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}
