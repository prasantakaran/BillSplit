import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/models/room_payment.dart';
import '../../domain/models/settlement_transfer.dart';
import '../../domain/services/month_report.dart';
import '../../domain/services/payment_ledger.dart';
import 'history_style.dart';
import 'payment_sheet.dart';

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
                      'Room due ${historyMoney(ledger.outstandingPaise)}',
                      style: historyHeading,
                    ),
                    SettlementBadge(status: ledger.status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  !ledger.isOpen
                      ? 'This cycle is closed. Carried balances are settled in the open cycle.'
                      : 'Only the person receiving money can clear a payment.',
                  style: historyCaption,
                ),
                if (report.hasBookingDifferences)
                  const Text(bookingNote, style: historyCaption),
                if (due.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Pending payments', style: historyHeading),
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
              style: ledger.receipts.isEmpty ? historyCaption : historyHeading,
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
                      style: historyCaption,
                    ),
                    if (receipt.note?.isNotEmpty ?? false) Text(receipt.note!),
                    if (reversal != null) ...[
                      const Divider(),
                      Text(
                        'Reversed by ${report.nameOf(reversal.toUid)} · ${_when(reversal)}',
                        style: historyCaption,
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

class PendingPayment extends StatelessWidget {
  const PendingPayment({
    super.key,
    required this.transfer,
    required this.ledger,
    required this.roomId,
    required this.myUid,
    required this.nameOf,
  });
  final SettlementTransfer transfer;
  final PaymentLedger ledger;
  final String roomId;
  final String myUid;
  final String Function(String) nameOf;

  @override
  Widget build(BuildContext context) {
    final paying = transfer.fromUid == myUid;
    final receiving = transfer.toUid == myUid;
    final color = paying
        ? AppColors.negativeAmount
        : receiving
        ? AppColors.positiveAmount
        : AppColors.lightTextSecondary;
    final from = nameOf(transfer.fromUid);
    final to = receiving ? 'you' : nameOf(transfer.toUid);
    return Row(
      children: [
        Expanded(
          child: Text(
            paying ? 'You pay $to' : '$from pays $to',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              historyMoney(transfer.amountPaise),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (ledger.canConfirm(myUid, transfer)) ...[
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => showPaymentSheet(
              context,
              roomId: roomId,
              ledger: ledger,
              myUid: myUid,
              payer: from,
              transfer: transfer,
            ),
            style: FilledButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: AppColors.brandBlue,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(64, 36),
            ),
            child: const Text('Clear', style: TextStyle(fontSize: 13)),
          ),
        ],
      ],
    );
  }
}

class PaymentReceipt extends StatelessWidget {
  const PaymentReceipt({
    super.key,
    required this.receipt,
    required this.myUid,
    required this.nameOf,
    this.reversed = false,
  });
  final RoomPayment receipt;
  final String myUid;
  final String Function(String) nameOf;
  final bool reversed;

  @override
  Widget build(BuildContext context) {
    final from = receipt.fromUid == myUid ? 'You' : nameOf(receipt.fromUid);
    final receiving = receipt.toUid == myUid;
    final to = receiving ? 'you' : nameOf(receipt.toUid);
    return Row(
      children: [
        Expanded(
          child: Text(
            '$from paid $to  ${historyMoney(receipt.amountPaise)}',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: reversed
                  ? AppColors.lightTextSecondary
                  : AppColors.brandNavy,
            ),
          ),
        ),
        const SizedBox(width: 6),
        PaymentStamp(
          label: reversed
              ? 'REVERSED'
              : receiving
              ? 'RECEIVED'
              : 'PAID',
          color: reversed
              ? AppColors.lightTextSecondary
              : AppColors.positiveAmount,
        ),
      ],
    );
  }
}
