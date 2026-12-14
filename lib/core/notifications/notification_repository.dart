import 'package:dio/dio.dart';

import '../../utils/auth_helper.dart';
import '../api/api_client.dart';
import '../api/api_error_handler.dart';
import '../api/web_url_constants.dart';
import 'alert_inbox.dart';

class NotificationsFetchResult {
  const NotificationsFetchResult({
    required this.ok,
    required this.unreadCount,
    required this.items,
    this.msg = '',
  });

  final bool ok;
  final int unreadCount;
  final List<AlertItem> items;
  final String msg;
}

abstract class NotificationRepository {
  Future<NotificationsFetchResult> fetchNotifications();

  Future<bool> markNotificationsRead({int? id});
}

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl({Dio? dio}) : _dio = dio ?? ApiClient.dio;

  final Dio _dio;

  @override
  Future<NotificationsFetchResult> fetchNotifications() async {
    final userId = await SharedPreferenceHelper.getUserId();
    final token = await SharedPreferenceHelper.getToken();
    if ((userId == null || userId <= 0) && (token == null || token.isEmpty)) {
      return const NotificationsFetchResult(
        ok: false,
        unreadCount: 0,
        items: [],
        msg: 'Not logged in',
      );
    }

    try {
      final map = <String, dynamic>{};
      if (userId != null && userId > 0) {
        map['usr_id'] = userId.toString();
      }
      final response = await _dio.post(
        WebUrlConstants.getNotifications,
        data: FormData.fromMap(map),
      );
      final body = response.data;
      if (body is! Map) {
        return const NotificationsFetchResult(
          ok: false,
          unreadCount: 0,
          items: [],
          msg: 'Invalid server response',
        );
      }
      final ok = body['status'] == true;
      if (!ok) {
        return NotificationsFetchResult(
          ok: false,
          unreadCount: 0,
          items: const [],
          msg: body['msg']?.toString() ?? 'Failed to load notifications',
        );
      }

      final rawList = body['notifications'];
      final items = <AlertItem>[];
      if (rawList is List) {
        for (final entry in rawList) {
          if (entry is Map) {
            items.add(
              AlertItem.fromServerJson(Map<String, dynamic>.from(entry)),
            );
          }
        }
      }
      final rawUnread = body['unread_count'];
      final unreadCount = rawUnread is int
          ? rawUnread
          : int.tryParse(rawUnread?.toString() ?? '') ??
                items.where((e) => !e.isRead).length;

      return NotificationsFetchResult(
        ok: true,
        unreadCount: unreadCount,
        items: items,
        msg: body['msg']?.toString() ?? '',
      );
    } on DioException catch (e) {
      logDioError('fetchNotifications', e);
      return NotificationsFetchResult(
        ok: false,
        unreadCount: 0,
        items: const [],
        msg: extractErrorMessage(e, WebUrlConstants.networkError),
      );
    } catch (e) {
      return NotificationsFetchResult(
        ok: false,
        unreadCount: 0,
        items: const [],
        msg: e.toString(),
      );
    }
  }

  @override
  Future<bool> markNotificationsRead({int? id}) async {
    final userId = await SharedPreferenceHelper.getUserId();
    final token = await SharedPreferenceHelper.getToken();
    if ((userId == null || userId <= 0) && (token == null || token.isEmpty)) {
      return false;
    }

    try {
      final map = <String, dynamic>{};
      if (userId != null && userId > 0) {
        map['usr_id'] = userId.toString();
      }
      if (id != null && id > 0) {
        map['id'] = id.toString();
      } else {
        map['all'] = '1';
      }
      final response = await _dio.post(
        WebUrlConstants.markNotificationsRead,
        data: FormData.fromMap(map),
      );
      final body = response.data;
      return body is Map && body['status'] == true;
    } on DioException catch (e) {
      logDioError('markNotificationsRead', e);
      return false;
    } catch (_) {
      return false;
    }
  }
}
