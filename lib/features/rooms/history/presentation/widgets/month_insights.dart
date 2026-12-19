import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../expenses/presentation/screens/room_expense_detail_screen.dart';
import '../../../shared/domain/cycle_id.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/services/entry_filter.dart';
import '../../domain/services/month_report.dart';
import 'history_style.dart';

class MonthInsightsView extends StatelessWidget {
  const MonthInsightsView({
    super.key,
    required this.report,
    required this.previousTotal,
    required this.onView,
  });
  final MonthReport report;
  final int? previousTotal;
  final ValueChanged<EntryFilter> onView;

  @override
  Widget build(BuildContext context) {
    final data = report.insights;
    final id = report.summary.cycleId;
    final days = CycleId.daysInMonth(id);
    final date = CycleId.range(id).start;
    final day = data.highestDay.key;
    final previous = previousTotal;
    final largest = data.highestEntry;
    final paid = data.contributors;
    final maxWeek = data.weeklyTotals.reduce(math.max);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        HistoryPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Spending summary', style: roomHeading),
              const SizedBox(height: 10),
              _metric('Average per entry', roomMoney(data.averagePaise)),
              _metric(
                'Highest expense',
                roomMoney(largest.totalPaise),
                detail: largest.title,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RoomExpenseDetailScreen(
                      expense: largest.expense,
                      members: report.members,
                    ),
                  ),
                ),
              ),
              _metric(
                'Highest spending day',
                roomMoney(data.highestDay.value),
                detail: DateFormat(
                  'EEE, d MMM',
                ).format(DateTime(date.year, date.month, day)),
                onTap: () => onView(EntryFilter(firstDay: day, lastDay: day)),
              ),
              if (paid.isNotEmpty)
                _metric(
                  'Top contributor',
                  roomMoney(paid.first.paidPaise),
                  detail: paid.first.displayName,
                  onTap: () => onView(EntryFilter(payerUid: paid.first.uid)),
                ),
              const Divider(color: AppColors.lightBorder),
              _metric(
                CycleId.label(CycleId.previous(id)),
                previous == null ? 'No entries' : roomMoney(previous),
              ),
              if (previous != null && previous > 0)
                Text(_comparison(previous), style: roomCaption),
            ],
          ),
        ),
        const SizedBox(height: 14),
        HistoryPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Who paid', style: roomHeading),
              const SizedBox(height: 4),
              for (final person in paid)
                _bar(
                  person.displayName,
                  person.paidPaise,
                  paid.first.paidPaise,
                  AppColors.brandBlue,
                  () => onView(EntryFilter(payerUid: person.uid)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        HistoryPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Weekly spending', style: roomHeading),
              const SizedBox(height: 4),
              for (var i = 0; i < data.weeklyTotals.length; i++)
                _bar(
                  '${1 + i * 7}–${math.min(days, 7 + i * 7)} ${DateFormat.MMM().format(date)}',
                  data.weeklyTotals[i],
                  maxWeek,
                  const Color(0xff008c76),
                  () => onView(
                    EntryFilter(
                      firstDay: 1 + i * 7,
                      lastDay: math.min(days, 7 + i * 7),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _comparison(int previous) {
    final delta = report.summary.totalPaise - previous;
    if (delta == 0) return 'Same spending as the previous month.';
    final percent = (delta.abs() * 100 / previous).toStringAsFixed(1);
    return '$percent% ${delta > 0 ? 'more' : 'less'} than the previous month (${roomMoney(delta.abs())}).';
  }

  Widget _metric(
    String label,
    String value, {
    String? detail,
    VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                if (detail != null)
                  Text(
                    detail,
                    style: roomCaption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: FittedBox(
              alignment: Alignment.centerRight,
              fit: BoxFit.scaleDown,
              child: Text(value, style: roomHeading.copyWith(fontSize: 14)),
            ),
          ),
          if (onTap != null)
            const Icon(
              Icons.chevron_right,
              size: 17,
              color: AppColors.lightTextSecondary,
            ),
        ],
      ),
    ),
  );

  Widget _bar(
    String label,
    int amount,
    int max,
    Color color,
    VoidCallback onTap,
  ) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    roomMoney(amount),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: max > 0 ? amount / max : 0,
            minHeight: 8,
            borderRadius: AppRadii.badge,
            color: color,
            backgroundColor: AppColors.lightSurfaceVariant,
          ),
        ],
      ),
    ),
  );
}
