import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/money.dart';

/// One entry in a room's month, headed by the day it happened.
///
/// The day is the headline because that is how the group refers to entries
/// ("Wednesday - 9:33 pm"), and it is the only label guaranteed to exist —
/// item names are optional. Items live behind a tap on [onTap], not here.
class RoomExpenseCard extends StatelessWidget {
  const RoomExpenseCard({
    super.key,
    required this.expense,
    required this.payerName,
    required this.shareLabel,
    this.onTap,
    this.onDelete,
  });

  final RoomExpense expense;
  final String payerName;

  /// e.g. "3 items" or "Split 2 ways".
  final String shareLabel;

  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  static final DateFormat _dayFormat = DateFormat('EEEE, d MMM');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lightSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lightBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _dayFormat.format(expense.spentAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.lightTextPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          CurrencyFormatter.format(
                            Money.toRupees(expense.totalPaise),
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandNavy,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_timeFormat.format(expense.spentAt)}'
                      ' · $payerName paid · $shareLabel',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete',
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppColors.lightTextSecondary,
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(right: 8, top: 8),
                  child: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
