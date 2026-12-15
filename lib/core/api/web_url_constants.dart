class WebUrlConstants {
  /// Live folder by default. A test build can point at a copy of the backend
  /// in another folder:
  /// `--dart-define=API_BASE_URL=https://.../app_services/<folder>/`
  /// (keep the trailing `/`).
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue:
        'https://securicoconnect.com/cms/apps/Securico/app_services/fogshield/',
  );
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);
  static const Duration sendTimeout = Duration(seconds: 10);

  // Panels (tbl_panel_fogshield)
  static const String addPanel = 'add_panel.php';
  static const String getAllPanels = 'get_panels.php';
  static const String updatePanel = 'update_panel.php';
  static const String deletePanel = 'delete_panel.php';
  static const String fetchLogs = 'fetch_logs.php';

  // Users (tbl_fogshield_users, tbl_fogshield_device_tokens)
  static const String loginUser = 'login.php';
  static const String logout = 'logout.php';
  static const String refreshDeviceToken = 'refresh_device_token.php';
  static const String signUpUser = 'signup.php';
  static const String signupEmailCode = 'signup_email_code.php';
  static const String forgetPass = 'forgot_password.php';
  static const String resetPassword = 'reset_password.php';
  static const String updateUser = 'update_user.php';
  static const String delUser = 'del_user.php';

  static const String addVendor = 'add_vendor.php';
  static const String getVendor = 'get_vendors.php';
  static const String delVendor = 'del_vendor.php';

  // App config / force update gate
  static const String appConfig = 'app_config.php';

  // Notifications (tbl_fogshield_notifications)
  static const String getNotifications = 'get_notifications.php';
  static const String markNotificationsRead = 'mark_notifications_read.php';

  // G4 (4GCOM) MQTT client certificates. Absolute URL — served from a
  // different app_services path than [baseUrl], so Dio uses it as-is.
  static const String mqttCertificatesUrl =
      'https://securicoconnect.com/cms/apps/Securico/app_services/mqtt_certificates/get_mqtt_certificates.php';

  // G4 audio cloud server (devicecloudlink.com:6001 currently serves plain
  // HTTP only; override with --dart-define=AUDIO_CLOUD_BASE_URL=https://...
  // and flip the default once IIS TLS is deployed on that host).
  static const String audioCloudBaseUrl = String.fromEnvironment(
    'AUDIO_CLOUD_BASE_URL',
    defaultValue: 'http://devicecloudlink.com:6001',
  );

  // Error Messages
  static const String networkError = 'Please check your internet connection.';
  static const String unknownError = 'Something went wrong. Please try again.';
}
