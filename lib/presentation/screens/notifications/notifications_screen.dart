import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../constants/app_colors.dart';
import '../../../core/data/pojo/panel_data.dart';
import '../../../core/notifications/alert_inbox.dart';
import '../../../utils/navigation.dart';
import '../../widgets/app_bar.dart';
import '../logs/logs_screen.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// Alerts received on this phone for the signed-in user (newest 100),
/// opened from the bell on Home. Opening it marks them read; tapping one
/// opens that panel's event history.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.panels});

  /// The user's panels, to open an alert's event history.
  final List<PanelData> panels;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AlertItem>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await AlertInbox.list();
    if (!mounted) return;
    // Show this visit's unread ones as unread, then mark everything read.
    setState(() => _items = items);
    await AlertInbox.markAllRead();
  }

  Future<void> _clearAll() async {
    await AlertInbox.clear();
    if (mounted) setState(() => _items = const []);
  }

  void _open(AlertItem item) {
    if (item.panelId.isEmpty) return;
    for (final p in widget.panels) {
      if (p.pnlAccNo == item.panelId) {
        CustomNavigation.instance.push(
          context: context,
          screen: LogsScreen(panelData: p),
        );
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: CustomAppBar(
        pageName: 'Notifications',
        isFilter: false,
        isDash: false,
        extraActions: [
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
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'No notifications yet',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Alerts from your panels will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 13,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _tile(items[i]),
            ),
    );
  }

  Widget _tile(AlertItem item) {
    final time = DateFormat('dd MMM yyyy, hh:mm a').format(item.time);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(item),
        child: Padding(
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
                  color: item.isRead ? Colors.transparent : AppColors.brandRed,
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
                        fontWeight: item.isRead
                            ? FontWeight.w600
                            : FontWeight.w800,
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
        ),
      ),
    );
  }
}
