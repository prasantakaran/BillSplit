import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/member_balance.dart';
import '../../domain/models/settlement_transfer.dart';
import '../../domain/money.dart';

/// "Where do I stand this month", plus who has to pay whom to clear it.
///
/// The settle-up list lives here rather than on its own tab so the answer is
/// visible from wherever you are in the room.
class CycleHeaderCard extends StatelessWidget {
  const CycleHeaderCard({
    super.key,
    required this.cycleLabel,
    required this.totalSpentPaise,
    required this.myBalance,
    this.transfers = const [],
    this.myUid = '',
    this.displayNameOf,
  });

  final String cycleLabel;
  final int totalSpentPaise;

  /// Null while the room is still loading or if the user isn't a member.
  final MemberBalance? myBalance;

  /// The shortest set of payments that clears the month.
  final List<SettlementTransfer> transfers;

  final String myUid;

  /// Resolves a uid to a name; falls back to the uid when absent.
  final String Function(String uid)? displayNameOf;

  String _nameOf(String uid) => displayNameOf?.call(uid) ?? uid;

  @override
  Widget build(BuildContext context) {
    final int net = myBalance?.netPaise ?? 0;
    final bool settled = net == 0;
    final Color accent = settled
        ? AppColors.lightTextSecondary
        : (net > 0 ? AppColors.positiveAmount : AppColors.negativeAmount);

    final String headline = settled
        ? 'You\'re all square'
        : (net > 0 ? 'To Receive' : 'To Pay');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_outlined,
                          size: 13,
                          color: AppColors.lightTextSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          cycleLabel,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Spent ${CurrencyFormatter.format(Money.toRupees(totalSpentPaise))}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    headline,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.lightTextSecondary,
                    ),
                  ),
                  Text(
                    settled
                        ? '—'
                        : CurrencyFormatter.format(Money.toRupees(net.abs())),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (transfers.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: AppColors.lightBorder),
            ),
            ...transfers.map(
              (transfer) => SettleUpLine(
                transfer: transfer,
                fromName: _nameOf(transfer.fromUid),
                toName: _nameOf(transfer.toUid),
                myUid: myUid,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A single "X pays Y ₹Z" row, worded from the reader's point of view.
class SettleUpLine extends StatelessWidget {
  const SettleUpLine({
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
    final bool involvesMe = iPay || iReceive;

    final Color accent = iPay
        ? AppColors.negativeAmount
        : (iReceive ? AppColors.positiveAmount : AppColors.lightTextSecondary);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            iPay ? Icons.arrow_outward : Icons.south_west,
            size: 13,
            color: accent,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: RichText(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                style: TextStyle(
                  fontSize: 12.5,
                  fontFamily: 'Outfit',
                  color: involvesMe
                      ? AppColors.lightTextPrimary
                      : AppColors.lightTextSecondary,
                ),
                children: [
                  TextSpan(
                    text: iPay ? 'You' : fromName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const TextSpan(text: ' pays '),
                  TextSpan(
                    text: iReceive ? 'you' : toName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            CurrencyFormatter.format(Money.toRupees(transfer.amountPaise)),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
