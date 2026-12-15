import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fog_gen_new/features/mqtt/screens/add_mqtt_panel.dart';
import 'package:fog_gen_new/presentation/dialog/panel_type.dart';
import 'package:fog_gen_new/presentation/screens/about_us.dart';
import 'package:fog_gen_new/presentation/screens/add_number_solitare.dart';
import 'package:fog_gen_new/presentation/screens/add_panel/add_ip_gprs_panel.dart';
import 'package:fog_gen_new/presentation/screens/add_vendor.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/logs/logs_screen.dart';
import 'package:fog_gen_new/presentation/screens/main/main_screen.dart';
import 'package:fog_gen_new/presentation/screens/more_settings/more_settings.dart';
import 'package:fog_gen_new/presentation/screens/more_settings/telephone_no_settings_page.dart';
import 'package:fog_gen_new/presentation/screens/mqtt_panel_details.dart';
import 'package:fog_gen_new/presentation/screens/panel_details/panel_details.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/profile.dart';
import 'package:fog_gen_new/presentation/screens/signup.dart';
import 'package:fog_gen_new/presentation/screens/vendor_profile.dart';
import 'package:fog_gen_new/presentation/widgets/panel_item.dart';

import '../helpers/app_harness.dart';

/// Each screen must build inside the app's providers without throwing.
/// Network is disabled and panels point at a closed local port.
void main() {
  setUp(setUpHarness);

  // A small, common Android phone (360 x 800 dp).
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  final screens = <String, Widget Function()>{
    'Login': () => const LoginScreen(),
    'Sign up': () => const SignUpScreen(),
    'Panel list': () => const PanelListPage(),
    'Add panel (FogShield)': () => const AddPanelFormScreen(
      panelType: 'FOGGER PANEL',
      panelName: 'FogShield Pro',
    ),
    'Add G4 device': () => const AddMqttPanelPage(
      panelType: 'FIRE PANEL',
      panelName: 'FIRE PANEL-4 ZONE - F04L G4',
    ),
    'Panel details': () => PanelDetailsScreen(panelData: testPanel()),
    'G4 device details': () => MqttPanelDetailsScreen(
      panelData: testPanel(imei: '861919084418721', type: '4GCOM'),
    ),
    'More settings': () => MoreSettingsScreen(panelData: testPanel()),
    'Telephone numbers': () => TelephoneNoSettingsPage(panelData: testPanel()),
    'Add number (Solitare)': () =>
        AddNumberSolitarePage(panelData: testPanel()),
    'Logs': () => LogsScreen(panelData: testPanel()),
    'SR1 control (main)': () => MainScreen(panelData: testPanel()),
    'Profile': () => const ProfilePage(),
    'Vendor profile': () => const VendorProfilePage(),
    'Add vendor': () => const AddVendorPage(),
    'About us': () => const AboutUsPage(),
  };

  screens.forEach((name, make) {
    testWidgets('$name builds', (tester) async {
      phone(tester);
      await tester.pumpWidget(harness(make()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.byType(Scaffold), findsWidgets);

      // Unmount and let pending timers run out.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  });

  // G4 device details read the saved user's role, as in FireNex.
  Future<void> openG4Details(WidgetTester tester, String? role) async {
    phone(tester);
    final user = {
      'usr_id': 3,
      'name': 'Tester',
      'mobile': '9999999999',
      'role': ?role,
    };
    SharedPreferences.setMockInitialValues({
      'is_logged_in': true,
      'login_backend': 'fogshield',
      'user_id': 3,
    });
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-jwt-token',
      'user_data': jsonEncode(user),
    });
    await tester.pumpWidget(
      harness(
        MqttPanelDetailsScreen(
          panelData: testPanel(imei: '861919084418721', type: '4GCOM'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.scrollUntilVisible(
      find.byIcon(role == null ? Icons.delete : Icons.send),
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }

  testWidgets('G4 details: a customer (FogShield default) sees DELETE DEVICE', (
    tester,
  ) async {
    await openG4Details(tester, null);
    expect(find.text('DELETE DEVICE'), findsOneWidget);
    expect(find.text('RELEASE TO MARKET'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('G4 details: a factory worker sees RELEASE TO MARKET '
      '(FireNex behaviour)', (tester) async {
    await openG4Details(tester, 'factory_worker');
    expect(find.text('RELEASE TO MARKET'), findsOneWidget);
    expect(find.text('DELETE DEVICE'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  // Add panel: product → price-list model → the form that model needs.
  Future<void> openPanelTypeDialog(WidgetTester tester) async {
    phone(tester);
    await tester.pumpWidget(
      harness(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog(
                context: context,
                builder: (_) => const PanelTypeDialog(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> pickModel(
    WidgetTester tester,
    String product,
    String code,
  ) async {
    await tester.tap(find.text(product));
    await tester.pumpAndSettle();
    final tile = find.byKey(ValueKey('model-$code'));
    await tester.scrollUntilVisible(
      tile,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets('Panel type dialog: only Pro and Nexus (no Edge, no FireNex '
      'G4 fire panels)', (tester) async {
    await openPanelTypeDialog(tester);
    expect(find.text('FogShield Pro'), findsOneWidget);
    expect(find.text('FogShield Nexus'), findsOneWidget);
    expect(find.text('FogShield Edge'), findsNothing);
    expect(find.textContaining('F04L G4'), findsNothing);
    await leave(tester);
  });

  testWidgets('Pro lists its 8 price-list models, Nexus its 4', (tester) async {
    await openPanelTypeDialog(tester);
    await tester.tap(find.text('FogShield Pro'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('model-SEC FSG1A MG4I')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.text('FogShield Nexus'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('model-SEC FSAG1A MG4I')), findsOneWidget);
    expect(find.byKey(const ValueKey('model-SEC FSG1A MG4I')), findsNothing);
    await leave(tester);
  });

  testWidgets('model card: device name, size below it, arrow centred', (
    tester,
  ) async {
    await openPanelTypeDialog(tester);
    await tester.tap(find.text('FogShield Pro'));
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('model-SEC FSG1A MG4I'));
    final name = find.descendant(
      of: card,
      matching: find.text('SEC FSG1A MG4I'),
    );
    final size = find.descendant(of: card, matching: find.text('4590 cu ft'));
    final arrow = find.descendant(
      of: card,
      matching: find.byIcon(Icons.chevron_right),
    );
    expect(name, findsOneWidget);
    expect(size, findsOneWidget);
    expect(arrow, findsOneWidget);
    expect(
      tester.getCenter(size).dy,
      greaterThan(tester.getCenter(name).dy),
      reason: 'size is below the name',
    );
    expect(
      tester.getCenter(arrow).dy,
      closeTo(tester.getCenter(card).dy, 1.5),
      reason: 'arrow is vertically centred in the card',
    );
    await leave(tester);
  });

  testWidgets('model card icon: MG4I = IP (lan), MG4 = 4G (cell tower)', (
    tester,
  ) async {
    await openPanelTypeDialog(tester);
    await tester.tap(find.text('FogShield Pro'));
    await tester.pumpAndSettle();

    Finder inCard(String code, IconData icon) => find.descendant(
      of: find.byKey(ValueKey('model-$code')),
      matching: find.byIcon(icon),
    );
    expect(inCard('SEC FSG1A MG4I', Icons.lan), findsOneWidget);
    expect(inCard('SEC FSG1A MG4I', Icons.cell_tower), findsNothing);

    final mg4 = find.byKey(const ValueKey('model-SEC FSG1A MG4'));
    await tester.scrollUntilVisible(
      mg4,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(inCard('SEC FSG1A MG4', Icons.cell_tower), findsOneWidget);
    expect(inCard('SEC FSG1A MG4', Icons.lan), findsNothing);
    await leave(tester);
  });

  testWidgets('MG4I model → IP form, with the model\'s panel name', (
    tester,
  ) async {
    await openPanelTypeDialog(tester);
    await pickModel(tester, 'FogShield Pro', 'SEC FSG1E MG4I');
    final form = tester.widget<AddPanelFormScreen>(
      find.byType(AddPanelFormScreen),
    );
    expect(form.panelName, 'FogShield Pro 17500 cu ft (MG4I)');
    expect(form.panelType, 'FOGGER PANEL');
    await leave(tester);
  });

  testWidgets('MG4 model → G4 (MQTT) form, with the model\'s panel name', (
    tester,
  ) async {
    await openPanelTypeDialog(tester);
    await pickModel(tester, 'FogShield Nexus', 'SEC FSAG1B MG4');
    final form = tester.widget<AddMqttPanelPage>(find.byType(AddMqttPanelPage));
    expect(form.panelName, 'FogShield Nexus 7000 cu ft (MG4)');
    expect(find.byType(AddPanelFormScreen), findsNothing);
    await leave(tester);
  });

  testWidgets('Panel card: IP and G4 (MG4) cards use the same FogShield '
      'names; only the G4 card has CONNECT', (tester) async {
    await tester.pumpWidget(
      harness(
        Scaffold(
          body: ListView(
            children: [
              PanelCard(panelData: testPanel()),
              PanelCard(
                panelData: testPanel(
                  name: 'FogShield Pro 4590 cu ft (MG4)',
                  type: '4GCOM',
                  imei: '861919084418721',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('TRIGGER FOGGER'), findsNWidgets(2));
    expect(find.text('ALARM RESET'), findsNWidgets(2));
    expect(find.text('SOUNDER OFF'), findsNWidgets(2));
    expect(find.text('LOGS'), findsNWidgets(2));
    expect(find.text('CONNECT'), findsNWidgets(2));
    expect(find.text('EXTENDED VIEW'), findsNothing);
    // FireNex fire-panel names are not used on FogShield cards.
    expect(find.text('EVACUATE'), findsNothing);
    expect(find.text('SILENCE'), findsNothing);

    // Same grouped hierarchy on both cards:
    // Row 1: ALARM RESET | SOUNDER OFF
    // Row 2: TRIGGER FOGGER
    // Row 3: LOGS | CONNECT
    for (var card = 0; card < 2; card++) {
      Offset at(String text) => tester.getCenter(find.text(text).at(card));
      final reset = at('ALARM RESET');
      final sounder = at('SOUNDER OFF');
      final fog = at('TRIGGER FOGGER');
      final logs = at('LOGS');
      final last = at('CONNECT');
      expect(reset.dy, closeTo(sounder.dy, 1), reason: 'card $card row 1');
      expect(reset.dx, lessThan(sounder.dx), reason: 'card $card: reset left');
      expect(fog.dy, greaterThan(reset.dy), reason: 'card $card row 2');
      expect(logs.dy, closeTo(last.dy, 1), reason: 'card $card row 3');
      expect(logs.dx, lessThan(last.dx), reason: 'card $card: logs left');
      expect(logs.dy, greaterThan(fog.dy), reason: 'card $card rows 2 -> 3');
    }
  });
}
