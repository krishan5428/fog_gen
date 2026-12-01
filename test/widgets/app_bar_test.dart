import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/constants/app_colors.dart';
import 'package:fog_gen_new/presentation/screens/about_us.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/widgets/app_bar.dart';

import '../helpers/app_harness.dart';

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

  testWidgets('every page gets the same floating bar: inset, logo, title', (
    tester,
  ) async {
    var backs = 0;
    await show(
      tester,
      Scaffold(
        appBar: CustomAppBar(
          pageName: 'Logs',
          isFilter: false,
          isDash: false,
          onBack: () => backs++,
          extraActions: [TextButton(onPressed: () {}, child: const Text('X'))],
        ),
        body: const SizedBox(),
      ),
    );
    final bar = tester.getRect(find.byKey(const ValueKey('app-bar')));
    expect(bar.left, greaterThan(0));
    expect(bar.right, lessThan(360));
    expect(find.text('Logs'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget); // logo tile
    expect(find.text('X'), findsOneWidget); // page actions on the right
    expect(find.byType(AppBar), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    expect(backs, 1);
    await leave(tester);
  });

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

  testWidgets(
    'pages sit on the grey page colour, so the white bar stands out',
    (tester) async {
      for (final page in const [AboutUsPage(), ProfilePage()]) {
        await show(tester, page);
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        final bg =
            scaffold.backgroundColor ??
            Theme.of(
              tester.element(find.byType(Scaffold).first),
            ).scaffoldBackgroundColor;
        expect(bg, AppColors.pageBackground, reason: '${page.runtimeType}');
        await leave(tester);
      }
    },
  );

  testWidgets('profile menu (⋮) is dark on the white bar', (tester) async {
    await show(tester, const ProfilePage());
    final more = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.more_vert),
        matching: find.byType(IconButton),
      ),
    );
    expect((more.icon as Icon).color, isNot(Colors.white));
    await leave(tester);
  });
}
