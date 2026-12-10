import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/logging/log_redact.dart';

void main() {
  test(
    'redacts passwords, tokens, device ids and keypad codes recursively',
    () {
      final input = {
        'mobile': '9876543210',
        'pass': 'secret1',
        'password': 'secret2',
        'old_password': 'old',
        'new_password': 'new',
        'token': 'jwt-abc',
        'auth_token': 'jwt-xyz',
        'device_token': 'fcm-1',
        'fcm_token': 'fcm-2',
        'dev_id': 'fcm-3',
        'device_id': 'fcm-4',
        'nested': {
          'accessCode': '1234',
          'duressCode': '5678',
          'secret': 'topsecret',
        },
        'items': [
          {'attrKey': 'key_code', 'devVal': '9999'},
          {'attrKey': 'duress', 'devVal': '8888'},
          {'attrKey': 'zone_name', 'devVal': 'Front Door'},
        ],
      };

      final redacted = redactForLog(input) as Map;
      expect(redacted['mobile'], '9876543210');
      expect(redacted['pass'], '•••');
      expect(redacted['password'], '•••');
      expect(redacted['old_password'], '•••');
      expect(redacted['new_password'], '•••');
      expect(redacted['token'], '•••');
      expect(redacted['auth_token'], '•••');
      expect(redacted['device_token'], '•••');
      expect(redacted['fcm_token'], '•••');
      expect(redacted['dev_id'], '•••');
      expect(redacted['device_id'], '•••');

      final nested = redacted['nested'] as Map;
      expect(nested['accessCode'], '•••');
      expect(nested['duressCode'], '•••');
      expect(nested['secret'], '•••');

      final items = redacted['items'] as List;
      expect((items[0] as Map)['devVal'], '•••');
      expect((items[1] as Map)['devVal'], '•••');
      expect((items[2] as Map)['devVal'], 'Front Door');
    },
  );

  test('redacts 6-digit OTP code while keeping status/event codes visible', () {
    final otp = redactForLog({'code': '123456'}) as Map;
    final status = redactForLog({'code': 200, 'event': '1401'}) as Map;
    final eventCode = redactForLog({'code': '1401'}) as Map;

    expect(otp['code'], '•••');
    expect(status['code'], 200);
    expect(eventCode['code'], '1401');
  });

  test('redacts MQTT client private key in certificate response', () {
    final cert =
        redactForLog({
              'status': 'success',
              'message': 'Certificates fetched',
              'private_key': '-----BEGIN RSA PRIVATE KEY-----abc',
              'client_key': 'client-key-pem',
            })
            as Map;

    expect(cert['private_key'], '•••');
    expect(cert['client_key'], '•••');
    expect(cert['status'], 'success');
    expect(cert['message'], 'Certificates fetched');
  });

  test('redacts FormData fields', () {
    final form = FormData.fromMap({
      'mobile': '9876543210',
      'pass': 'my-pass',
      'dev_id': 'fcm-token',
    });

    final redacted = redactForLog(form) as Map;
    expect(redacted['mobile'], '9876543210');
    expect(redacted['pass'], '•••');
    expect(redacted['dev_id'], '•••');
  });
}
