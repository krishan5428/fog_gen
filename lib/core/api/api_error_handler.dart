import 'package:dio/dio.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/logging/log_redact.dart';

/// Reads the server's msg/message; checks for a Map first because a PHP fatal
/// or HTML gateway error returns a plain string body instead of JSON.
String extractErrorMessage(DioException error, String fallback) {
  final data = error.response?.data;
  if (data is Map) {
    final msg = data['msg'] ?? data['message'];
    if (msg is String && msg.isNotEmpty) return msg;
  }
  return fallback;
}

void logDioError(String apiName, DioException error) {
  if (isTimeout(error)) {
    AppLogger.w('$apiName: no answer in time (${error.type.name})');
    return;
  }
  AppLogger.e(
    '✕ $apiName failed: ${error.message}',
    redactForLog(error.response?.data),
    error.stackTrace,
  );
}

/// The request gave up waiting: connecting, sending, or waiting for a reply.
bool isTimeout(DioException error) => const {
  DioExceptionType.connectionTimeout,
  DioExceptionType.sendTimeout,
  DioExceptionType.receiveTimeout,
}.contains(error.type);
