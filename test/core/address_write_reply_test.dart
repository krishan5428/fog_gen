import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/presentation/bottom_sheet_dialog/change_address.dart';

/// Packet 021 (site address write): the panel's own reply must count as
/// success, not only the output-control reply the app used to expect.
void main() {
  test('S*021#0*E (the 021 reply) is success', () {
    expect(isAddressWriteOk('S*021#0*E'), isTrue);
    expect(isAddressWriteOk(' S*021#0*E\r\n'), isTrue);
  });

  test('S*007#0*E is still accepted', () {
    expect(isAddressWriteOk('S*007#0*E'), isTrue);
  });

  test('errors and other replies are failures', () {
    for (final r in ['S*021#1*E', 'S*021#', '', 'S*012#0*E', 'ERROR']) {
      expect(isAddressWriteOk(r), isFalse, reason: r);
    }
  });
}
