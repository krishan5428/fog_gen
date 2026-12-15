import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/presentation/widgets/app_drawer.dart';

import '../helpers/app_harness.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

Future<void> openDrawer(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    harness(
      Scaffold(
        drawer: const AppDrawer(),
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Scaffold.of(context).openDrawer(),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  // Start the slide-in, then let it (and the user lookup) finish.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(setUpHarness);

  testWidgets('design N drawer: signed-in user on top, no logo, no icons', (
    tester,
  ) async {
    await openDrawer(tester);
    final drawer = find.byType(Drawer);
    expect(
      find.descendant(of: drawer, matching: find.text('Tester')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('9999999999')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.byType(Image)),
      findsNothing,
    );
    expect(
      find.descendant(of: drawer, matching: find.byType(Icon)),
      findsNothing,
    );
  });

  testWidgets('every menu entry is kept, grouped, in sentence case', (
    tester,
  ) async {
    await openDrawer(tester);
    for (final t in [
      'PANELS',
      'Home',
      'Add panel',
      'ACCOUNT',
      'Profile',
      'Vendor details',
      'SUPPORT',
      'Technical support',
      'Contact us',
      'Enquiry',
      'COMPANY',
      'About us',
      'Official website',
      'Log out',
    ]) {
      await tester.scrollUntilVisible(
        find.text(t),
        80,
        scrollable: find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.textContaining('Version'), findsOneWidget);
  });

  testWidgets('drawer header stands apart from the menu: dark block, '
      'white name', (tester) async {
    await openDrawer(tester);
    final header = tester.widget<Container>(
      find.byKey(const ValueKey('drawer-header')),
    );
    final bg = (header.decoration as BoxDecoration).color!;
    expect(bg.computeLuminance(), lessThan(0.1), reason: 'dark header');
    final name = tester.widget<Text>(find.text('Tester'));
    expect(name.style!.color, Colors.white);
  });

  testWidgets('Log out asks first; Cancel keeps the user in, drawer open', (
    tester,
  ) async {
    await openDrawer(tester);
    final logOut = find.descendant(
      of: find.byType(Drawer),
      matching: find.widgetWithText(TextButton, 'Log out'),
    );
    await tester.ensureVisible(logOut);
    await tester.tap(logOut);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Log out?'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Log out'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Log out?'), findsNothing);
    expect(find.byType(Drawer), findsOneWidget);
  });

  testWidgets('Home closes the drawer', (tester) async {
    await openDrawer(tester);
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Drawer), findsNothing);
  });

  testWidgets('section headings stand out from the entries (brand red, bold)', (
    tester,
  ) async {
    await openDrawer(tester);
    final heading = tester.widget<Text>(find.text('PANELS'));
    final entry = tester.widget<Text>(find.text('Add panel'));
    expect(heading.style!.color, AppPalette.brand);
    expect(heading.style!.fontWeight, FontWeight.w800);
    expect(entry.style!.color, isNot(AppPalette.brand));
  });
}
