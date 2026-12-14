import 'package:flutter/material.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../dialog/confirmation_dialog.dart';
import '../../../core/repo/logs_service.dart';
import '../../widgets/app_bar.dart';
import 'log_entry.dart';
import 'logs_viewmodel.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/presentation/widgets/ui/ui.dart';

class LogsScreen extends StatelessWidget {
  final PanelData panelData;

  const LogsScreen({super.key, required this.panelData});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          LogsViewModel(logsService: LogsService(), panelData: panelData),
      child: const _LogsView(),
    );
  }
}

class _LogsView extends StatelessWidget {
  const _LogsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.page,
      appBar: CustomAppBar(
        pageName: "Logs",
        isFilter: false,
        isDash: false,
        isProfile: false,
        onBack: () => Navigator.pop(context),
        extraActions: [
          Consumer<LogsViewModel>(
            builder: (context, vm, child) {
              if (vm.state == LogsState.success && vm.logs.isNotEmpty) {
                return TextButton(
                  onPressed: () => _showExportDialog(context, vm),
                  child: Text(
                    "Export Log",
                    style: AppText.bodyStrong.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Consumer<LogsViewModel>(
        builder: (context, vm, _) {
          switch (vm.state) {
            case LogsState.loading:
              return const StateView.loading();
            case LogsState.error:
              return StateView.error(
                title: 'Could not load logs',
                onRetry: vm.fetchLogs,
              );
            case LogsState.empty:
              return const StateView.empty(
                icon: Icons.receipt_long_outlined,
                title: 'No logs yet',
                message: 'Events from this panel will appear here.',
              );
            case LogsState.success:
              return _tableState(vm.logs);
          }
        },
      ),
    );
  }

  Future<void> _showExportDialog(BuildContext context, LogsViewModel vm) async {
    final bool? confirm = await showConfirmationDialog(
      context: context,
      title: "Save PDF",
      message:
          "This will save the logs to 'fogshield/logs' in your phone storage.",
      confirmText: "Save",
      cancelText: "Cancel",
    );

    if (confirm == true && context.mounted) {
      vm.exportPdf(context);
    }
  }

  // UPDATED LOGS SCREEN AS A THREE-COLUMN TABLE
  Widget _tableState(List<LogEntry> logs) {
    final timeFormat = DateFormat("hh:mm:ss a");
    final dateFormat = DateFormat("MMM dd, yyyy");

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AppPalette.surfaceMuted),
          columnSpacing: 12,
          horizontalMargin: 10,
          columns: [
            DataColumn(
              label: Text(
                'Alert Name',
                style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            DataColumn(
              label: Text(
                'Time',
                style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            DataColumn(
              label: Text(
                'Date',
                style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ],
          rows: logs.map((log) {
            return DataRow(
              cells: [
                DataCell(
                  SizedBox(
                    width: 120, // Constrain width for long alert names
                    child: Text(
                      log.message,
                      style: AppText.small,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                  ),
                ),
                DataCell(
                  Text(
                    timeFormat.format(log.timestamp),
                    style: AppText.caption.copyWith(color: AppPalette.ink),
                  ),
                ),
                DataCell(
                  Text(
                    dateFormat.format(log.timestamp),
                    style: AppText.caption.copyWith(color: AppPalette.ink),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
