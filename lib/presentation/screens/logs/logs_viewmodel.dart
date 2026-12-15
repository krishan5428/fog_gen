import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:logger/logger.dart';

import 'log_entry.dart';
import 'logs_pdf.dart';
import 'package:fog_gen_new/core/utils/toast_helper.dart';

enum LogsState { loading, success, empty, error }

final _log = Logger(printer: PrettyPrinter(methodCount: 2));

@immutable
class LogsViewState {
  const LogsViewState({this.status = LogsState.loading, this.logs = const []});

  final LogsState status;
  final List<LogEntry> logs;

  LogsViewState copyWith({LogsState? status, List<LogEntry>? logs}) {
    return LogsViewState(
      status: status ?? this.status,
      logs: logs ?? this.logs,
    );
  }
}

class LogsNotifier extends Notifier<LogsViewState> {
  LogsNotifier(this.panelData);

  final PanelData panelData;
  bool _disposed = false;

  @override
  LogsViewState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    unawaited(Future.microtask(fetchLogs));
    return const LogsViewState(status: LogsState.loading);
  }

  bool get _isAlive => !_disposed && ref.mounted;

  Future<void> fetchLogs() async {
    if (!_isAlive) return;
    if (state.status != LogsState.loading) {
      state = state.copyWith(status: LogsState.loading);
    }

    try {
      final rawList = await ref
          .read(logsServiceProvider)
          .fetchLogs(
            pnlId: panelData.pnlId.toString(),
            usrId: panelData.usrId.toString(),
            ipAdd: panelData.ipAdd,
            port: panelData.portNo,
            rcvrNo: panelData.pnlRcvrNo,
            accNo: panelData.pnlAccNo,
            lineNo: panelData.pnlLineNo,
            mac: panelData.pnlMac,
            ver: panelData.pnlVer,
          );
      if (!_isAlive) return;

      if (rawList.isEmpty) {
        state = state.copyWith(status: LogsState.empty, logs: const []);
      } else {
        state = state.copyWith(
          status: LogsState.success,
          logs: rawList.map((e) => LogEntry.fromJson(e)).toList(),
        );
      }
    } catch (_) {
      if (!_isAlive) return;
      state = state.copyWith(status: LogsState.error);
    }
  }

  /// Builds the PDF and opens the phone's share sheet (save to Files,
  /// WhatsApp, email…). Needs no storage permission or internet.
  Future<void> exportPdf(BuildContext context) async {
    final logs = state.logs;
    if (logs.isEmpty) return;
    try {
      final now = DateTime.now();
      final bytes = await buildLogsPdf(panel: panelData, logs: logs, now: now);
      await ref.read(pdfSharerProvider)(bytes, logsPdfFileName(panelData, now));
    } catch (e) {
      _log.e('PDF export failed: $e');
      if (context.mounted) {
        ToastHelper.error(
          context,
          'Could not export the logs. Please try again.',
        );
      }
    }
  }
}

final logsProvider = NotifierProvider.autoDispose
    .family<LogsNotifier, LogsViewState, PanelData>(LogsNotifier.new);
