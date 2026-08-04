import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/member_balance.dart';
import '../../domain/models/room_member.dart';
import '../../domain/money.dart';
import '../../domain/services/monthly_history.dart';
import '../../domain/services/room_settlement_calculator.dart';
import 'cycle_header_card.dart';
import 'member_avatar.dart';

/// Everyone's share of one month, opened by tapping a month in History.
///
/// Deliberately scoped to that month alone — no carried-forward balance and
/// no settle-up payments — so it answers "what did this month cost each of
/// us", which is the question the month list poses.
class MonthDetailSheet extends StatelessWidget {
  const MonthDetailSheet({
    super.key,
    required this.summary,
    required this.members,
    required this.myUid,
  });

  final MonthSummary summary;
  final List<RoomMember> members;
  final String myUid;

  static Future<void> show(
    BuildContext context, {
    required MonthSummary summary,
    required List<RoomMember> members,
    required String myUid,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.lightBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MonthDetailSheet(
        summary: summary,
        members: members,
        myUid: myUid,
      ),
    );
  }

  String _nameOf(String uid) {
    for (final RoomMember member in members) {
      if (member.uid == uid) {
        return member.displayName;
      }
    }
    return 'Someone';
  }

  RoomMember? _memberOf(String uid) {
    for (final RoomMember member in members) {
      if (member.uid == uid) {
        return member;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final CycleSettlementResult result = RoomSettlementCalculator.calculate(
      members: members,
      expenses: summary.expenses,
      payments: const [],
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      builder: (context, scrollController) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.lightBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        summary.label,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lightTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${summary.entryCount} '
                        '${summary.entryCount == 1 ? 'entry' : 'entries'}',
                        style: const TextStyle(
                          fontSize: 12.5,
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
                    const Text(
                      'Total spent',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.format(
                        Money.toRupees(summary.totalPaise),
                      ),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandNavy,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              children: [
                if (result.transfers.isNotEmpty) ...[
                  const _SheetSection('Who pays whom'),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.lightBorder),
                    ),
                    child: Column(
                      children: [
                        for (final transfer in result.transfers)
                          SettleUpLine(
                            transfer: transfer,
                            fromName: _nameOf(transfer.fromUid),
                            toName: _nameOf(transfer.toUid),
                            myUid: myUid,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                const _SheetSection('Each person\'s share'),
                const SizedBox(height: 6),
                ...result.balances.map(
                  (balance) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PersonShareRow(
                      balance: balance,
                      member: _memberOf(balance.uid),
                      isMe: balance.uid == myUid,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetSection extends StatelessWidget {
  const _SheetSection(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.lightTextSecondary,
        letterSpacing: 0.2,
      ),
    );
  }
}

/// What one person paid this month versus what their share came to.
class _PersonShareRow extends StatelessWidget {
  const _PersonShareRow({
    required this.balance,
    required this.member,
    required this.isMe,
  });

  final MemberBalance balance;
  final RoomMember? member;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final int net = balance.netPaise;
    final Color accent = net == 0
        ? AppColors.lightTextSecondary
        : (net > 0 ? AppColors.positiveAmount : AppColors.negativeAmount);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (member != null) ...[
                MemberAvatar(member: member!, size: 34),
                const SizedBox(width: 11),
              ],
              Expanded(
                child: Text(
                  isMe ? '${balance.displayName} (you)' : balance.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    net == 0
                        ? 'Settled'
                        : (net > 0 ? 'To Receive' : 'To Pay'),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.lightTextSecondary,
                    ),
                  ),
                  Text(
                    net == 0
                        ? '—'
                        : CurrencyFormatter.format(
                            Money.toRupees(net.abs()),
                          ),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: 'Paid',
                  paise: balance.paidPaise,
                  color: AppColors.brandNavy,
                ),
              ),
              Container(
                width: 1,
                height: 26,
                color: AppColors.lightBorder,
              ),
              Expanded(
                child: _Stat(
                  label: 'Their share',
                  paise: balance.owedPaise,
                  color: AppColors.brandNavy,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.paise,
    required this.color,
  });

  final String label;
  final int paise;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          CurrencyFormatter.format(Money.toRupees(paise)),
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
