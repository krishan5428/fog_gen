import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';
import 'package:intl/intl.dart';

import '../../dialog/confirmation_dialog.dart';
import '../../widgets/app_bar.dart';
import 'log_entry.dart';
import 'logs_viewmodel.dart';

class LogsScreen extends ConsumerWidget {
  final PanelData panelData;

  const LogsScreen({super.key, required this.panelData});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final viewState = ref.watch(logsProvider(panelData));
    final notifier = ref.read(logsProvider(panelData).notifier);

    return Scaffold(
      backgroundColor: t.page,
      appBar: CustomAppBar(
        pageName: 'Event Logs',
        subtitle: panelData.siteName,
        isFilter: false,
        isProfile: false,
        onBack: () => Navigator.pop(context),
        extraActions: [
          if (viewState.status == LogsState.success &&
              viewState.logs.isNotEmpty)
            TextButton.icon(
              onPressed: () => _showExportDialog(context, notifier),
              icon: Icon(Icons.picture_as_pdf_outlined, size: 18, color: t.ink),
              label: Text(
                'Export',
                style: AppText.bodyStrong.copyWith(
                  color: t.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: switch (viewState.status) {
        LogsState.loading => const StateView.loading(
          message: 'Loading panel history…',
        ),
        LogsState.error => StateView.error(
          title: 'Could not load logs',
          onRetry: notifier.fetchLogs,
        ),
        LogsState.empty => const StateView.empty(
          icon: Icons.receipt_long_outlined,
          title: 'No logs yet',
          message: 'Events from this panel will appear here.',
        ),
        LogsState.success => _timelineList(context, viewState.logs, notifier),
      },
    );
  }

  Future<void> _showExportDialog(
    BuildContext context,
    LogsNotifier notifier,
  ) async {
    final confirm = await showConfirmationDialog(
      context: context,
      title: 'Save PDF',
      message:
          "This will save the logs to 'fogshield/logs' in your phone storage.",
      confirmText: 'Save',
      cancelText: 'Cancel',
    );

    if (confirm == true && context.mounted) {
      notifier.exportPdf(context);
    }
  }

  Widget _timelineList(
    BuildContext context,
    List<LogEntry> logs,
    LogsNotifier notifier,
  ) {
    final t = context.tokens;
    final groups = groupLogsByDay(logs);

    return RefreshIndicator(
      color: t.ink,
      onRefresh: notifier.fetchLogs,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        itemCount: groups.length,
        itemBuilder: (context, i) => _DayGroup(group: groups[i]),
      ),
    );
  }
}

/// Logs of one calendar day, in the order they came.
class LogDay {
  LogDay(this.day, this.logs);
  final DateTime day;
  final List<LogEntry> logs;
}

/// Splits [logs] into days, keeping their order (a day seen again later
/// joins its first group).
List<LogDay> groupLogsByDay(List<LogEntry> logs) {
  final byDay = <DateTime, LogDay>{};
  for (final log in logs) {
    final ts = log.timestamp;
    final day = DateTime(ts.year, ts.month, ts.day);
    byDay.putIfAbsent(day, () => LogDay(day, [])).logs.add(log);
  }
  return byDay.values.toList();
}

/// "Today", "Yesterday" or "12 Dec 2026".
String dayLabel(DateTime day, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat('dd MMM yyyy').format(day);
}

bool _isAlert(String message) {
  final lower = message.toLowerCase();
  return lower.contains('fire') ||
      lower.contains('fog') ||
      lower.contains('alarm') ||
      lower.contains('tamper') ||
      lower.contains('panic');
}

/// One day: a heading, then a card like the Home cards with a thin line
/// between events.
class _DayGroup extends StatelessWidget {
  const _DayGroup({required this.group});

  final LogDay group;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final count = group.logs.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          dayLabel(group.day),
          action: Text(
            count == 1 ? '1 event' : '$count events',
            style: AppText.caption.copyWith(color: t.muted),
          ),
        ),
        AppCard(
          key: ValueKey('log-day-${group.day.toIso8601String()}'),
          borderColor: t.border,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0)
                  Divider(
                    key: ValueKey('log-divider-$i'),
                    height: 1,
                    // Lined up with the text, past the icon.
                    indent: AppSpacing.lg + 38 + AppSpacing.md,
                    color: t.border,
                  ),
                _LogRow(log: group.logs[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.log});

  final LogEntry log;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final alert = _isAlert(log.message);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: alert ? t.brandTint : t.surfaceMuted,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              alert ? Icons.warning_amber_rounded : Icons.history_rounded,
              size: 19,
              color: alert ? t.brand : t.ink,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              log.message,
              style: AppText.bodyStrong.copyWith(color: t.ink),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            DateFormat('hh:mm:ss a').format(log.timestamp),
            style: AppText.caption.copyWith(
              color: t.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
