import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/utils/field_validators.dart';
import 'package:fog_gen_new/core/utils/ip_checker.dart';
import 'package:fog_gen_new/core/utils/password_rules.dart';
import 'package:fog_gen_new/core/utils/site_address_rules.dart';

void main() {
  group('field_validators (Securico Connect rules)', () {
    test('mobile: 10 digits starting 6-9 for new records', () {
      expect(mobileError('9899446573'), isNull);
      expect(mobileError('6000000000'), isNull);
      expect(mobileError(''), 'Mobile number is required');
      expect(mobileError('98994465'), 'Enter a valid 10-digit mobile number');
      expect(mobileError('98994465ab'), 'Enter a valid 10-digit mobile number');
      expect(
        mobileError('5899446573'),
        'Mobile number must start with 6, 7, 8 or 9',
      );
    });

    test('loginMobileError: 10 digits without 6-9 restriction', () {
      expect(loginMobileError('5899446573'), isNull);
      expect(loginMobileError(''), 'Mobile number is required');
      expect(
        loginMobileError('12345'),
        'Enter a valid 10-digit mobile number',
      );
    });

    test('email: valid format, 2+ char TLD, max 100', () {
      expect(emailError('kishan@securico.co.in'), isNull);
      expect(emailError(''), 'Email is required');
      for (final e in ['a@', '@b.com', 'a@b', 'a b@c.com', 'a@b.c']) {
        expect(emailError(e), 'Enter a valid email address', reason: e);
      }
      expect(
        emailError('${'a' * 95}@b.com'),
        'Email must be at most 100 characters',
      );
    });

    test('emailOrMobileError: accepts 10-digit mobile or valid email', () {
      expect(emailOrMobileError('9899446573'), isNull);
      expect(emailOrMobileError('john@example.com'), isNull);
      expect(
        emailOrMobileError('123'),
        'Enter a valid 10-digit mobile or email',
      );
      expect(
        emailOrMobileError('a@b.c'),
        'Enter a valid 10-digit mobile or email',
      );
    });

    test('name: 2-50 chars (vendor 2-20)', () {
      expect(nameError('Al'), isNull);
      expect(nameError(''), 'Name is required');
      expect(nameError('A'), 'Name must be at least 2 characters');
      expect(nameError('a' * 51), 'Name must be at most 50 characters');

      expect(
        vendorStepError('Vendor Name', 'a' * 21),
        'Vendor Name must be at most 20 characters',
      );
      expect(
        vendorStepError('Vendor Mobile Number', '5899446573'),
        'Mobile number must start with 6, 7, 8 or 9',
      );
      expect(
        vendorStepError('Vendor E-Mail Id', 'a@b'),
        'Enter a valid email address',
      );
      expect(vendorStepError('Vendor Address', 'x'), isNull);
    });
  });

  group('password_rules', () {
    test('newPasswordError: 6-15 chars, trimmed', () {
      expect(newPasswordError('abc123'), isNull);
      expect(newPasswordError('a' * 15), isNull);
      expect(newPasswordError(''), 'Password is required');
      expect(newPasswordError(null), 'Password is required');
      expect(newPasswordError('   '), 'Password is required');
      expect(
        newPasswordError('12345'),
        'Password must be 6–15 characters',
      );
      expect(
        newPasswordError('  12345  '),
        'Password must be 6–15 characters',
      );
      expect(
        newPasswordError('a' * 16),
        'Password must be 6–15 characters',
      );
      expect(
        newPasswordError('1', label: 'New password'),
        'New password must be 6–15 characters',
      );
    });

    test('loginPasswordError: allows >15 chars for legacy passwords', () {
      expect(loginPasswordError('a' * 20), isNull);
      expect(loginPasswordError(''), 'Password is required');
      expect(
        loginPasswordError('12345'),
        'Password must be at least 6 characters',
      );
    });
  });

  group('site_address_rules', () {
    test('max 39 chars, required by default', () {
      expect(siteAddressError('a' * 39), isNull);
      expect(siteAddressError('  Sector 62, Noida  '), isNull);
      expect(
        siteAddressError('a' * 40),
        'Site Address must be at most 39 characters',
      );
      expect(siteAddressError(' '), 'Site Address is required');
      expect(siteAddressError('', required: false), isNull);
    });
  });

  group('ip_checker', () {
    test('isValidIpv4 validates 0-255 octets', () {
      expect(isValidIpv4('192.168.1.1'), isTrue);
      expect(isValidIpv4('0.0.0.0'), isTrue);
      expect(isValidIpv4('255.255.255.255'), isTrue);
      expect(isValidIpv4('256.1.1.1'), isFalse);
      expect(isValidIpv4('1.2.3'), isFalse);
      expect(isValidIpv4('abc'), isFalse);
    });

    test('isValidPort validates 1-65535', () {
      expect(isValidPort('1'), isTrue);
      expect(isValidPort('65535'), isTrue);
      expect(isValidPort('0'), isFalse);
      expect(isValidPort('65536'), isFalse);
      expect(isValidPort('abc'), isFalse);
    });

    test('IpInputFormatter rejects letters, double dots, >3 dots, >3 digits', () {
      final fmt = IpInputFormatter();
      const oldVal = TextEditingValue(text: '192.168.');
      expect(
        fmt.formatEditUpdate(oldVal, const TextEditingValue(text: '192.168.a')),
        oldVal,
      );
      expect(
        fmt.formatEditUpdate(oldVal, const TextEditingValue(text: '192.168..')),
        oldVal,
      );
      expect(
        fmt.formatEditUpdate(
          const TextEditingValue(text: '1.2.3.4'),
          const TextEditingValue(text: '1.2.3.4.'),
        ),
        const TextEditingValue(text: '1.2.3.4'),
      );
      expect(
        fmt.formatEditUpdate(
          const TextEditingValue(text: '192'),
          const TextEditingValue(text: '1921'),
        ),
        const TextEditingValue(text: '192'),
      );
      expect(
        fmt.formatEditUpdate(oldVal, const TextEditingValue(text: '192.168.1')),
        const TextEditingValue(text: '192.168.1'),
      );
    });
  });
}
