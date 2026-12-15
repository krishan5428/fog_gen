import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/providers/core_providers.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:intl/intl.dart';
import 'package:logger/logger.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:permission_handler/permission_handler.dart';
import 'package:printing/printing.dart';

import 'auto_open_dialog.dart';
import 'log_entry.dart';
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

  Future<void> exportPdf(BuildContext context) async {
    final logs = state.logs;
    if (logs.isEmpty) {
      _log.i("No logs available to export. Exiting.");
      return;
    }

    // 1. CHECK PERMISSIONS (Android only)
    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      if (androidInfo.version.sdkInt <= 29) {
        _log.i("Android <= 29 detected, requesting storage permission...");
        var status = await Permission.storage.request();
        if (!status.isGranted) {
          if (context.mounted) _showToast(context, "Permission required.");
          _log.w("Storage permission denied. Cannot export.");
          return;
        }
        _log.i("Storage permission granted.");
      } else {
        _log.i(
          "Android >= 30 detected, no explicit storage permission required.",
        );
      }
    }

    try {
      // 2. GENERATE PDF
      _log.i("Generating PDF document...");
      final doc = pw.Document();
      final font = await PdfGoogleFonts.montserratRegular();
      final fontBold = await PdfGoogleFonts.montserratBold();
      final timeFormatter = DateFormat("hh:mm:ss a");
      final dateFormatter = DateFormat("MMM dd, yyyy");

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          theme: pw.ThemeData.withFont(base: font, bold: fontBold),
          build: (pw.Context context) => [
            pw.Header(level: 0, child: pw.Text("Panel Logs")),
            pw.TableHelper.fromTextArray(
              headers: ['Alert Name', 'Time', 'Date'],
              data: logs
                  .map(
                    (log) => [
                      log.message,
                      timeFormatter.format(log.timestamp),
                      dateFormatter.format(log.timestamp),
                    ],
                  )
                  .toList(),
            ),
          ],
        ),
      );

      final pdfBytes = await doc.save();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = "logs_$timestamp.pdf";
      _log.i("PDF generated, filename: $fileName");

      // 3. SAVE
      String? publicPath;

      if (Platform.isAndroid) {
        _log.i("Saving on Android...");
        final root = Directory('/storage/emulated/0/Documents');
        final exportDir = Directory('${root.path}/fogshield/logs');
        _log.i("Android export directory: ${exportDir.path}");

        if (!await exportDir.exists()) {
          await exportDir.create(recursive: true);
          _log.i("Created Android directory: ${exportDir.path}");
        }

        final exportFile = File("${exportDir.path}/$fileName");
        await exportFile.writeAsBytes(pdfBytes);
        publicPath = exportFile.path;

        _log.i("PDF saved on Android at: $publicPath");
      }

      if (Platform.isIOS) {
        _log.i("Saving on iOS...");
        final appDocDir = await getApplicationDocumentsDirectory();
        _log.i("Base iOS app documents directory: ${appDocDir.path}");

        final exportDir = Directory('${appDocDir.path}/fogshield/logs');
        _log.i("iOS export path: ${exportDir.path}");

        if (!await exportDir.exists()) {
          await exportDir.create(recursive: true);
          _log.i("Created iOS directory: ${exportDir.path}");
        } else {
          _log.i("iOS directory already exists.");
        }

        final exportFile = File("${exportDir.path}/$fileName");
        await exportFile.writeAsBytes(pdfBytes);
        publicPath = exportFile.path;

        _log.i("PDF saved on iOS at: $publicPath");
        _log.i(
          "User can find it in Files > On My iPhone > <App Name> > fogshield/logs",
        );
      }

      if (context.mounted) {
        _showToast(context, "Saved to: $publicPath");
      }

      // 4. COUNTDOWN / AUTO-OPEN DIALOG
      if (!context.mounted) return;
      _log.i("Showing countdown dialog for auto-open...");
      final bool shouldOpen =
          await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (context) => const AutoOpenDialog(),
          ) ??
          false;
      _log.i("Dialog result -> shouldOpen: $shouldOpen");

      // 5. OPEN FILE
      if (shouldOpen) {
        _log.i("Preparing temp file to open...");
        final tempDir = await getTemporaryDirectory();
        final tempFile = File("${tempDir.path}/$fileName");
        await tempFile.writeAsBytes(pdfBytes);

        _log.i("Opening file from temp: ${tempFile.path}");
        final result = await OpenFilex.open(tempFile.path);

        if (result.type != ResultType.done) {
          _log.w("Viewer could not open file: ${result.type}");
          if (!context.mounted) return;
          _showToast(context, "Could not open viewer: ${result.type}");
        } else {
          _log.i("File opened successfully.");
        }
      } else {
        _log.i("User cancelled opening. Export complete.");
      }
    } catch (e) {
      _log.e("PDF Export Error: $e");
      if (context.mounted) _showToast(context, "Error: $e");
    }
  }

  void _showToast(BuildContext context, String message) {
    ToastHelper.show(context, message);
  }
}

final logsProvider = NotifierProvider.autoDispose
    .family<LogsNotifier, LogsViewState, PanelData>(LogsNotifier.new);
