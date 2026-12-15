import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/presentation/screens/about_us.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';

import '../helpers/app_harness.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

Future<void> show(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(harness(page));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  setUp(setUpHarness);

  testWidgets(
    'every page gets the adaptive surface bar: title, subtitle, actions',
    (tester) async {
      var backs = 0;
      await show(
        tester,
        Scaffold(
          appBar: CustomAppBar(
            pageName: 'Logs',
            subtitle: 'Warehouse',
            isFilter: false,
            isDash: false,
            onBack: () => backs++,
            extraActions: [
              TextButton(onPressed: () {}, child: const Text('X')),
            ],
          ),
          body: const SizedBox(),
        ),
      );
      final bar = tester.getRect(find.byKey(const ValueKey('app-bar')));
      expect(bar.left, 0);
      expect(bar.right, 360);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        AppPalette.surface,
      );
      expect(find.text('Logs'), findsOneWidget);
      expect(find.text('Warehouse'), findsOneWidget);
      expect(find.text('X'), findsOneWidget); // page actions on the right

      await tester.tap(find.byTooltip('Back'));
      expect(backs, 1);
      await leave(tester);
    },
  );

  testWidgets('dashboard pages show the menu instead of back', (tester) async {
    await show(
      tester,
      const Scaffold(
        appBar: CustomAppBar(pageName: 'Home', isFilter: false, isDash: true),
        body: SizedBox(),
      ),
    );
    expect(find.byTooltip('Menu'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    await leave(tester);
  });

  testWidgets('pages sit on the grey page colour', (tester) async {
    for (final page in const [AboutUsPage(), ProfilePage()]) {
      await show(tester, page);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      final bg =
          scaffold.backgroundColor ??
          Theme.of(
            tester.element(find.byType(Scaffold).first),
          ).scaffoldBackgroundColor;
      expect(bg, AppPalette.page, reason: '${page.runtimeType}');
      await leave(tester);
    }
  });

  testWidgets('profile menu (⋮) matches adaptive ink on surface bar', (
    tester,
  ) async {
    await show(tester, const ProfilePage());
    final more = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.more_vert_rounded),
        matching: find.byType(IconButton),
      ),
    );
    expect((more.icon as Icon).color, AppPalette.ink);
    await leave(tester);
  });
}
