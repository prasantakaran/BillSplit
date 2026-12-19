import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/settlement_transfer.dart';
import '../../domain/money.dart';

/// One "X pays Y ₹Z" instruction.
///
/// Unlike the bill flow's SettlementCard the signed-in user can be on either
/// end, so the card reads differently depending on which.
class TransferCard extends StatelessWidget {
  const TransferCard({
    super.key,
    required this.transfer,
    required this.fromName,
    required this.toName,
    required this.myUid,
  });

  final SettlementTransfer transfer;
  final String fromName;
  final String toName;
  final String myUid;

  @override
  Widget build(BuildContext context) {
    final bool iPay = transfer.fromUid == myUid;
    final bool iReceive = transfer.toUid == myUid;
    final Color accent = iPay
        ? AppColors.negativeAmount
        : (iReceive ? AppColors.positiveAmount : AppColors.lightTextSecondary);

    final String headline = iPay
        ? 'You pay $toName'
        : (iReceive ? '$fromName pays you' : '$fromName pays $toName');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(
          color: iPay || iReceive
              ? accent.withValues(alpha: 0.35)
              : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.12),
            ),
            child: Icon(
              iPay ? Icons.arrow_upward : Icons.arrow_downward,
              size: 18,
              color: accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              headline,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.lightTextPrimary,
              ),
            ),
          ),
          Text(
            CurrencyFormatter.format(Money.toRupees(transfer.amountPaise)),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
