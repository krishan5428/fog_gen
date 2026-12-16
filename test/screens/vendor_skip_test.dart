import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/data/pojo/vendor_data.dart';
import 'package:fog_gen_new/core/repo/vendor_repo.dart';
import 'package:fog_gen_new/core/responses/add_vendor_response.dart';
import 'package:fog_gen_new/core/responses/get_vendor_response.dart';
import 'package:fog_gen_new/presentation/screens/add_vendor.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/vendor_profile.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';

import '../helpers/app_harness.dart';

/// UI-1.4: the vendor step can be skipped; Home reminds the user until a
/// vendor is added.

const _bannerText =
    'Add your vendor so we know who installs and services '
    'your panels.';

VendorData vendor() => VendorData(
  user_id: '3',
  vendor_name: 'Acme',
  vendor_email: 'a@acme.in',
  vendor_mobile: '9000000000',
  vendor_address: 'Delhi',
);

/// What the server says about the user's vendor.
class ServerVendorRepo extends Fake implements VendorRepo {
  ServerVendorRepo(this.vendors, {this.addSuccess = true, this.addMsg});

  final List<VendorData> vendors;
  final bool addSuccess;
  final String? addMsg;
  int calls = 0;
  int addCalls = 0;
  int updateCalls = 0;

  @override
  Future<GetVendorResponse> getVendor(String userId) async {
    calls++;
    return GetVendorResponse(status: vendors.isNotEmpty, vendorData: vendors);
  }

  @override
  Future<AddVendorResponse> addVendor(
    String userId,
    String vendorName,
    String vendorEmail,
    String vendorMobile,
    String vendorAddress,
    String createdAt,
  ) async {
    addCalls++;
    return AddVendorResponse(
      status: addSuccess,
      msg: addMsg ?? (addSuccess ? 'Vendor added' : 'Server rejected vendor'),
      vendorId: addSuccess ? 1 : 0,
    );
  }

  @override
  Future<AddVendorResponse> updateVendor(
    String userId,
    String vendorName,
    String vendorEmail,
    String vendorMobile,
    String vendorAddress,
  ) async {
    updateCalls++;
    return AddVendorResponse(
      status: addSuccess,
      msg:
          addMsg ??
          (addSuccess
              ? 'Vendor details updated successfully'
              : 'Server rejected vendor update'),
      vendorId: addSuccess ? 1 : 0,
    );
  }
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> openHome(WidgetTester tester, {VendorRepo? vendorRepo}) async {
  phone(tester);
  await tester.pumpWidget(
    harness(
      const PanelListPage(),
      panels: [testPanel()],
      vendorRepo: vendorRepo,
    ),
  );
  await settle(tester);
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

Future<void> fillVendorForm(WidgetTester tester) async {
  await tester.enterText(find.byKey(const ValueKey('vendor-name')), 'Acme');
  await tester.enterText(
    find.byKey(const ValueKey('vendor-mobile')),
    '9000000000',
  );
  await tester.enterText(
    find.byKey(const ValueKey('vendor-email')),
    'a@acme.in',
  );
  await tester.enterText(find.byKey(const ValueKey('vendor-address')), 'Delhi');
  await tester.pump();

  final submit = find.byKey(const ValueKey('vendor-submit'));
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await settle(tester);
}

void main() {
  setUp(setUpHarness);

  group('Home banner', () {
    testWidgets('server says no vendor → banner; tap opens Add Vendor', (
      tester,
    ) async {
      await openHome(tester, vendorRepo: ServerVendorRepo(const []));
      expect(find.text(_bannerText), findsOneWidget);

      await tester.tap(find.text(_bannerText));
      await settle(tester);
      expect(find.byType(AddVendorPage), findsOneWidget);
      await leave(tester);
    });

    testWidgets('vendor saved on the phone → no banner, no server call', (
      tester,
    ) async {
      await SharedPreferenceHelper.saveVendorData(vendor());
      final repo = ServerVendorRepo(const []);
      await openHome(tester, vendorRepo: repo);
      expect(find.text(_bannerText), findsNothing);
      expect(repo.calls, 0);
      await leave(tester);
    });

    testWidgets('server has a vendor → no banner, and it is saved', (
      tester,
    ) async {
      await openHome(tester, vendorRepo: ServerVendorRepo([vendor()]));
      expect(find.text(_bannerText), findsNothing);
      expect(
        (await SharedPreferenceHelper.getVendorData())?.vendor_name,
        'Acme',
      );
      await leave(tester);
    });

    testWidgets('server unreachable → no banner (never nag on a guess)', (
      tester,
    ) async {
      await openHome(tester); // NoVendorRepo: every call throws
      expect(find.text(_bannerText), findsNothing);
      await leave(tester);
    });
  });

  group('Add Vendor', () {
    for (final height in [640.0, 568.0]) {
      testWidgets('small phone (320x$height) with the keyboard open: '
          'nothing cut off, Skip still reachable', (tester) async {
        tester.view.physicalSize = Size(320, height);
        tester.view.devicePixelRatio = 1;
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(harness(const AddVendorPage()));
        await settle(tester);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('Skip for now'));
        await tester.tap(find.text('Skip for now'));
        await settle(tester);
        expect(find.byType(PanelListPage), findsOneWidget);
        await leave(tester);
      });
    }

    testWidgets('right after login (nothing below): Skip for now → Home', (
      tester,
    ) async {
      phone(tester);
      await tester.pumpWidget(harness(const AddVendorPage()));
      await settle(tester);

      await tester.ensureVisible(find.text('Skip for now'));
      await tester.tap(find.text('Skip for now'));
      await settle(tester);
      expect(find.byType(AddVendorPage), findsNothing);
      expect(find.byType(PanelListPage), findsOneWidget);
      await leave(tester);
    });

    testWidgets('from the banner: Skip for now → same Home, banner stays', (
      tester,
    ) async {
      await openHome(tester, vendorRepo: ServerVendorRepo(const []));
      final homeBefore = tester.element(find.byType(PanelListPage));
      await tester.tap(find.text(_bannerText));
      await settle(tester);

      await tester.ensureVisible(find.text('Skip for now'));
      await tester.tap(find.text('Skip for now'));
      await settle(tester);
      expect(find.byType(AddVendorPage), findsNothing);
      expect(
        identical(tester.element(find.byType(PanelListPage)), homeBefore),
        isTrue,
      );
      expect(find.text(_bannerText), findsOneWidget);
      await leave(tester);
    });

    testWidgets('inline validation blocks submit and clears when fixed', (
      tester,
    ) async {
      phone(tester);
      final repo = ServerVendorRepo(const []);
      await tester.pumpWidget(harness(const AddVendorPage(), vendorRepo: repo));
      await settle(tester);

      // Opened at root (after login/signup): no back button, only Skip for now.
      expect(find.byTooltip('Back'), findsNothing);

      final submit = find.byKey(const ValueKey('vendor-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await settle(tester);

      expect(repo.addCalls, 0);
      expect(find.text('Vendor Name is required'), findsOneWidget);
      expect(find.text('Mobile number is required'), findsOneWidget);
      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Address is required'), findsOneWidget);

      // Invalid mobile length, non-6-9 start, short name, and invalid email show specific hints.
      await tester.enterText(find.byKey(const ValueKey('vendor-name')), 'A');
      await tester.enterText(
        find.byKey(const ValueKey('vendor-mobile')),
        '12345',
      );
      await tester.enterText(
        find.byKey(const ValueKey('vendor-email')),
        'not-an-email',
      );
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await settle(tester);

      expect(repo.addCalls, 0);
      expect(
        find.text('Vendor Name must be at least 2 characters'),
        findsOneWidget,
      );
      expect(
        find.text('Enter a valid 10-digit mobile number'),
        findsOneWidget,
      );
      expect(find.text('Enter a valid email address'), findsOneWidget);

      // 10 digits not starting 6-9 is rejected too.
      await tester.enterText(find.byKey(const ValueKey('vendor-name')), 'Acme');
      await tester.enterText(
        find.byKey(const ValueKey('vendor-mobile')),
        '5899446573',
      );
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await settle(tester);

      expect(repo.addCalls, 0);
      expect(find.text('Vendor Name is required'), findsNothing);
      expect(
        find.text('Mobile number must start with 6, 7, 8 or 9'),
        findsOneWidget,
      );
      expect(find.text('Enter a valid email address'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('server failure surfaces exact backend error inline', (
      tester,
    ) async {
      phone(tester);
      final repo = ServerVendorRepo(
        const [],
        addSuccess: false,
        addMsg: 'Invalid vendor phone format',
      );
      await tester.pumpWidget(harness(const AddVendorPage(), vendorRepo: repo));
      await settle(tester);

      await fillVendorForm(tester);

      expect(repo.addCalls, 1);
      expect(find.byType(AddVendorPage), findsOneWidget);
      expect(find.text('Invalid vendor phone format'), findsWidgets);

      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 5));
      }
      await leave(tester);
    });

    testWidgets('from the banner: vendor added → back to Home, banner gone', (
      tester,
    ) async {
      await openHome(tester, vendorRepo: ServerVendorRepo(const []));
      await tester.tap(find.text(_bannerText));
      await settle(tester);

      await fillVendorForm(tester);

      expect(find.byType(AddVendorPage), findsNothing);
      expect(find.byType(PanelListPage), findsOneWidget);
      expect(find.text(_bannerText), findsNothing);
      // Let the "Vendor added" snackbar finish before tearing down.
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 5));
      }
      await leave(tester);
    });
  });

  group('Vendor profile', () {
    testWidgets('no vendor: Add vendor button, no Delete; adding one shows '
        'it with Delete', (tester) async {
      phone(tester);
      await tester.pumpWidget(
        harness(
          const VendorProfilePage(),
          vendorRepo: ServerVendorRepo(const []),
        ),
      );
      await settle(tester);
      expect(find.text('No vendor added'), findsOneWidget);
      expect(find.byKey(const ValueKey('vendor-delete')), findsNothing);

      await tester.tap(find.text('ADD VENDOR'));
      await settle(tester);
      expect(find.byType(AddVendorPage), findsOneWidget);
      await fillVendorForm(tester);

      expect(find.byType(AddVendorPage), findsNothing);
      expect(find.byType(VendorProfilePage), findsOneWidget);
      expect(find.text('Acme'), findsOneWidget);
      expect(find.byKey(const ValueKey('vendor-delete')), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 5));
      }
      await leave(tester);
    });

    testWidgets('a vendor saved on the phone: details, Edit and Delete, no Add', (
      tester,
    ) async {
      phone(tester);
      await SharedPreferenceHelper.saveVendorData(vendor());
      await tester.pumpWidget(harness(const VendorProfilePage()));
      await settle(tester);
      expect(find.text('Acme'), findsOneWidget);
      expect(find.byKey(const ValueKey('vendor-edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('vendor-delete')), findsOneWidget);
      expect(find.text('ADD VENDOR'), findsNothing);
      await leave(tester);
    });

    testWidgets('tapping Edit Vendor prefills form, validates, and updates profile', (
      tester,
    ) async {
      phone(tester);
      await SharedPreferenceHelper.setLoginState(true, 3, 'android');
      await SharedPreferenceHelper.saveVendorData(vendor());
      final repo = ServerVendorRepo([vendor()]);
      await tester.pumpWidget(
        harness(const VendorProfilePage(), vendorRepo: repo),
      );
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('vendor-edit')));
      await settle(tester);

      expect(find.byType(AddVendorPage), findsOneWidget);
      expect(find.text('Edit Vendor'), findsOneWidget);
      expect(find.text('Skip for now'), findsNothing);
      expect(find.text('UPDATE VENDOR'), findsOneWidget);
      expect(find.text('Acme'), findsOneWidget);
      expect(find.text('9000000000'), findsOneWidget);
      expect(find.text('a@acme.in'), findsOneWidget);
      expect(find.text('Delhi'), findsOneWidget);

      // Submit button stays disabled when no edits have been made.
      await tester.tap(find.byKey(const ValueKey('vendor-submit')));
      await settle(tester);
      expect(repo.updateCalls, 0);

      // Invalid edit triggers inline validation before sending.
      await tester.enterText(
        find.byKey(const ValueKey('vendor-mobile')),
        '12345',
      );
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('vendor-submit')));
      await tester.tap(find.byKey(const ValueKey('vendor-submit')));
      await settle(tester);
      expect(repo.updateCalls, 0);
      expect(
        find.text('Enter a valid 10-digit mobile number'),
        findsOneWidget,
      );

      // Valid edits submit via updateVendor and refresh VendorProfilePage.
      await tester.enterText(
        find.byKey(const ValueKey('vendor-name')),
        'Acme Updated',
      );
      await tester.enterText(
        find.byKey(const ValueKey('vendor-mobile')),
        '9876543210',
      );
      await tester.enterText(
        find.byKey(const ValueKey('vendor-email')),
        'support@acme.in',
      );
      await tester.enterText(
        find.byKey(const ValueKey('vendor-address')),
        'Noida Sector 62',
      );
      await tester.pump();

      await tester.ensureVisible(find.byKey(const ValueKey('vendor-submit')));
      await tester.tap(find.byKey(const ValueKey('vendor-submit')));
      await settle(tester);

      expect(repo.updateCalls, 1);
      expect(repo.addCalls, 0);
      expect(find.byType(AddVendorPage), findsNothing);
      expect(find.byType(VendorProfilePage), findsOneWidget);
      expect(find.text('Acme Updated'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
      expect(find.text('support@acme.in'), findsOneWidget);
      expect(find.text('Noida Sector 62'), findsOneWidget);

      final saved = await SharedPreferenceHelper.getVendorData();
      expect(saved?.vendor_name, 'Acme Updated');
      expect(saved?.vendor_mobile, '9876543210');

      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 5));
      }
      await leave(tester);
    });
  });
}
