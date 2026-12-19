import 'dart:convert';
import 'dart:io';

import 'package:bill_split/features/rooms/history/data/services/month_report_pdf.dart';
import 'package:bill_split/features/rooms/history/domain/services/month_report.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_payment.dart';
import 'package:bill_split/features/rooms/settlements/domain/services/payment_ledger.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'room_history_fixtures.dart';

void main() {
  test('a full month of entries paginates with the bundled fonts', () async {
    Future<ByteData> font(String weight) async => ByteData.sublistView(
      await File('assets/fonts/Outfit-$weight.ttf').readAsBytes(),
    );
    final summary = reportFor([
      ...february,
      for (var i = 1; i <= 36; i++)
        taxi.copyWith(
          spentAt: DateTime(2024, 2, 1 + i % 28, 12, i),
          amountPaise: 1000 * i + 15,
          description: i == 17
              ? 'Market shopping and delivery ' * 10
              : 'Shared purchase $i',
        ),
    ]).summary;
    RoomPayment payment(String id, int day, int amount, {String? reversalOf}) =>
        RoomPayment(
          id: id,
          cycleId: summary.cycleId,
          fromUid: 'b',
          toUid: 'a',
          amountPaise: amount,
          paidAt: DateTime(2024, 3, day, 12, 30),
          method: PaymentMethod.upi,
          reversalOf: reversalOf,
        );
    final report = MonthReport(
      summary,
      roomMembers,
      ledger: PaymentLedger(
        cycleId: summary.cycleId,
        members: roomMembers,
        expenses: summary.expenses,
        payments: [
          payment('3', 3, 125000),
          payment('2', 2, 150000, reversalOf: '1'),
          payment('1', 1, 150000),
        ],
      ),
    );
    final bytes = await compute(MonthReportPdf.render, (
      room: 'Park Street Apartment',
      report: report,
      regular: await font('Regular'),
      bold: await font('Bold'),
    ));
    final contents = latin1.decode(bytes);
    expect(contents, startsWith('%PDF-'));
    expect(
      RegExp(r'/Type\s*/Page\b').allMatches(contents).length,
      greaterThan(1),
    );
    if (const bool.fromEnvironment('WRITE_HISTORY_SAMPLE')) {
      await File('build/history-sample.pdf').writeAsBytes(bytes);
    }
  });
}
