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
        isDash: false,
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
    final timeFormat = DateFormat('hh:mm:ss a');
    final dateFormat = DateFormat('dd MMM yyyy');

    return RefreshIndicator(
      color: t.ink,
      onRefresh: notifier.fetchLogs,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        itemCount: logs.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final log = logs[index];
          final lower = log.message.toLowerCase();
          final isAlert =
              lower.contains('fire') ||
              lower.contains('fog') ||
              lower.contains('alarm') ||
              lower.contains('tamper') ||
              lower.contains('panic');
          return AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isAlert ? t.brandTint : t.surfaceMuted,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(
                    isAlert
                        ? Icons.warning_amber_rounded
                        : Icons.history_rounded,
                    size: 18,
                    color: isAlert ? t.brand : t.inkSoft,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        log.message,
                        style: AppText.bodyStrong.copyWith(color: t.ink),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 12,
                            color: t.muted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            dateFormat.format(log.timestamp),
                            style: AppText.caption.copyWith(color: t.muted),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            Icons.schedule_rounded,
                            size: 12,
                            color: t.muted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            timeFormat.format(log.timestamp),
                            style: AppText.caption.copyWith(color: t.muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
