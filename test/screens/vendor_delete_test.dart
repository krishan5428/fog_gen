import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/providers/vendor_provider.dart';
import 'package:fog_gen_new/core/data/pojo/vendor_data.dart';
import 'package:fog_gen_new/core/repo/vendor_repo.dart';
import 'package:fog_gen_new/core/responses/del_vendor_response.dart';
import 'package:fog_gen_new/core/responses/get_vendor_response.dart';
import 'package:fog_gen_new/presentation/screens/login.dart';
import 'package:fog_gen_new/presentation/screens/panel_list/panel_list.dart';
import 'package:fog_gen_new/presentation/screens/vendor_profile.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';

import '../helpers/app_harness.dart';

/// The vendor is optional: deleting it must not log the user out.
class _DeletingVendorRepo extends Fake implements VendorRepo {
  int deletes = 0;

  @override
  Future<DeleteVendorResponse> deleteVendor(String vendorMobile) async {
    deletes++;
    return DeleteVendorResponse(status: true, msg: 'Deleted');
  }
}

void main() {
  setUp(setUpHarness);

  testWidgets('Delete vendor keeps the user logged in and shows Add vendor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await SharedPreferenceHelper.setLoginState(true, 3, 'android');
    await SharedPreferenceHelper.saveVendorData(
      VendorData(
        user_id: '3',
        vendor_name: 'Acme',
        vendor_email: 'a@acme.in',
        vendor_mobile: '9000000000',
        vendor_address: 'Delhi',
      ),
    );
    final repo = _DeletingVendorRepo();
    await tester.pumpWidget(
      harness(const VendorProfilePage(), vendorRepo: repo),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Acme'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('vendor-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DELETE'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(repo.deletes, 1);
    // Still on Vendor Profile, now empty, with Add vendor; no Login.
    expect(find.byType(VendorProfilePage), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('No vendor added'), findsOneWidget);
    expect(find.text('ADD VENDOR'), findsOneWidget);
    expect(find.text('Vendor deleted'), findsOneWidget);
    expect(await SharedPreferenceHelper.getLoginState(), isTrue);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(VendorProfilePage)),
      listen: false,
    );
    expect(container.read(vendorProvider).vendor, isNull);
    expect(container.read(authProvider).event, isNot(AuthEvent.loggedOut));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('Home shows the Add vendor banner again after a delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await SharedPreferenceHelper.saveVendorData(
      VendorData(
        user_id: '3',
        vendor_name: 'Acme',
        vendor_email: 'a@acme.in',
        vendor_mobile: '9000000000',
        vendor_address: 'Delhi',
      ),
    );
    await tester.pumpWidget(
      harness(
        const PanelListPage(),
        panels: [testPanel()],
        vendorRepo: _DeletingVendorRepo(),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    const banner =
        'Add your vendor so we know who installs and services '
        'your panels.';
    expect(find.text(banner), findsNothing);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(PanelListUI)),
      listen: false,
    );
    await tester.runAsync(
      () => container
          .read(vendorProvider.notifier)
          .deleteVendor(mobile: '9000000000'),
    );
    await tester.pump();
    expect(find.text(banner), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('a vendor found by Home reaches the vendor state (Account '
      'shows its name)', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await SharedPreferenceHelper.setLoginState(true, 3, 'android');
    // Nothing saved on the phone; the server has a vendor.
    await tester.pumpWidget(
      harness(
        const PanelListPage(),
        panels: [testPanel()],
        vendorRepo: _ServerHasVendorRepo(),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PanelListUI)),
      listen: false,
    );
    expect(container.read(vendorProvider).vendor?.vendor_name, 'Acme');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}

class _ServerHasVendorRepo extends Fake implements VendorRepo {
  @override
  Future<GetVendorResponse> getVendor(String userId) async => GetVendorResponse(
    status: true,
    vendorData: [
      VendorData(
        user_id: '3',
        vendor_name: 'Acme',
        vendor_email: 'a@acme.in',
        vendor_mobile: '9000000000',
        vendor_address: 'Delhi',
      ),
    ],
  );
}
