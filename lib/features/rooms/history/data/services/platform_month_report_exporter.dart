import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/services/month_report.dart';
import '../../domain/services/month_report_exporter.dart';
import 'month_report_pdf.dart';

class PlatformMonthReportExporter implements MonthReportExporter {
  const PlatformMonthReportExporter();

  static const _mime = 'application/pdf';
  String _name(MonthReport report) => 'BillSplit-${report.summary.cycleId}.pdf';

  Future<Uint8List> _build(String roomName, MonthReport report) async {
    final fonts = await Future.wait([
      rootBundle.load('assets/fonts/Outfit-Regular.ttf'),
      rootBundle.load('assets/fonts/Outfit-Bold.ttf'),
    ]);
    // Asset channels run on the root isolate. Page layout and encoding can take
    // considerably longer for large months, so move that work off the UI thread.
    return compute(MonthReportPdf.render, (
      room: roomName,
      report: report,
      regular: fonts.first,
      bold: fonts.last,
    ));
  }

  @override
  Future<bool> save(String roomName, MonthReport report) async {
    final uri = await FilePicker.saveFile(
      fileName: _name(report),
      mimeType: _mime,
      bytes: await _build(roomName, report),
    );
    return uri != null;
  }

  @override
  Future<void> share(String roomName, MonthReport report) async {
    final bytes = await _build(roomName, report);
    final result = await SharePlus.instance.share(
      ShareParams(
        subject: '$roomName · ${report.summary.label}',
        files: [XFile.fromData(bytes, mimeType: _mime)],
        fileNameOverrides: [_name(report)],
      ),
    );
    if (result.status == ShareResultStatus.unavailable) {
      throw StateError('File sharing unavailable');
    }
  }
}
