import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

import '../helpers/app_harness.dart';

/// Messages are toasts (toastification), styled like Securico X.
void main() {
  setUp(setUpHarness);

  test('no snackbars left in lib/: everything goes through ToastHelper', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i].trim();
        if (l.startsWith('//') || l.startsWith('///')) continue;
        if (l.contains('SnackBarHelper') ||
            l.contains('showSnackBar') ||
            l.contains('SnackBar(')) {
          offenders.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty);
  });

  test('one toast style: only ToastHelper calls toastification.show', () {
    // The push alert shown while the app is open stays different on
    // purpose (top of the screen, 5 s): it is an alarm, not feedback.
    const allowed = {
      'lib/core/utils/toast_helper.dart',
      'lib/app/fogshield_app.dart',
    };
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (allowed.contains(f.path)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('toastification.show(')) {
          offenders.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty);
  });

  late BuildContext ctx;

  Future<void> pumpHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      harness(
        Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> showAndSettleIn(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the message at the bottom of the screen', (tester) async {
    await pumpHost(tester);
    ToastHelper.show(ctx, 'Device updated successfully');
    await showAndSettleIn(tester);
    final text = find.text('Device updated successfully');
    expect(text, findsOneWidget);
    expect(tester.getCenter(text).dy, greaterThan(852 / 2));
    await finish(tester);
  });

  testWidgets('a new toast replaces the old one (no stacking)', (tester) async {
    await pumpHost(tester);
    ToastHelper.show(ctx, 'First message');
    await showAndSettleIn(tester);
    ToastHelper.show(ctx, 'Second message');
    await showAndSettleIn(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('First message'), findsNothing);
    expect(find.text('Second message'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('closes by itself after about 3 s', (tester) async {
    await pumpHost(tester);
    ToastHelper.show(ctx, 'Saved');
    await showAndSettleIn(tester);
    expect(find.text('Saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
  });

  for (final c in [
    ('Device updated successfully', Icons.check_circle_outline),
    ('Verification code sent to a***@x.in', Icons.check_circle_outline),
    ('Failed to delete number.', Icons.error_outline),
    ('Invalid verification code.', Icons.error_outline),
  ]) {
    testWidgets('"${c.$1}" gets the right type icon', (tester) async {
      await pumpHost(tester);
      ToastHelper.show(ctx, c.$1);
      await showAndSettleIn(tester);
      expect(find.byIcon(c.$2), findsOneWidget);
      await finish(tester);
    });
  }

  testWidgets('a given type wins over the wording', (tester) async {
    await pumpHost(tester);
    ToastHelper.error(ctx, 'Saved, but the panel did not answer');
    await showAndSettleIn(tester);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a screen can set its own colour, icon and a longer time', (
    tester,
  ) async {
    await pumpHost(tester);
    ToastHelper.show(
      ctx,
      'Pulse command sent successfully.',
      title: 'Panic Alarm Pulsed',
      color: const Color(0xFF123456),
      icon: Icons.crisis_alert,
      duration: const Duration(seconds: 4),
    );
    await showAndSettleIn(tester);
    expect(find.text('Panic Alarm Pulsed'), findsOneWidget);
    expect(find.byIcon(Icons.crisis_alert), findsOneWidget);
    final filled = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .any((d) => d.color?.toARGB32() == 0xFF123456);
    expect(filled, isTrue, reason: 'the toast uses the given colour');

    // Still up after 3.5 s (default would have closed it), gone after 4.
    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.text('Panic Alarm Pulsed'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Panic Alarm Pulsed'), findsNothing);
  });
}
