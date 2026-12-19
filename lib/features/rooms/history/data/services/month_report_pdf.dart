import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/domain/money.dart';
import '../../domain/services/month_report.dart';

typedef ReportInput = ({
  String room,
  MonthReport report,
  ByteData regular,
  ByteData bold,
});

/// Uses only the selected month. No account identifiers, avatars, payment
/// handles or contact information are included in the exported document.
abstract final class MonthReportPdf {
  static const _navy = PdfColor.fromInt(0xff011b44);
  static const _blue = PdfColor.fromInt(0xff075ce6);
  static const _pale = PdfColor.fromInt(0xfff1f5f9);
  static const _muted = PdfColor.fromInt(0xff475569);

  static Future<Uint8List> render(ReportInput input) async {
    final report = input.report;
    final summary = report.summary;
    final ledger = report.ledger;
    final paymentDate = DateFormat('d MMM yyyy, h:mm a');
    final format = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '',
      decimalDigits: 2,
    );
    String amount(int paise) => format.format(Money.toRupees(paise)).trim();
    final date = DateFormat('d MMM');
    final time = DateFormat('h:mm a');
    final document = pw.Document(
      title: 'BillSplit · ${summary.label}',
      author: 'BillSplit',
    );
    final theme = pw.ThemeData.withFont(
      base: pw.Font.ttf(input.regular),
      bold: pw.Font.ttf(input.bold),
    );
    final room = _short(input.room, 60);
    final n = summary.entryCount;
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        theme: theme,
        maxPages: n + report.balances.length + ledger.payments.length + 6,
        header: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 16),
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _blue, width: 1.5)),
          ),
          child: pw.Row(
            children: [
              _text('BillSplit', bold: true, size: 17, color: _blue),
              pw.SizedBox(width: 14),
              pw.Expanded(
                child: pw.Text(
                  room,
                  maxLines: 2,
                  style: const pw.TextStyle(fontSize: 10, color: _muted),
                ),
              ),
              pw.SizedBox(width: 8),
              _text(summary.label, bold: true, size: 11),
            ],
          ),
        ),
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _text('Monthly expense report  /  Amounts in INR', color: _muted),
              _text(
                '${context.pageNumber} / ${context.pagesCount}',
                color: _muted,
              ),
            ],
          ),
        ),
        build: (_) => [
          pw.Container(
            color: _navy,
            padding: const pw.EdgeInsets.all(16),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _stat('Total spent', 'INR ${amount(summary.totalPaise)}'),
                _stat('Entries', '$n'),
                _stat(
                  'Average per entry',
                  n == 0 ? '-' : amount(report.insights.averagePaise),
                ),
              ],
            ),
          ),
          _section('Member breakdown'),
          _table(
            ['Member', 'Spent', 'Share', 'Sent', 'Received', 'Balance'],
            [3, 2, 2, 2, 2, 2],
            1,
            [
              for (final b in report.balances)
                [
                  _short(b.displayName, 60),
                  amount(b.paidPaise),
                  amount(b.owedPaise),
                  amount(ledger.sent[b.uid] ?? 0),
                  amount(ledger.received[b.uid] ?? 0),
                  amount(ledger.remainingFor(b.uid)),
                ],
            ],
          ),
          pw.SizedBox(height: 6),
          _text(
            'Balance includes payments and carry-over. Positive amounts are receivable, negative amounts are due.',
            color: _muted,
          ),
          if (report.hasBookingDifferences)
            _text(
              'Spending uses the expense date. Balances use the booking month.',
              color: _muted,
            ),
          if (ledger.result.transfers.isNotEmpty) ...[
            pw.NewPage(freeSpace: 94),
            _section(ledger.isOpen ? 'Pending payments' : 'Balance at close'),
            _table(['From', 'To', 'Outstanding'], [4, 4, 2], 2, [
              for (final t in ledger.result.transfers)
                [
                  _short(report.nameOf(t.fromUid), 54),
                  _short(report.nameOf(t.toUid), 54),
                  amount(t.amountPaise),
                ],
            ]),
          ],
          if (ledger.payments.isNotEmpty) ...[
            pw.NewPage(freeSpace: 94),
            _section('Payment history'),
            _table(
              ['Recorded', 'From', 'To', 'Method', 'Status', 'Amount'],
              [3, 2, 2, 1.5, 2, 2],
              5,
              [
                for (final p in ledger.payments)
                  [
                    paymentDate.format(p.paidAt),
                    _short(report.nameOf(p.fromUid), 54),
                    _short(report.nameOf(p.toUid), 54),
                    p.method.label,
                    p.isReversal
                        ? 'Correction'
                        : ledger.reversals.containsKey(p.id)
                        ? 'Reversed'
                        : 'Paid',
                    amount(p.signedPaise),
                  ],
              ],
            ),
          ],
          if (n > 0) ...[
            pw.NewPage(freeSpace: 94),
            _section('Expenses'),
            _table(
              ['Date', 'Description', 'Paid by', 'Added by', 'Amount'],
              [1.5, 3.8, 2, 2, 1.9],
              4,
              [
                for (final row in report.entries)
                  [
                    '${date.format(row.expense.spentAt)}\n${time.format(row.expense.spentAt)}',
                    _short(row.title, 190),
                    _short(report.nameOf(row.expense.payerUid), 54),
                    _short(report.nameOf(row.expense.createdByUid), 54),
                    amount(row.totalPaise),
                  ],
              ],
            ),
          ],
        ],
      ),
    );
    return document.save();
  }

  static String _short(String text, int limit) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.runes.length <= limit) return clean;
    return '${String.fromCharCodes(clean.runes.take(limit - 1))}…';
  }

  static pw.Widget _text(
    String value, {
    double size = 9,
    bool bold = false,
    PdfColor color = _navy,
  }) => pw.Text(
    value,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  );

  static pw.Widget _stat(String label, String value) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      _text(label, color: PdfColors.white),
      pw.SizedBox(height: 4),
      _text(value, bold: true, size: 16, color: PdfColors.white),
    ],
  );

  static pw.Widget _section(String title) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
    child: _text(title, bold: true, size: 14),
  );

  static pw.Table _table(
    List<String> labels,
    List<double> widths,
    int numericFrom,
    List<List<String>> data,
  ) {
    pw.TableRow row(List<String> cells, int index) => pw.TableRow(
      repeat: index < 0,
      decoration: pw.BoxDecoration(
        color: index < 0
            ? _blue
            : index.isEven
            ? _pale
            : PdfColors.white,
      ),
      children: [
        for (var i = 0; i < cells.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            child: pw.Align(
              alignment: i < numericFrom
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _text(
                cells[i],
                bold: index < 0 || i == labels.length - 1,
                color: index < 0 ? PdfColors.white : _navy,
              ),
            ),
          ),
      ],
    );
    return pw.Table(
      columnWidths: {
        for (int i = 0; i < widths.length; i++)
          i: pw.FlexColumnWidth(widths[i]),
      },
      children: [
        row(labels, -1),
        for (int i = 0; i < data.length; i++) row(data[i], i),
      ],
    );
  }
}
