import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../expenses/presentation/screens/room_expense_detail_screen.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/month_report.dart';
import 'history_style.dart';

class MonthEntryCard extends StatelessWidget {
  const MonthEntryCard({
    super.key,
    required this.entry,
    required this.report,
    required this.myUid,
    required this.participantUid,
    required this.showDate,
  });
  final ReportEntry entry;
  final MonthReport report;
  final String myUid;
  final String? participantUid;
  final bool showDate;

  static final _clock = DateFormat('h:mm a');
  static final _dateTime = DateFormat('d MMM, h:mm a');

  @override
  Widget build(BuildContext context) {
    final expense = entry.expense;
    final count = expense.items.length;
    final payer = expense.payerUid == myUid
        ? 'You'
        : report.nameOf(expense.payerUid);
    final attribution = expense.createdByUid == expense.payerUid
        ? '$payer paid and added this'
        : '$payer paid · Added by ${expense.createdByUid == myUid ? 'you' : report.nameOf(expense.createdByUid)}';
    final uid = participantUid ?? myUid;
    final share = entry.shares[uid];
    final who = shareLabel(report, uid, myUid);
    return HistoryPanel(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RoomExpenseDetailScreen(
            expense: expense,
            members: report.members,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: roomHeading.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: Text(roomMoney(entry.totalPaise), style: roomHeading),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppColors.lightTextSecondary,
                size: 19,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            attribution,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                '${(showDate ? _dateTime : _clock).format(expense.spentAt)} · ${count > 0 ? (count == 1 ? '1 item' : '$count items') : memberCount(entry.shares.length)}',
                style: roomCaption,
              ),
              Text(
                share == null ? 'Not in split' : '$who ${roomMoney(share)}',
                style: roomCaption.copyWith(
                  color: AppColors.brandBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
