import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/api/web_url_constants.dart';

void main() {
  test('every API call goes to the FogShield backend folder', () {
    expect(
      WebUrlConstants.baseUrl,
      'https://securicoconnect.com/cms/apps/Securico/app_services/fogshield/',
    );
    expect(
      {
        WebUrlConstants.addPanel,
        WebUrlConstants.getAllPanels,
        WebUrlConstants.updatePanel,
        WebUrlConstants.deletePanel,
        WebUrlConstants.fetchLogs,
        WebUrlConstants.loginUser,
        WebUrlConstants.logout,
        WebUrlConstants.refreshDeviceToken,
        WebUrlConstants.signUpUser,
        WebUrlConstants.signupEmailCode,
        WebUrlConstants.forgetPass,
        WebUrlConstants.resetPassword,
        WebUrlConstants.updateUser,
        WebUrlConstants.delUser,
        WebUrlConstants.addVendor,
        WebUrlConstants.getVendor,
        WebUrlConstants.delVendor,
        WebUrlConstants.appConfig,
        WebUrlConstants.getNotifications,
        WebUrlConstants.markNotificationsRead,
      },
      {
        'add_panel.php',
        'get_panels.php',
        'update_panel.php',
        'delete_panel.php',
        'fetch_logs.php',
        'login.php',
        'logout.php',
        'refresh_device_token.php',
        'signup.php',
        'signup_email_code.php',
        'forgot_password.php',
        'reset_password.php',
        'update_user.php',
        'del_user.php',
        'add_vendor.php',
        'get_vendors.php',
        'del_vendor.php',
        'app_config.php',
        'get_notifications.php',
        'mark_notifications_read.php',
      },
    );
  });

  test('base URL (default or API_BASE_URL test build) is https and ends '
      'with / so endpoint names join correctly', () {
    expect(WebUrlConstants.baseUrl, startsWith('https://'));
    expect(WebUrlConstants.baseUrl, endsWith('/'));
  });

  test('MQTT certificates keep their own absolute path', () {
    expect(
      WebUrlConstants.mqttCertificatesUrl,
      endsWith('/app_services/mqtt_certificates/get_mqtt_certificates.php'),
    );
  });

  test('audio cloud base URL is centralized and has no trailing slash', () {
    expect(
      WebUrlConstants.audioCloudBaseUrl,
      anyOf(startsWith('http://'), startsWith('https://')),
    );
    expect(WebUrlConstants.audioCloudBaseUrl.endsWith('/'), isFalse);
  });

  test(
    'no cleartext http:// URLs are hardcoded outside web_url_constants.dart',
    () {
      final libDir = Directory('lib');
      final hostUrlPattern = RegExp(r'http://[a-zA-Z0-9._-]+');
      final offenders = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.endsWith('web_url_constants.dart')) continue;
        final content = entity.readAsStringSync();
        if (hostUrlPattern.hasMatch(content)) {
          offenders.add(entity.path);
        }
      }
      expect(offenders, isEmpty);
    },
  );
}
