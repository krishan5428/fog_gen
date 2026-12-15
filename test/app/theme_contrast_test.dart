import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/responses/socket_repository.dart';
import 'package:fog_gen_new/app/providers/theme_provider.dart';
import 'package:fog_gen_new/features/mqtt/screens/mqtt_control_screen.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/update_destination_ip_data.dart';
import 'package:fog_gen_new/presentation/dialog/confirmation_dialog.dart';
import 'package:fog_gen_new/presentation/dialog/panel_filter.dart';
import 'package:fog_gen_new/presentation/dialog/panel_type.dart';
import 'package:fog_gen_new/presentation/screens/about_us.dart';
import 'package:fog_gen_new/presentation/screens/account/account_hub_screen.dart';
import 'package:fog_gen_new/presentation/screens/add_number_solitare.dart';
import 'package:fog_gen_new/presentation/screens/add_panel/add_ip_gprs_panel.dart';
import 'package:fog_gen_new/presentation/screens/add_vendor.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/main_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/panel_sr1/panel_sr1_fragment.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/input_controls_widget.dart';
import 'package:fog_gen_new/presentation/screens/main/widgets/output_controls_widget.dart';
import 'package:fog_gen_new/presentation/screens/more_settings/more_settings.dart';
import 'package:fog_gen_new/presentation/screens/more_settings/telephone_no_settings_page.dart';
import 'package:fog_gen_new/presentation/screens/mqtt_panel_details.dart';
import 'package:fog_gen_new/presentation/screens/notifications/notifications_screen.dart';
import 'package:fog_gen_new/presentation/screens/panel_details/panel_details.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/screens/settings/settings_screen.dart';
import 'package:fog_gen_new/presentation/screens/signup.dart';
import 'package:fog_gen_new/presentation/screens/vendor_profile.dart';
import 'package:fog_gen_new/presentation/widgets/control/control_layout.dart';

import '../helpers/app_harness.dart';

/// Light and dark themes: every piece of text on every main screen must
/// stand out from what is painted behind it (at least 3:1), so nothing turns
/// invisible when the user switches theme.
class _FixedTheme extends ThemeModeNotifier {
  _FixedTheme(this.mode);
  final ThemeMode mode;

  @override
  ThemeMode build() => mode;
}

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color? _fill(Widget w) {
  Color? fromDecoration(Decoration? d) => switch (d) {
    BoxDecoration(color: final c?) => c,
    BoxDecoration(gradient: final g?) => g.colors.first,
    ShapeDecoration(color: final c?) => c,
    _ => null,
  };
  return switch (w) {
    ColoredBox(:final color) => color,
    DecoratedBox(:final decoration, :final position)
        when position == DecorationPosition.background =>
      fromDecoration(decoration),
    PhysicalModel(:final color) => color,
    PhysicalShape(:final color) => color,
    Ink(:final decoration) => fromDecoration(decoration),
    InputDecorator(:final decoration) when decoration.filled == true =>
      decoration.fillColor,
    _ => null,
  };
}

/// What is painted behind [element]: the nearest opaque fill, with any
/// see-through fills in between laid over it.
Color _background(Element element) {
  final layers = <Color>[];
  Color? base;
  element.visitAncestorElements((a) {
    final c = _fill(a.widget);
    if (c == null || c.a == 0) return true;
    if (c.a >= 0.99) {
      base = c;
      return false;
    }
    layers.add(c);
    return true;
  });
  var bg = base ?? Colors.white;
  for (final c in layers.reversed) {
    bg = Color.alphaBlend(c, bg);
  }
  return bg;
}

Color? _firstColor(InlineSpan span) {
  Color? found = span.style?.color;
  if (found != null) return found;
  span.visitChildren((child) {
    found ??= child.style?.color;
    return found == null;
  });
  return found;
}

List<String> _lowContrast(WidgetTester tester) {
  final bad = <String>[];
  void check(Element e, String text, Color? fg) {
    if (text.trim().isEmpty) return;
    final ro = e.renderObject;
    if (ro is! RenderBox || !ro.hasSize || ro.size.isEmpty) return;
    // No colour at all: a widget replaced the theme's text style with one
    // that has none (e.g. DropdownButton.style), so the text can vanish.
    if (fg == null) {
      bad.add(
        '"${text.trim().split('\n').first}" '
        '[${e.debugGetCreatorChain(4)}] has no colour',
      );
      return;
    }
    if (fg.a < 0.3) return;
    final bg = _background(e);
    final shown = Color.alphaBlend(fg, bg);
    final ratio = _contrast(shown, bg);
    if (ratio < 3.0) {
      bad.add(
        '"${text.trim().split('\n').first}" [${e.debugGetCreatorChain(4)}] '
        '${ratio.toStringAsFixed(2)}:1 '
        '(text ${shown.toARGB32().toRadixString(16)} on '
        '${bg.toARGB32().toRadixString(16)})',
      );
    }
  }

  for (final e in find.byType(RichText).evaluate()) {
    final w = e.widget as RichText;
    check(e, w.text.toPlainText(), _firstColor(w.text));
  }
  for (final e in find.byType(EditableText).evaluate()) {
    final w = e.widget as EditableText;
    check(e, w.controller.text, w.style.color);
  }
  return bad.toSet().toList();
}

void main() {
  setUp(setUpHarness);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  Widget opener(void Function(BuildContext) open) => Scaffold(
    body: Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => open(context),
          child: const Text('open'),
        ),
      ),
    ),
  );

  final screens = <String, Widget Function()>{
    'Login': () => const LoginScreen(),
    'Sign up': () => const SignUpScreen(),
    'Panel list': () => const PanelListPage(),
    'Notifications': () => const NotificationsScreen(panels: []),
    'Account': () => const AccountHubScreen(standalone: true),
    'Settings': () => const SettingsScreen(),
    'Profile': () => const ProfilePage(),
    'Vendor profile': () => const VendorProfilePage(),
    'Add vendor': () => const AddVendorPage(),
    'About us': () => const AboutUsPage(),
    'SR1 dashboard': () => MainScreen(panelData: testPanel()),
    // The connected SR1 sections (status, inputs, outputs).
    'SR1 connected': () {
      final repo = SocketRepository();
      addTearDown(repo.stopAllActivity);
      return Scaffold(
        body: ProviderScope(
          overrides: [currentSr1SocketProvider.overrideWithValue(repo)],
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: const [
              ControlSection(
                title: 'Status',
                child: PanelSR1Fragment(isUserEvent: false),
              ),
              ControlSection(title: 'Inputs', child: InputControlsWidget()),
              ControlSection(title: 'Outputs', child: OutputControlsWidget()),
            ],
          ),
        ),
      );
    },
    'Panel details': () => PanelDetailsScreen(panelData: testPanel()),
    'More settings': () => MoreSettingsScreen(panelData: testPanel()),
    'Telephone numbers': () => TelephoneNoSettingsPage(panelData: testPanel()),
    'Add number (Solitare)': () =>
        AddNumberSolitarePage(panelData: testPanel()),
    'Logs': () => LogsScreen(panelData: testPanel()),
    'Add panel': () => const AddPanelFormScreen(
      panelType: 'FOGGER PANEL',
      panelName: 'FogShield Pro',
    ),
    'G4 dashboard': () => MqttControlScreen(
      panelName: 'FogShield Pro 4590 cu ft (MG4)',
      panelId: '1001',
      imei: '861919084418721',
      passcode: '1234',
      siteName: 'Test Site',
      panelData: testPanel(imei: '861919084418721', type: '4GCOM'),
    ),
    'G4 device details': () => MqttPanelDetailsScreen(
      panelData: testPanel(imei: '861919084418721', type: '4GCOM'),
    ),
    'Confirm dialog': () => opener(
      (c) => showConfirmationDialog(
        context: c,
        title: 'Log out?',
        message: 'You will need to log in again.',
        confirmText: 'Log out',
        cancelText: 'Cancel',
      ),
    ),
    'Panel type dialog': () => opener(
      (c) => showDialog(context: c, builder: (_) => const PanelTypeDialog()),
    ),
    'Destination IP sheet': () => opener(
      (c) => showDestinationIPUpdateData(
        c,
        'S*002#1#2#182.73.129.27#05600*E',
        SocketRepository(),
        'CMS 1',
      ),
    ),
    'Panel filter sheet': () => opener(
      (c) => showPanelFilterSheet(
        c,
        sites: const ['Home', 'Office'],
        showType: true,
        current: const PanelFilterChoice(site: 'Home', type: '4GCOM'),
      ),
    ),
  };

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    screens.forEach((name, make) {
      testWidgets('${mode.name}: $name text is readable', (tester) async {
        phone(tester);
        await tester.pumpWidget(
          harness(
            make(),
            panels: [testPanel(accNo: '1')],
            overrides: [
              themeModeProvider.overrideWith(() => _FixedTheme(mode)),
            ],
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        if (find.text('open').evaluate().isNotEmpty) {
          await tester.tap(find.text('open'));
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(_lowContrast(tester), isEmpty);
        await leave(tester);
      });
    });
  }

  // Screens this test cannot open (they need a live G4 connection) are
  // held to the same rule in their source: no fixed light colours.
  test('no screen uses a fixed light-only colour', () {
    final fixed = RegExp(
      r'AppPalette\.(ink|inkSoft|muted|page|surface|surfaceMuted|border|'
      r'borderStrong)\b|backgroundColor: Colors\.white\s*[,)]|'
      r'fillColor:[^,]*Colors\.white\s*[,)]',
    );
    const allowed = {
      'lib/app/design_tokens.dart', // defines them
      'lib/app/app_theme.dart', // light theme
      'lib/core/utils/toast_helper.dart', // filled toasts, same in both
      'lib/presentation/screens/main/sr1_toasts.dart', // same
      'lib/app/fogshield_app.dart', // push toast, white card in both
    };
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (allowed.contains(f.path)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        // Filled toasts keep one colour in both themes.
        if (lines[i].contains(
          RegExp('primaryColor:|toastColor|// same in both themes'),
        )) {
          continue;
        }
        if (fixed.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });
}
