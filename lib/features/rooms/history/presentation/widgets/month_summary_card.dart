import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../settlements/presentation/widgets/payment_rows.dart';
import '../../../settlements/presentation/widgets/payment_stamp.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/month_report.dart';
import 'history_style.dart';

class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard({
    super.key,
    required this.roomId,
    required this.report,
    required this.myUid,
    required this.onTap,
    required this.isCurrent,
  });

  final String roomId;
  final MonthReport report;
  final String myUid;
  final VoidCallback onTap;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final month = report.summary;
    final ledger = report.ledger;
    final remaining = ledger.remainingFor(myUid);
    final transfers = ledger.result.transfersFor(myUid);
    return HistoryPanel(
      onTap: onTap,
      highlight: isCurrent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                color: AppColors.brandBlue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(month.label, style: roomHeading)),
              if (isCurrent)
                const Text(
                  'Current',
                  style: TextStyle(
                    color: AppColors.brandBlue,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right,
                color: AppColors.lightTextSecondary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                roomMoney(month.totalPaise),
                style: roomHeading.copyWith(fontSize: 23),
              ),
              Text(
                '${entryCount(month.entryCount)} · ${memberCount(report.balances.length)}',
                style: roomCaption,
              ),
            ],
          ),
          const Divider(height: 24, color: AppColors.lightBorder),
          BalanceStrip(
            balance: report.settlement.balanceOf(myUid),
            remaining: remaining,
            personal: true,
          ),
          PaymentBreakdown(ledger: ledger, uid: myUid),
          if (report.hasBookingDifferences)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(bookingNote, style: roomCaption),
            ),
          const Divider(height: 22, color: AppColors.lightBorder),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (ledger.isOpen)
                SettlementBadge(status: ledger.status)
              else
                const PaymentStamp(
                  label: 'Closed',
                  color: AppColors.lightTextSecondary,
                ),
              if (ledger.outstandingPaise > 0)
                Text(
                  '${ledger.isOpen ? 'Room due' : 'Due at close'} ${roomMoney(ledger.outstandingPaise)}',
                  style: roomCaption,
                ),
            ],
          ),
          if (ledger.isOpen && transfers.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final transfer in transfers)
              PendingPayment(
                key: ValueKey((transfer.fromUid, transfer.toUid)),
                transfer: transfer,
                ledger: ledger,
                roomId: roomId,
                myUid: myUid,
                nameOf: report.nameOf,
              ),
            if (remaining < 0)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'The receiver confirms your payment.',
                  style: roomCaption,
                ),
              ),
          ] else if (!ledger.isOpen && ledger.outstandingPaise > 0)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Check the open month for any balance carried over.',
                style: roomCaption,
              ),
            )
          else if (remaining == 0 && ledger.outstandingPaise > 0)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Your balance is settled.', style: roomCaption),
            ),
        ],
      ),
    );
  }
}
