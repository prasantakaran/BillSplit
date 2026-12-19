import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../settlements/domain/models/room_payment.dart';
import '../../../settlements/presentation/widgets/payment_rows.dart';
import '../../../settlements/presentation/widgets/payment_sheet.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/month_report.dart';
import 'history_style.dart';

class MonthPayments extends StatelessWidget {
  const MonthPayments({
    super.key,
    required this.report,
    required this.roomId,
    required this.myUid,
  });
  final MonthReport report;
  final String roomId;
  final String myUid;

  @override
  Widget build(BuildContext context) {
    final ledger = report.ledger;
    final due = ledger.result.transfers;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Room due ${roomMoney(ledger.outstandingPaise)}',
                      style: roomHeading,
                    ),
                    SettlementBadge(status: ledger.status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  !ledger.isOpen
                      ? 'This cycle is closed. Carried balances are settled in the open cycle.'
                      : 'Only the person receiving money can clear a payment.',
                  style: roomCaption,
                ),
                if (report.hasBookingDifferences)
                  const Text(bookingNote, style: roomCaption),
                if (due.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Pending payments', style: roomHeading),
                ],
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: due.length,
          itemBuilder: (_, index) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: HistoryPanel(
              child: PendingPayment(
                transfer: due[index],
                ledger: ledger,
                roomId: roomId,
                myUid: myUid,
                nameOf: report.nameOf,
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Text(
              ledger.receipts.isEmpty
                  ? 'No payments recorded yet.'
                  : 'Payment history',
              style: ledger.receipts.isEmpty ? roomCaption : roomHeading,
            ),
          ),
        ),
        SliverList.builder(
          itemCount: ledger.receipts.length,
          itemBuilder: (_, index) {
            final receipt = ledger.receipts[index];
            final reversal = ledger.reversals[receipt.id];
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: HistoryPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PaymentReceipt(
                      receipt: receipt,
                      nameOf: report.nameOf,
                      myUid: myUid,
                      reversed: reversal != null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_when(receipt)} · ${receipt.method.label}',
                      style: roomCaption,
                    ),
                    if (receipt.note?.isNotEmpty ?? false) Text(receipt.note!),
                    if (reversal != null) ...[
                      const Divider(),
                      Text(
                        'Reversed by ${report.nameOf(reversal.toUid)} · ${_when(reversal)}',
                        style: roomCaption,
                      ),
                      Text(reversal.note ?? ''),
                    ] else if (ledger.canReverse(myUid, receipt))
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => showPaymentSheet(
                            context,
                            roomId: roomId,
                            ledger: ledger,
                            myUid: myUid,
                            payer: report.nameOf(receipt.fromUid),
                            receipt: receipt,
                          ),
                          icon: const Icon(Icons.undo_rounded, size: 18),
                          label: const Text('Reverse'),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  static final _date = DateFormat('d MMM yyyy · h:mm a');
  String _when(RoomPayment payment) => _date.format(payment.paidAt);
}
