import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:fog_gen_new/core/api/api_client.dart';
import 'package:fog_gen_new/core/api/web_url_constants.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/utils/app_info.dart';

class AppConfigData {
  const AppConfigData({
    required this.minVersion,
    required this.latestVersion,
    required this.androidUrl,
    required this.iosUrl,
    required this.message,
  });

  final String minVersion;
  final String latestVersion;
  final String androidUrl;
  final String iosUrl;
  final String message;

  factory AppConfigData.fromJson(Map<String, dynamic> json) {
    final min = (json['min_version'] ?? '').toString().trim();
    final latest = (json['latest_version'] ?? min).toString().trim();
    final msg = (json['force_update_msg'] ?? '').toString().trim();
    return AppConfigData(
      minVersion: min,
      latestVersion: latest.isEmpty ? min : latest,
      androidUrl: (json['android_url'] ?? '').toString().trim(),
      iosUrl: (json['ios_url'] ?? '').toString().trim(),
      message: msg.isEmpty
          ? 'A newer version of FogSHIELD is required to continue.'
          : msg,
    );
  }
}

/// Compares dotted semantic version strings such as `'1.2.3'` or `'2.0.0+16'`.
/// Returns negative if [a] < [b], 0 if equal, positive if [a] > [b].
int compareVersions(String a, String b) {
  List<int> parse(String v) {
    final core = v.trim().split(RegExp(r'[+\-]')).first;
    if (core.isEmpty) return const [];
    return core
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'\D'), '')) ?? 0)
        .toList();
  }

  final pa = parse(a);
  final pb = parse(b);
  final len = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < len; i++) {
    final va = i < pa.length ? pa[i] : 0;
    final vb = i < pb.length ? pb[i] : 0;
    if (va != vb) return va.compareTo(vb);
  }
  return 0;
}

bool isVersionOutdated(String currentVersion, String minVersion) {
  if (currentVersion.trim().isEmpty || minVersion.trim().isEmpty) {
    return false;
  }
  return compareVersions(currentVersion, minVersion) < 0;
}

/// Fetches server `app_config.php` and notifies the router when `min_version`
/// exceeds the installed version. Fails open on network errors so offline use
/// is never broken.
class AppUpdateChecker extends ChangeNotifier {
  AppUpdateChecker._();

  static final AppUpdateChecker instance = AppUpdateChecker._();

  bool _isUpdateRequired = false;
  AppConfigData? _config;
  Future<bool>? _inFlight;

  bool get isUpdateRequired => _isUpdateRequired;
  AppConfigData? get config => _config;

  Future<bool> check({Dio? dio, String? currentVersion}) {
    if (_inFlight != null) return _inFlight!;
    final future = _runCheck(dio: dio, currentVersion: currentVersion);
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<bool> _runCheck({Dio? dio, String? currentVersion}) async {
    try {
      final client = dio ?? ApiClient.dio;
      final res = await client.get<dynamic>(
        WebUrlConstants.appConfig,
        options: Options(extra: const {noAuthExtra: true}),
      );
      final data = res.data;
      if (data is Map && data['status'] == true) {
        final cfg = AppConfigData.fromJson(Map<String, dynamic>.from(data));
        final installed = currentVersion ?? _safeInstalledVersion();
        final needed = isVersionOutdated(installed, cfg.minVersion);
        _apply(needed, cfg);
        return needed;
      }
    } catch (e) {
      AppLogger.w('App config check skipped: $e');
    }
    return _isUpdateRequired;
  }

  String _safeInstalledVersion() {
    try {
      return AppInfo.instance.version;
    } catch (_) {
      return '';
    }
  }

  void _apply(bool required, AppConfigData? cfg) {
    final changed =
        _isUpdateRequired != required ||
        _config?.minVersion != cfg?.minVersion ||
        _config?.androidUrl != cfg?.androidUrl ||
        _config?.iosUrl != cfg?.iosUrl;
    _isUpdateRequired = required;
    _config = cfg;
    if (changed) notifyListeners();
  }

  @visibleForTesting
  void setUpdateRequiredForTest({
    required bool required,
    AppConfigData? config,
  }) {
    _apply(
      required,
      config ??
          const AppConfigData(
            minVersion: '9.9.9',
            latestVersion: '9.9.9',
            androidUrl:
                'https://play.google.com/store/apps/details?id=com.securico.fog_gen_new',
            iosUrl: 'https://apps.apple.com/app/fogshield',
            message: 'Please update FogSHIELD to continue.',
          ),
    );
  }

  @visibleForTesting
  void reset() {
    _inFlight = null;
    _apply(false, null);
  }
}
