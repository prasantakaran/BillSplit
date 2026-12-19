import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/member_balance.dart';
import '../../domain/money.dart';

/// One member's position, with the working shown so people can check it.
class MemberBalanceCard extends StatelessWidget {
  const MemberBalanceCard({
    super.key,
    required this.balance,
    required this.isMe,
  });

  final MemberBalance balance;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final int net = balance.netPaise;
    final Color accent = net == 0
        ? AppColors.lightTextSecondary
        : (net > 0 ? AppColors.positiveAmount : AppColors.negativeAmount);
    final String status = net == 0
        ? 'Settled'
        : (net > 0 ? 'To Receive' : 'To Pay');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isMe ? '${balance.displayName} (you)' : balance.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    status,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.lightTextSecondary,
                    ),
                  ),
                  Text(
                    net == 0
                        ? '—'
                        : CurrencyFormatter.format(Money.toRupees(net.abs())),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.lightBorder),
          const SizedBox(height: 10),
          _row('Paid for the room', balance.paidPaise),
          _row('Their share', -balance.owedPaise),
          if (balance.openingPaise != 0)
            _row('Carried forward', balance.openingPaise),
          if (balance.settledPaise != 0)
            _row('Settle-up payments', balance.settledPaise),
        ],
      ),
    );
  }

  Widget _row(String label, int paise) {
    final String sign = paise > 0 ? '+' : (paise < 0 ? '−' : '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          Text(
            '$sign${CurrencyFormatter.format(Money.toRupees(paise.abs()))}',
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
