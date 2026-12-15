import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/web_url_constants.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/logging/log_redact.dart';

class LogsService {
  final Dio _dio = ApiClient.dio;

  Future<List<Map<String, dynamic>>> fetchLogs({
    required String pnlId,
    required String usrId,
    required String ipAdd,
    required String port,
    required String rcvrNo,
    required String accNo,
    required String lineNo,
    required String mac,
    required String ver,
  }) async {
    final String cacheKey = "logs_cache_$pnlId";

    try {
      // 1. Prepare Payload
      final Map<String, String> payload = {
        "pnl_id": pnlId,
        "usr_id": usrId,
        "ip_add": ipAdd,
        "port_no": port,
        "pnl_rcvr_no": rcvrNo,
        "pnl_acc_no": accNo,
        "pnl_line_no": lineNo,
        "pnl_mac": mac,
        "pnl_ver": ver,
      };

      final formData = FormData.fromMap(payload);

      final headers = {"Usr": usrId, "Usr_type": "USER"};

      final response = await _dio.post(
        WebUrlConstants.fetchLogs,
        data: formData,
        options: Options(headers: headers),
      );

      // 3. Handle Response
      final data = response.data;
      if (response.statusCode == 200 && data is Map && data["status"] == true) {
        final raw = data["logs"];
        final List<Map<String, dynamic>> logs = raw is List
            ? raw
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList()
            : <Map<String, dynamic>>[];

        // Cache on success
        _cacheLogs(cacheKey, logs);
        return logs;
      } else {
        final msg = data is Map ? data['msg'] : response.statusCode;
        AppLogger.w("⚠️ API returned status false or error: $msg");
        return [];
      }
    } catch (e) {
      if (e is DioException) {
        AppLogger.w("❌ DIO ERROR: ${e.response?.statusCode} - ${e.message}");
        // Body only in debug builds, secrets masked.
        AppLogger.d("RESPONSE: ${redactForLog(e.response?.data)}");
      } else {
        AppLogger.w("❌ UNKNOWN ERROR: $e");
      }

      AppLogger.w("⚠️ Loading cached logs due to error...");
      return await _getCachedLogs(cacheKey);
    }
  }

  // ... (Keep your _cacheLogs and _getCachedLogs methods same as before)
  Future<void> _cacheLogs(String key, List<Map<String, dynamic>> logs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(logs));
    } catch (e) {
      AppLogger.w("Cache Error: $e");
    }
  }

  Future<List<Map<String, dynamic>>> _getCachedLogs(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonString = prefs.getString(key);
      if (jsonString != null) {
        final decoded = jsonDecode(jsonString);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }
}
