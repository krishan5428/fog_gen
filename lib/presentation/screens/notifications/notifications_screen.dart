import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/notifications_provider.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:intl/intl.dart';

import '../../../core/data/pojo/panel_data.dart';
import '../../../core/notifications/alert_inbox.dart';
import '../../../core/notifications/notification_manager.dart';
import '../../widgets/app_bar.dart';
import '../logs/logs_screen.dart';

/// Server-backed notifications for the signed-in user (falls back to local
/// [AlertInbox] when offline), opened from the bell on Home. Opening marks
/// unread items read; tapping an alert marks it read and opens that panel's
/// event history.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, required this.panels});

  /// The user's panels, to open an alert's event history.
  final List<PanelData> panels;

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<AlertItem>? _items;
  StreamSubscription<dynamic>? _foregroundSub;

  @override
  void initState() {
    super.initState();
    _foregroundSub = NotificationManager.instance.foregroundMessages.listen((
      _,
    ) {
      unawaited(_load(markReadOnLoad: false));
    });
    Future.microtask(() {
      if (!mounted) return;
      unawaited(_load());
    });
  }

  @override
  void dispose() {
    unawaited(_foregroundSub?.cancel());
    super.dispose();
  }

  Future<void> _load({bool markReadOnLoad = true}) async {
    final snapshot = await ref.read(notificationsProvider.notifier).loadInbox();
    if (!mounted) return;
    // Show this visit's unread ones with their indicator, then mark read.
    setState(() => _items = snapshot.items);
    if (markReadOnLoad &&
        (snapshot.unreadCount > 0 ||
            snapshot.items.any((item) => !item.isRead))) {
      await ref.read(notificationsProvider.notifier).markAllRead();
    }
  }

  Future<void> _markAllRead() async {
    await ref.read(notificationsProvider.notifier).markAllRead();
    if (!mounted) return;
    setState(() {
      _items = _items?.map((e) => e.read()).toList();
    });
  }

  Future<void> _clearAll() async {
    await ref.read(notificationsProvider.notifier).clearAll();
    if (mounted) setState(() => _items = const []);
  }

  Future<void> _open(AlertItem item) async {
    if (!item.isRead) {
      unawaited(ref.read(notificationsProvider.notifier).markItemRead(item));
      if (mounted) {
        setState(() {
          _items = _items?.map((e) => e.id == item.id ? e.read() : e).toList();
        });
      }
    }
    if (item.panelId.isEmpty) return;
    for (final p in widget.panels) {
      if (p.pnlAccNo == item.panelId) {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => LogsScreen(panelData: p)));
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final hasUnread = items?.any((e) => !e.isRead) ?? false;
    return Scaffold(
      appBar: CustomAppBar(
        pageName: 'Notifications',
        isFilter: false,
        isDash: false,
        extraActions: [
          if (items != null && hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text(
                'Mark read',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w700,
                  color: CustomAppBar.ink,
                ),
              ),
            ),
          if (items != null && items.isNotEmpty)
            TextButton(
              onPressed: _clearAll,
              child: const Text(
                'Clear all',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w700,
                  color: CustomAppBar.ink,
                ),
              ),
            ),
        ],
      ),
      body: items == null
          ? const StateView.loading()
          : items.isEmpty
          ? StateView.empty(
              icon: Icons.notifications_none,
              title: 'No notifications yet',
              message: 'Alerts from your panels will appear here.',
              onRefresh: () => _load(markReadOnLoad: false),
            )
          : RefreshIndicator(
              color: AppPalette.ink,
              onRefresh: () => _load(markReadOnLoad: false),
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => _tile(items[i]),
              ),
            ),
    );
  }

  Widget _tile(AlertItem item) {
    final time = DateFormat('dd MMM yyyy, hh:mm a').format(item.time);
    return AppCard(
      onTap: () => unawaited(_open(item)),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Unread: a small brand-red dot.
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6, right: 10),
            decoration: BoxDecoration(
              color: item.isRead ? Colors.transparent : AppPalette.brand,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14,
                    fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.body,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13,
                    height: 1.35,
                    color: AppPalette.inkSoft,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  time,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.5,
                    color: AppPalette.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
