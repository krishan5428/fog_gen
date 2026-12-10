import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

/// UI-2.2 shared widgets.
void main() {
  group('AppButton', () {
    testWidgets('primary: capital label, ink fill, tap works', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(AppButton.primary(label: 'Save', onPressed: () => taps++)),
      );
      expect(find.text('SAVE'), findsOneWidget);
      await tester.tap(find.text('SAVE'));
      expect(taps, 1);

      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      final bg = button.style!.backgroundColor!.resolve({});
      expect(bg, AppPalette.ink);
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        AppButton.height,
      );
    });

    testWidgets('secondary is an outlined button', (tester) async {
      await tester.pumpWidget(
        _wrap(AppButton.secondary(label: 'Back', onPressed: () {})),
      );
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.text('BACK'), findsOneWidget);
    });

    testWidgets('loading shows a spinner and blocks taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          AppButton.primary(
            label: 'Save',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('SAVE'), findsNothing);
      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
    });

    testWidgets('null onPressed is disabled', (tester) async {
      await tester.pumpWidget(
        _wrap(const AppButton.primary(label: 'Save', onPressed: null)),
      );
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.enabled, isFalse);
    });
  });

  group('AppTextField', () {
    testWidgets('validator error shows inside a Form', (tester) async {
      final key = GlobalKey<FormState>();
      await tester.pumpWidget(
        _wrap(
          Form(
            key: key,
            child: AppTextField(
              label: 'Mobile',
              validator: (v) => (v ?? '').isEmpty ? 'Required' : null,
            ),
          ),
        ),
      );
      expect(key.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Required'), findsOneWidget);
    });

    testWidgets('counter hidden unless showCounter', (tester) async {
      final c = TextEditingController(text: '123');
      await tester.pumpWidget(
        _wrap(AppTextField(label: 'PIN', controller: c, maxLength: 4)),
      );
      expect(find.text('3/4'), findsNothing);

      await tester.pumpWidget(
        _wrap(
          AppTextField(
            label: 'PIN',
            controller: c,
            maxLength: 4,
            showCounter: true,
          ),
        ),
      );
      expect(find.text('3/4'), findsOneWidget);
    });

    testWidgets('read-only field is grey and can\'t be typed in', (
      tester,
    ) async {
      final c = TextEditingController(text: 'fixed');
      await tester.pumpWidget(
        _wrap(AppTextField(label: 'IMEI', controller: c, readOnly: true)),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
      expect(field.decoration!.fillColor, AppPalette.surfaceMuted);
    });

    testWidgets('obscureText hides the value', (tester) async {
      await tester.pumpWidget(
        _wrap(const AppTextField(label: 'Password', obscureText: true)),
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isTrue,
      );
    });
  });

  testWidgets('AppCard taps and SectionHeader shows capitals', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            SectionHeader(
              'Device',
              action: TextButton(onPressed: () {}, child: const Text('Edit')),
            ),
            AppCard(onTap: () => taps++, child: const Text('Card body')),
          ],
        ),
      ),
    );
    expect(find.text('DEVICE'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    await tester.tap(find.text('Card body'));
    expect(taps, 1);
  });

  group('StateView', () {
    testWidgets('loading shows a spinner', (tester) async {
      await tester.pumpWidget(_wrap(const StateView.loading()));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('empty shows title and message, no Retry', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const StateView.empty(title: 'Nothing here', message: 'Add one.'),
        ),
      );
      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.text('Add one.'), findsOneWidget);
      expect(find.text('RETRY'), findsNothing);
    });

    testWidgets('error Retry calls back', (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        _wrap(StateView.error(onRetry: () => retries++)),
      );
      expect(find.text('Something went wrong'), findsOneWidget);
      await tester.tap(find.text('RETRY'));
      expect(retries, 1);
    });

    testWidgets('pull-to-refresh works even when empty', (tester) async {
      var refreshed = 0;
      await tester.pumpWidget(
        _wrap(
          StateView.empty(
            title: 'Nothing here',
            onRefresh: () async => refreshed++,
          ),
        ),
      );
      await tester.fling(
        find.text('Nothing here'),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();
      expect(refreshed, 1);
    });
  });

  test('every list screen uses StateView', () {
    const screens = [
      'lib/presentation/screens/panel_list/panel_list.dart',
      'lib/presentation/screens/notifications/notifications_screen.dart',
      'lib/presentation/screens/logs/logs_screen.dart',
      'lib/presentation/screens/vendor_profile.dart',
    ];
    for (final path in screens) {
      final src = File(path).readAsStringSync();
      expect(src, contains('StateView.'), reason: path);
      expect(
        src,
        isNot(contains('CircularProgressIndicator(')),
        reason: '$path: use StateView.loading()',
      );
    }
  });

  test('old button / field widgets are gone', () {
    final old = RegExp(r'\b(CustomButton|CustomTextField|FormSection)\b');
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (old.hasMatch(f.readAsStringSync())) offenders.add(f.path);
    }
    expect(offenders, isEmpty, reason: 'use AppButton / AppTextField');
  });
}
