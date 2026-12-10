import 'package:dio/dio.dart';

/// Keys whose values never go into a log: passwords, session JWTs, FCM/device
/// tokens, and keypad/panel secret codes.
const _secretKeys = {
  'accesscode',
  'duresscode',
  'access_code',
  'duress_code',
  'key_code',
  'password',
  'pass',
  'pwd',
  'old_password',
  'new_password',
  'token',
  'access_token',
  'auth_token',
  'device_token',
  'fcm_token',
  'old_token',
  'dev_id',
  'device_id',
  'secret',
  // G4 MQTT client key (get_mqtt_certificates.php answer).
  'private_key',
  'privatekey',
  'client_key',
};

const _hidden = '•••';

/// Sensor attributes (`attrKey`) whose `devVal` is a keypad's own code.
const _secretAttrs = {'key_code', 'duress'};

/// A field "code" with 6 digits is a one-time verification code (reset, verify
/// email, change mobile). Other "code"s stay visible: statuses (200, 401) and
/// event codes ("1401") are what logs are read for.
bool _secret(Object? key, [Object? value]) {
  final k = key.toString().toLowerCase();
  return _secretKeys.contains(k) ||
      (k == 'code' && _otp.hasMatch(value?.toString() ?? ''));
}

final _otp = RegExp(r'^\d{6}$');

/// [data] as it can be logged: the same maps and lists, with secret values
/// (see [_secretKeys]) at any depth replaced by "•••". Form data is shown
/// by its fields, masked the same way.
Object? redactForLog(Object? data) => switch (data) {
  Map() => {
    for (final e in data.entries)
      e.key:
          _secret(e.key, e.value) ||
              (e.key == 'devVal' && _secretAttrs.contains(data['attrKey']))
          ? _hidden
          : redactForLog(e.value),
  },
  List() => [for (final v in data) redactForLog(v)],
  FormData() => {
    for (final f in data.fields)
      f.key: _secret(f.key, f.value) ? _hidden : f.value,
  },
  _ => data,
};
