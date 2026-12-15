import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/alert_inbox.dart';
import '../../core/notifications/notification_manager.dart';
import '../../core/notifications/notification_repository.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

@immutable
class NotificationsState {
  const NotificationsState({
    this.items = const [],
    this.unreadCount = 0,
    this.isLoading = false,
    this.fromServer = false,
    this.errorMessage,
  });

  final List<AlertItem> items;
  final int unreadCount;
  final bool isLoading;
  final bool fromServer;
  final String? errorMessage;

  NotificationsState copyWith({
    List<AlertItem>? items,
    int? unreadCount,
    bool? isLoading,
    bool? fromServer,
    String? errorMessage,
    bool clearError = false,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      isLoading: isLoading ?? this.isLoading,
      fromServer: fromServer ?? this.fromServer,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class NotificationsNotifier extends Notifier<NotificationsState> {
  bool _disposed = false;
  Future<NotificationsState>? _inFlight;

  NotificationRepository get _repo =>
      NotificationManager.instance.testingRepository ??
      ref.read(notificationRepoProvider);

  @override
  NotificationsState build() {
    _disposed = false;
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (prev?.isLoggedIn == true && !next.isLoggedIn) {
        reset();
      }
    });
    ref.onDispose(() {
      _disposed = true;
      _inFlight = null;
    });
    return const NotificationsState();
  }

  void _setState(NotificationsState next) {
    if (_disposed) return;
    state = next;
  }

  Future<NotificationsState> loadInbox({bool reloadLocal = false}) {
    final existing = _inFlight;
    if (existing != null) return existing;

    final future = _performLoadInbox(reloadLocal: reloadLocal);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    });
    return future;
  }

  Future<NotificationsState> _performLoadInbox({
    bool reloadLocal = false,
  }) async {
    _setState(state.copyWith(isLoading: true, clearError: true));
    final res = await _repo.fetchNotifications();
    if (res.ok) {
      await AlertInbox.cacheServerItems(res.items, notify: false);
      final next = NotificationsState(
        items: res.items,
        unreadCount: res.unreadCount,
        isLoading: false,
        fromServer: true,
      );
      _setState(next);
      return next;
    }

    final local = await AlertInbox.list(reload: reloadLocal);
    final next = NotificationsState(
      items: local,
      unreadCount: local.where((e) => !e.isRead).length,
      isLoading: false,
      fromServer: false,
      errorMessage: res.msg.isNotEmpty ? res.msg : null,
    );
    _setState(next);
    return next;
  }

  Future<void> refreshFromLocal() async {
    final local = await AlertInbox.list();
    _setState(
      state.copyWith(
        items: local,
        unreadCount: local.where((e) => !e.isRead).length,
        isLoading: false,
      ),
    );
  }

  Future<void> markAllRead() async {
    final updated = state.items.map((e) => e.read()).toList();
    _setState(state.copyWith(items: updated, unreadCount: 0));
    await _repo.markNotificationsRead();
    await AlertInbox.markAllRead();
  }

  Future<void> markItemRead(AlertItem item) async {
    var changed = false;
    final updated = state.items.map((entry) {
      if (entry.id == item.id && !entry.isRead) {
        changed = true;
        return entry.read();
      }
      return entry;
    }).toList();
    if (changed) {
      final newUnread = state.unreadCount > 0 ? state.unreadCount - 1 : 0;
      _setState(state.copyWith(items: updated, unreadCount: newUnread));
    }
    if (item.serverId != null) {
      await _repo.markNotificationsRead(id: item.serverId);
    }
    await AlertInbox.markOneRead(item.id);
  }

  Future<void> clearAll() async {
    _setState(state.copyWith(items: const [], unreadCount: 0));
    await _repo.markNotificationsRead();
    await AlertInbox.clear();
  }

  void reset() {
    _inFlight = null;
    _setState(const NotificationsState());
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, NotificationsState>(
      NotificationsNotifier.new,
    );
