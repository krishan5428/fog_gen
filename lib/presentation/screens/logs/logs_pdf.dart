import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/core/data/pojo/panel_data.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'log_entry.dart';

/// Hands the finished PDF to the phone (share sheet). Swapped in tests.
typedef PdfSharer = Future<void> Function(Uint8List bytes, String filename);

final pdfSharerProvider = Provider<PdfSharer>(
  (ref) =>
      (bytes, filename) => Printing.sharePdf(bytes: bytes, filename: filename),
);

/// The app's own Montserrat, so export works offline.
Future<pw.ThemeData> _pdfTheme() async {
  Future<pw.Font> load(String name) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/montserrat_$name.ttf'));
  return pw.ThemeData.withFont(
    base: await load('regular'),
    bold: await load('bold'),
  );
}

/// e.g. FogShield_Logs_Main_Office_20261215_1432.pdf
String logsPdfFileName(PanelData panel, DateTime now) {
  final site = panel.siteName.trim().replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  final stamp = DateFormat('yyyyMMdd_HHmm').format(now);
  final parts = [
    'FogShield_Logs',
    if (site.replaceAll('_', '').isNotEmpty) site,
    stamp,
  ];
  return '${parts.join('_')}.pdf';
}

/// A4 report: site, model and export time on top, then one table per day.
Future<Uint8List> buildLogsPdf({
  required PanelData panel,
  required List<LogEntry> logs,
  required DateTime now,
}) async {
  final doc = pw.Document(theme: await _pdfTheme());
  final grey = PdfColor.fromInt(0xFF64748B);
  final line = PdfColor.fromInt(0xFFE2E8F0);
  final site = panel.siteName.trim().isEmpty ? 'Panel' : panel.siteName.trim();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
          style: pw.TextStyle(fontSize: 9, color: grey),
        ),
      ),
      build: (ctx) => [
        pw.Text(
          'Event Logs',
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          site,
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        if (panel.panelName.trim().isNotEmpty)
          pw.Text(panel.panelName.trim(), style: pw.TextStyle(color: grey)),
        pw.SizedBox(height: 4),
        pw.Text(
          'Exported ${DateFormat('dd MMM yyyy, hh:mm a').format(now)}'
          '  ·  ${logs.length} ${logs.length == 1 ? 'event' : 'events'}',
          style: pw.TextStyle(fontSize: 9, color: grey),
        ),
        pw.Divider(color: line),
        for (final day in groupLogsByDay(logs)) ...[
          pw.SizedBox(height: 10),
          pw.Text(
            DateFormat('EEEE, dd MMM yyyy').format(day.day),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Time', 'Event'],
            data: [
              for (final log in day.logs)
                [DateFormat('hh:mm:ss a').format(log.timestamp), log.message],
            ],
            columnWidths: {
              0: const pw.FixedColumnWidth(90),
              1: const pw.FlexColumnWidth(),
            },
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: grey,
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF1F5F9),
            ),
            border: pw.TableBorder(
              horizontalInside: pw.BorderSide(color: line, width: 0.5),
              bottom: pw.BorderSide(color: line, width: 0.5),
            ),
            cellAlignment: pw.Alignment.centerLeft,
          ),
        ],
      ],
    ),
  );
  return doc.save();
}
