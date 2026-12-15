import 'package:dio/dio.dart';
import 'package:fog_gen_new/core/api/api_error_handler.dart';
import 'package:fog_gen_new/core/api/web_url_constants.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/logging/log_redact.dart';
import 'package:fog_gen_new/core/utils/secure_storage_helper.dart';

/// FogShield HTTP client. Sends the session JWT as `Authorization: Bearer …`
/// on FogShield API calls, detects expired/revoked sessions (401), and logs
/// requests/responses with secrets redacted.
class ApiClient {
  ApiClient._();

  /// Set by the root app widget: our API answered code 401 (session expired
  /// or revoked), so the app clears local session state and returns to Login.
  static void Function()? onUnauthorized;

  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: WebUrlConstants.baseUrl,
      connectTimeout: WebUrlConstants.connectTimeout,
      receiveTimeout: WebUrlConstants.receiveTimeout,
      sendTimeout: WebUrlConstants.sendTimeout,
      headers: {'Usr': '', 'Usr_type': 'USER'},
    ),
  )..interceptors.addAll([_AuthInterceptor(), LoggingInterceptor()]);

  static Options get jsonOptions =>
      Options(contentType: Headers.jsonContentType);
}

/// Endpoints that don't take a token (and whose 401 means "wrong password").
const _publicPaths = {
  WebUrlConstants.loginUser,
  WebUrlConstants.signUpUser,
  WebUrlConstants.signupEmailCode,
  WebUrlConstants.forgetPass,
  WebUrlConstants.resetPassword,
  WebUrlConstants.appConfig,
};

/// Put in a request's `extra` so it goes without the token even on an
/// endpoint that normally takes one.
const noAuthExtra = 'noAuth';

/// Endpoints where 401 must not trigger a forced logout redirect (public auth
/// endpoints, explicit password checks, or explicit logout).
const _passwordPaths = {
  ..._publicPaths,
  WebUrlConstants.delUser,
  WebUrlConstants.logout,
};

bool _isFogshieldRequest(RequestOptions options) {
  final p = options.path;
  if (!p.startsWith('http://') && !p.startsWith('https://')) {
    return true;
  }
  return options.uri.toString().startsWith(WebUrlConstants.baseUrl);
}

/// Whether an answer from [path] means the session is over (code 401 from
/// any endpoint except those checking a typed password or explicit logout).
bool sessionEnded(String path, Object? body) {
  if (body is! Map || body['code'] != 401 || _passwordPaths.contains(path)) {
    return false;
  }
  if (path == WebUrlConstants.updateUser) {
    final msg = (body['msg'] ?? body['message'] ?? '').toString().toLowerCase();
    if (msg.contains('current password')) {
      return false;
    }
  }
  return true;
}

class _AuthInterceptor extends Interceptor {
  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isFogshieldRequest(options) &&
        !_publicPaths.contains(options.path) &&
        options.extra[noAuthExtra] != true) {
      try {
        final token = await SecureStorageHelper.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
      } catch (_) {
        // Proceed without Bearer if secure storage is unavailable (e.g. locked
        // device background wake or uninitialized test binding).
      }
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (_isFogshieldRequest(response.requestOptions) &&
        sessionEnded(response.requestOptions.path, response.data)) {
      ApiClient.onUnauthorized?.call();
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (_isFogshieldRequest(err.requestOptions) &&
        !_passwordPaths.contains(err.requestOptions.path) &&
        (err.response?.statusCode == 401 ||
            sessionEnded(err.requestOptions.path, err.response?.data))) {
      ApiClient.onUnauthorized?.call();
    }
    handler.next(err);
  }
}

/// How long [options]' request has taken so far, e.g. "412 ms" (set by
/// [LoggingInterceptor.onRequest]); "? ms" if it wasn't timed.
String requestTook(RequestOptions options) {
  final start = options.extra[LoggingInterceptor.startKey];
  return start is DateTime
      ? '${DateTime.now().difference(start).inMilliseconds} ms'
      : '? ms';
}

/// Logs each request and response (debug builds only, see [AppLogger]),
/// with passwords and tokens masked ([redactForLog]), and how long each
/// took on the phone.
class LoggingInterceptor extends Interceptor {
  static const startKey = 'fs_started_at';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[startKey] = DateTime.now();
    AppLogger.d(
      '→ ${options.method} ${options.uri}\n${redactForLog(options.data)}',
    );
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    AppLogger.d(
      '← ${response.requestOptions.uri} [${response.statusCode}] '
      '${requestTook(response.requestOptions)}\n'
      '${redactForLog(response.data)}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (isTimeout(err)) {
      AppLogger.w(
        '✕ ${err.requestOptions.uri} ${requestTook(err.requestOptions)} '
        '(${err.type.name})',
      );
      handler.next(err);
      return;
    }
    AppLogger.e(
      '✕ ${err.requestOptions.uri} ${requestTook(err.requestOptions)}',
      err.message,
      err.stackTrace,
    );
    handler.next(err);
  }
}
