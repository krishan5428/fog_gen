import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fog_gen_new/core/api/api_client.dart';
import 'package:fog_gen_new/core/api/api_error_handler.dart';
import 'package:fog_gen_new/core/api/web_url_constants.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter({required this.handler});

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() {
    originalAdapter = ApiClient.dio.httpClientAdapter;
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'jwt-test-token'});
    ApiClient.onUnauthorized = null;
  });

  tearDown(() {
    ApiClient.dio.httpClientAdapter = originalAdapter;
    ApiClient.onUnauthorized = null;
  });

  group('ApiClient interceptors', () {
    test('attaches Bearer token to protected FogShield endpoints', () async {
      final adapter = _RecordingAdapter(
        handler: (_) => _jsonResponse({'status': true, 'code': 200}),
      );
      ApiClient.dio.httpClientAdapter = adapter;

      await ApiClient.dio.post(WebUrlConstants.getAllPanels);

      expect(
        adapter.lastOptions?.headers['Authorization'],
        'Bearer jwt-test-token',
      );
      expect(
        adapter.lastOptions?.extra[LoggingInterceptor.startKey],
        isA<DateTime>(),
      );
      expect(requestTook(adapter.lastOptions!), endsWith(' ms'));
    });

    test(
      'skips Bearer token for public paths, noAuthExtra, and external URLs',
      () async {
        final adapter = _RecordingAdapter(
          handler: (_) => _jsonResponse({'status': true, 'code': 200}),
        );
        ApiClient.dio.httpClientAdapter = adapter;

        await ApiClient.dio.post(WebUrlConstants.loginUser);
        expect(
          adapter.lastOptions?.headers.containsKey('Authorization'),
          isFalse,
        );

        await ApiClient.dio.post(
          WebUrlConstants.getAllPanels,
          options: Options(extra: {noAuthExtra: true}),
        );
        expect(
          adapter.lastOptions?.headers.containsKey('Authorization'),
          isFalse,
        );

        await ApiClient.dio.post(WebUrlConstants.mqttCertificatesUrl);
        expect(
          adapter.lastOptions?.headers.containsKey('Authorization'),
          isFalse,
        );
      },
    );

    test(
      'triggers onUnauthorized on 401 body from protected endpoint',
      () async {
        var unauthorizedCount = 0;
        ApiClient.onUnauthorized = () => unauthorizedCount++;
        ApiClient.dio.httpClientAdapter = _RecordingAdapter(
          handler: (_) => _jsonResponse({'status': false, 'code': 401}),
        );

        await ApiClient.dio.post(WebUrlConstants.getAllPanels);
        expect(unauthorizedCount, 1);
      },
    );

    test(
      'triggers onUnauthorized on HTTP 401 error from protected endpoint',
      () async {
        var unauthorizedCount = 0;
        ApiClient.onUnauthorized = () => unauthorizedCount++;
        ApiClient.dio.httpClientAdapter = _RecordingAdapter(
          handler: (_) =>
              _jsonResponse({'status': false, 'code': 401}, status: 401),
        );

        await expectLater(
          () => ApiClient.dio.post(WebUrlConstants.getAllPanels),
          throwsA(isA<DioException>()),
        );
        expect(unauthorizedCount, 1);
      },
    );

    test(
      'does not trigger onUnauthorized on login, del_user, or logout',
      () async {
        var unauthorizedCount = 0;
        ApiClient.onUnauthorized = () => unauthorizedCount++;
        ApiClient.dio.httpClientAdapter = _RecordingAdapter(
          handler: (_) => _jsonResponse({'status': false, 'code': 401}),
        );

        await ApiClient.dio.post(WebUrlConstants.loginUser);
        await ApiClient.dio.post(WebUrlConstants.delUser);
        await ApiClient.dio.post(WebUrlConstants.logout);
        expect(unauthorizedCount, 0);
      },
    );

    test(
      'update_user: wrong current password 401 does not trigger onUnauthorized, '
      'while expired session 401 does',
      () async {
        var unauthorizedCount = 0;
        ApiClient.onUnauthorized = () => unauthorizedCount++;

        ApiClient.dio.httpClientAdapter = _RecordingAdapter(
          handler: (_) => _jsonResponse({
            'status': false,
            'code': 401,
            'msg': 'Current password is incorrect',
          }),
        );
        await ApiClient.dio.post(WebUrlConstants.updateUser);
        expect(unauthorizedCount, 0);

        ApiClient.dio.httpClientAdapter = _RecordingAdapter(
          handler: (_) => _jsonResponse({
            'status': false,
            'code': 401,
            'msg': 'Session expired. Please log in again.',
          }),
        );
        await ApiClient.dio.post(WebUrlConstants.updateUser);
        expect(unauthorizedCount, 1);
      },
    );
  });

  group('api_error_handler', () {
    test(
      'extractErrorMessage reads msg/message safely and handles PHP string body',
      () {
        final opts = RequestOptions(path: 'login.php');

        final mapMsg = DioException(
          requestOptions: opts,
          response: Response(
            requestOptions: opts,
            data: {'status': false, 'msg': 'Invalid credentials'},
          ),
        );
        expect(extractErrorMessage(mapMsg, 'Fallback'), 'Invalid credentials');

        final mapMessage = DioException(
          requestOptions: opts,
          response: Response(
            requestOptions: opts,
            data: {'status': false, 'message': 'DB error'},
          ),
        );
        expect(extractErrorMessage(mapMessage, 'Fallback'), 'DB error');

        final phpFatal = DioException(
          requestOptions: opts,
          response: Response(
            requestOptions: opts,
            data: '<br /><b>Fatal error</b>: Uncaught Error...',
          ),
        );
        expect(extractErrorMessage(phpFatal, 'Fallback'), 'Fallback');
      },
    );

    test('isTimeout detects timeout DioExceptionTypes only', () {
      final opts = RequestOptions(path: 'get_panels.php');
      expect(
        isTimeout(
          DioException(
            requestOptions: opts,
            type: DioExceptionType.connectionTimeout,
          ),
        ),
        isTrue,
      );
      expect(
        isTimeout(
          DioException(
            requestOptions: opts,
            type: DioExceptionType.receiveTimeout,
          ),
        ),
        isTrue,
      );
      expect(
        isTimeout(
          DioException(
            requestOptions: opts,
            type: DioExceptionType.badResponse,
          ),
        ),
        isFalse,
      );
    });

    test('requestTook falls back when start timestamp is absent', () {
      expect(requestTook(RequestOptions(path: 'x.php')), '? ms');
    });
  });
}
