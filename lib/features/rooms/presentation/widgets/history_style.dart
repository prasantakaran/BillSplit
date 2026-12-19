import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/member_balance.dart';
import '../../domain/money.dart';
import '../../domain/services/payment_ledger.dart';

String historyMoney(int paise) =>
    CurrencyFormatter.format(Money.toRupees(paise));
String entryCount(int n) => n == 1 ? '1 entry' : '$n entries';
String memberCount(int n) => n == 1 ? '1 member' : '$n members';

const historyCaption = TextStyle(
  fontSize: 12.5,
  color: AppColors.lightTextSecondary,
);
const historyHeading = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
  color: AppColors.brandNavy,
);
const netNote =
    'Balance includes confirmed payments and any amount carried over.';
const bookingNote =
    'Spending uses the expense date. Balances and payments use the month the expense was booked.';

class SettlementBadge extends StatelessWidget {
  const SettlementBadge({super.key, required this.status});
  final SettlementStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      SettlementStatus.settled => ('Settled', AppColors.positiveAmount),
      SettlementStatus.partial => (
        'Partially settled',
        const Color(0xff975100),
      ),
      SettlementStatus.pending => ('Pending', AppColors.negativeAmount),
    };
    return PaymentStamp(label: label, color: color);
  }
}

class PaymentStamp extends StatelessWidget {
  const PaymentStamp({
    super.key,
    required this.label,
    this.color = AppColors.positiveAmount,
  });
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: AppRadii.badge,
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.3,
        ),
      ),
    ),
  );
}

class PaymentBreakdown extends StatelessWidget {
  const PaymentBreakdown({super.key, required this.ledger, required this.uid});
  final PaymentLedger ledger;
  final String uid;
  @override
  Widget build(BuildContext context) {
    final sent = ledger.sent[uid] ?? 0;
    final received = ledger.received[uid] ?? 0;
    final opening = ledger.cycle?.openingBalancesPaise[uid] ?? 0;
    if (sent == 0 && received == 0 && opening == 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (ledger.remainingFor(uid) == 0 && (sent > 0 || received > 0))
            PaymentStamp(label: sent >= received ? 'PAID' : 'RECEIVED'),
          if (opening != 0)
            Text('Carried ${historyMoney(opening)}', style: historyCaption),
          if (sent > 0)
            Text('Sent ${historyMoney(sent)}', style: historyCaption),
          if (received > 0)
            Text('Received ${historyMoney(received)}', style: historyCaption),
        ],
      ),
    );
  }
}

class HistoryPanel extends StatelessWidget {
  const HistoryPanel({
    super.key,
    required this.child,
    this.onTap,
    this.highlight = false,
  });
  final Widget child;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.lightSurface,
    shape: RoundedRectangleBorder(
      borderRadius: AppRadii.panel,
      side: BorderSide(
        color: highlight ? AppColors.brandBlue : AppColors.lightBorder,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );
}

class BalanceStrip extends StatelessWidget {
  const BalanceStrip({
    super.key,
    required this.balance,
    required this.remaining,
    this.personal = false,
  });
  final MemberBalance? balance;
  final int remaining;
  final bool personal;

  @override
  Widget build(BuildContext context) {
    final net = remaining;
    return Row(
      children: [
        _Value(
          personal ? 'You spent' : 'Spent',
          historyMoney(balance?.paidPaise ?? 0),
        ),
        _Value(
          personal ? 'Your share' : 'Share',
          historyMoney(balance?.owedPaise ?? 0),
        ),
        _Value(
          net == 0
              ? 'Balance'
              : net > 0
              ? 'To receive'
              : 'To pay',
          '${net > 0 ? '+' : ''}${historyMoney(net)}',
          color: net == 0
              ? AppColors.brandNavy
              : (net > 0 ? AppColors.positiveAmount : AppColors.negativeAmount),
        ),
      ],
    );
  }
}

class _Value extends StatelessWidget {
  const _Value(this.label, this.value, {this.color = AppColors.brandNavy});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: historyCaption),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
