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
/// [AlertInbox] when offline). Supports standalone pushed mode and
/// [embedded] mode inside the Home shell's Alerts tab.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.panels,
    this.embedded = false,
  });

  /// The user's panels, to open an alert's event history.
  final List<PanelData> panels;

  /// When true, renders with an inline tab header instead of a back-bar Scaffold.
  final bool embedded;

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<AlertItem>? _items;
  StreamSubscription<dynamic>? _foregroundSub;
  bool _unreadOnly = false;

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
    setState(() => _items = snapshot.items);
    // In embedded tab mode, only mark read on explicit user action or tap
    // unless already visiting the tab directly.
    if (!widget.embedded &&
        markReadOnLoad &&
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
    final t = context.tokens;
    final items = widget.embedded
        ? (ref.watch(notificationsProvider).items.isNotEmpty || _items != null
              ? ref.watch(notificationsProvider).items
              : _items)
        : _items;
    final hasUnread = items?.any((e) => !e.isRead) ?? false;
    final visibleItems = items == null
        ? null
        : (_unreadOnly ? items.where((e) => !e.isRead).toList() : items);

    final body = Column(
      children: [
        if (widget.embedded) _embeddedHeader(context, items, hasUnread),
        if (items != null && items.isNotEmpty) _filterBar(t, items),
        Expanded(
          child: visibleItems == null
              ? const StateView.loading()
              : items!.isEmpty
              ? StateView.empty(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications yet',
                  message: 'Alerts from your panels will appear here.',
                  onRefresh: () => _load(markReadOnLoad: false),
                )
              : visibleItems.isEmpty
              ? StateView.empty(
                  icon: Icons.mark_email_read_outlined,
                  title: 'All caught up',
                  message: 'You have no unread alerts.',
                  actionLabel: 'Show all',
                  onAction: () => setState(() => _unreadOnly = false),
                )
              : RefreshIndicator(
                  color: t.ink,
                  onRefresh: () => _load(markReadOnLoad: false),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
                    itemCount: visibleItems.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, i) => _tile(visibleItems[i]),
                  ),
                ),
        ),
      ],
    );

    if (widget.embedded) {
      return ColoredBox(color: t.page, child: body);
    }

    return Scaffold(
      backgroundColor: t.page,
      appBar: CustomAppBar(
        pageName: 'Notifications',
        isFilter: false,
        isDash: false,
        extraActions: [
          if (items != null && hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: Text(
                'Mark read',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w700,
                  color: t.ink,
                ),
              ),
            ),
          if (items != null && items.isNotEmpty)
            TextButton(
              onPressed: _clearAll,
              child: Text(
                'Clear all',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w700,
                  color: t.ink,
                ),
              ),
            ),
        ],
      ),
      body: body,
    );
  }

  Widget _embeddedHeader(
    BuildContext context,
    List<AlertItem>? items,
    bool hasUnread,
  ) {
    final t = context.tokens;
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        MediaQuery.paddingOf(context).top + AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Alerts',
              style: AppText.display.copyWith(fontSize: 22, color: t.ink),
            ),
          ),
          if (items != null && hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: Text(
                'Mark read',
                style: AppText.small.copyWith(
                  fontWeight: FontWeight.w700,
                  color: t.ink,
                ),
              ),
            ),
          if (items != null && items.isNotEmpty)
            TextButton(
              onPressed: _clearAll,
              child: Text(
                'Clear all',
                style: AppText.small.copyWith(
                  fontWeight: FontWeight.w700,
                  color: t.brand,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filterBar(AppTokens t, List<AlertItem> items) {
    final unreadCount = items.where((e) => !e.isRead).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: Row(
        children: [
          _FilterPill(
            label: 'All (${items.length})',
            selected: !_unreadOnly,
            onTap: () => setState(() => _unreadOnly = false),
          ),
          const SizedBox(width: AppSpacing.sm),
          _FilterPill(
            label: 'Unread ($unreadCount)',
            selected: _unreadOnly,
            onTap: () => setState(() => _unreadOnly = true),
          ),
        ],
      ),
    );
  }

  Widget _tile(AlertItem item) {
    final t = context.tokens;
    final time = DateFormat('dd MMM yyyy, hh:mm a').format(item.time);
    return AppCard(
      onTap: () => unawaited(_open(item)),
      borderColor: item.isRead ? t.border : t.brand.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: item.isRead ? t.surfaceMuted : t.brandTint,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(
              item.isRead
                  ? Icons.notifications_none_rounded
                  : Icons.notifications_active_rounded,
              size: 19,
              color: item.isRead ? t.muted : t.brand,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: AppText.bodyStrong.copyWith(
                          fontWeight: item.isRead
                              ? FontWeight.w600
                              : FontWeight.w800,
                          color: t.ink,
                        ),
                      ),
                    ),
                    if (!item.isRead)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(left: 6),
                        decoration: BoxDecoration(
                          color: t.brand,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.body,
                  style: AppText.body.copyWith(
                    fontSize: 13,
                    height: 1.35,
                    color: t.inkSoft,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 12, color: t.muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        time,
                        style: AppText.caption.copyWith(color: t.muted),
                      ),
                    ),
                    if (item.panelId.isNotEmpty)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: t.muted,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? t.ink : t.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: selected ? t.ink : t.borderStrong),
        ),
        child: Text(
          label,
          style: AppText.small.copyWith(
            fontWeight: FontWeight.w600,
            color: selected ? (t.onInk) : t.inkSoft,
          ),
        ),
      ),
    );
  }
}
