import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../membership/presentation/widgets/member_avatar.dart';
import '../../../shared/domain/models/member_balance.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/entry_filter.dart';
import '../../domain/services/month_report.dart';
import 'history_style.dart';

class MonthMembers extends StatelessWidget {
  const MonthMembers({
    super.key,
    required this.report,
    required this.myUid,
    required this.onView,
  });
  final MonthReport report;
  final String myUid;
  final ValueChanged<EntryFilter> onView;

  @override
  Widget build(BuildContext context) {
    final ledger = report.ledger;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text(netNote, style: roomCaption),
        if (report.hasBookingDifferences)
          const Text(bookingNote, style: roomCaption),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: SettlementBadge(status: ledger.status),
        ),
        const SizedBox(height: 12),
        for (final member in report.balances)
          if (member.uid == myUid) _member(member),
        for (final member in report.balances)
          if (member.uid != myUid) _member(member),
      ],
    );
  }

  Widget _member(MemberBalance balance) {
    final uid = balance.uid;
    final profile = report.profiles[uid];
    final paid = report.paidCounts[uid] ?? 0;
    final shared = report.shareCounts[uid] ?? 0;
    void showPaid() => onView(EntryFilter(payerUid: uid));
    void showShares() => onView(EntryFilter(participantUid: uid));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HistoryPanel(
        onTap: paid > 0
            ? showPaid
            : shared > 0
            ? showShares
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (profile != null) ...[
                  MemberAvatar(member: profile, size: 34),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    '${balance.displayName}${uid == myUid ? ' (you)' : ''}',
                    style: roomHeading,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.lightTextSecondary,
                ),
              ],
            ),
            const SizedBox(height: 14),
            BalanceStrip(
              balance: balance,
              remaining: report.ledger.remainingFor(uid),
            ),
            PaymentBreakdown(ledger: report.ledger, uid: uid),
            const Divider(height: 20, color: AppColors.lightBorder),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: paid > 0 ? showPaid : null,
                  child: Text('Paid ($paid)'),
                ),
                TextButton(
                  onPressed: shared > 0 ? showShares : null,
                  child: Text('In split ($shared)'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
