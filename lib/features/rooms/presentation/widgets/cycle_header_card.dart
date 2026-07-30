import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/member_balance.dart';
import '../../domain/money.dart';

/// The "where do I stand this month" summary above the room's tabs.
class CycleHeaderCard extends StatelessWidget {
  const CycleHeaderCard({
    super.key,
    required this.cycleLabel,
    required this.totalSpentPaise,
    required this.myBalance,
  });

  final String cycleLabel;
  final int totalSpentPaise;

  /// Null while the room is still loading or if the user isn't a member.
  final MemberBalance? myBalance;

  @override
  Widget build(BuildContext context) {
    final int net = myBalance?.netPaise ?? 0;
    final bool settled = net == 0;
    final Color accent = settled
        ? AppColors.lightTextSecondary
        : (net > 0 ? AppColors.positiveAmount : AppColors.negativeAmount);

    final String headline = settled
        ? 'You\'re all square'
        : (net > 0 ? 'You are owed' : 'You owe');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 16,
                color: AppColors.lightTextSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                cycleLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.lightTextSecondary,
                ),
              ),
              const Spacer(),
              Text(
                'Spent ${CurrencyFormatter.format(Money.toRupees(totalSpentPaise))}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            headline,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            settled
                ? '—'
                : CurrencyFormatter.format(Money.toRupees(net.abs())),
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
