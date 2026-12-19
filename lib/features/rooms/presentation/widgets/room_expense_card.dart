import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/money.dart';

/// What the overflow menu can do to an entry.
enum _ExpenseAction { edit, delete }

/// One entry in a room's month, headed by the day it happened.
///
/// The day is the headline because that is how the group refers to entries
/// ("Wednesday - 9:33 pm"), and it is the only label guaranteed to exist —
/// item names are optional. Items live behind a tap on [onTap], not here.
///
/// The date is split between a calendar medallion and the weekday beside it:
/// the medallion places the entry in the month while scrolling, the weekday
/// is what someone says out loud. The amount stays the largest thing on the
/// right, since a list of these is read to answer "what did we spend?".
class RoomExpenseCard extends StatelessWidget {
  const RoomExpenseCard({
    super.key,
    required this.expense,
    required this.payerName,
    required this.shareLabel,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final RoomExpense expense;
  final String payerName;

  /// e.g. "3 items" or "Split 2 ways".
  final String shareLabel;

  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  static final DateFormat _weekdayFormat = DateFormat('EEEE');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  @override
  Widget build(BuildContext context) {
    final bool hasActions = onEdit != null || onDelete != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadii.panel,
        boxShadow: const [
          // A single soft shadow rather than a heavy border: it lifts the row
          // off the page without drawing a box around every entry.
          BoxShadow(
            color: Color(0x0D011B44),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.fromLTRB(14, 14, hasActions ? 4 : 16, 14),
            decoration: BoxDecoration(
              borderRadius: AppRadii.panel,
              border: Border.all(color: AppColors.lightBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DateMedallion(spentAt: expense.spentAt),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              _weekdayFormat.format(expense.spentAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                                letterSpacing: -0.1,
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
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.3,
                              color: AppColors.brandNavy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      // Directly under the day, because who is owed for the
                      // entry is read far more often than what time it was.
                      Text(
                        '$payerName paid',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // The split shortens itself before the row can
                          // overflow, so the time keeps its place on the
                          // right of every entry in the list.
                          Flexible(
                            child: _MetaChip(
                              icon: expense.isItemised
                                  ? Icons.receipt_long_outlined
                                  : Icons.groups_outlined,
                              label: shareLabel,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _timeFormat.format(expense.spentAt),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (hasActions)
                  _ActionsMenu(onEdit: onEdit, onDelete: onDelete)
                else
                  const Padding(
                    padding: EdgeInsets.only(left: 8, top: 2),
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
      ),
    );
  }
}

/// The day of the month with its month beneath, as a calendar tile.
///
/// Gives the eye a fixed left edge to run down, so a month of entries can be
/// scanned by date without reading any of the words.
class _DateMedallion extends StatelessWidget {
  const _DateMedallion({required this.spentAt});

  final DateTime spentAt;

  static final DateFormat _dayNumberFormat = DateFormat('d');
  static final DateFormat _monthFormat = DateFormat('MMM');

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.brandBlue.withValues(alpha: 0.06),
        borderRadius: AppRadii.control,
        border: Border.all(color: AppColors.brandBlue.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _dayNumberFormat.format(spentAt),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1,
              letterSpacing: -0.4,
              color: AppColors.brandNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _monthFormat.format(spentAt).toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1,
              letterSpacing: 0.6,
              color: AppColors.brandBlue,
            ),
          ),
        ],
      ),
    );
  }
}

/// How the entry is split — "3 items" or "Split 2 ways".
class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.brandTeal.withValues(alpha: 0.12),
        borderRadius: AppRadii.badge,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.brandNavy),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.brandNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Edit and delete, folded into one overflow button.
///
/// Two icons sitting permanently beside every amount crowded the row and put
/// an irreversible delete one stray tap away; behind a menu the card stays
/// quiet and the destructive choice has to be chosen by name.
class _ActionsMenu extends StatelessWidget {
  const _ActionsMenu({required this.onEdit, required this.onDelete});

  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_ExpenseAction>(
      tooltip: 'More actions',
      position: PopupMenuPosition.under,
      color: AppColors.lightSurface,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.control,
        side: const BorderSide(color: AppColors.lightBorder),
      ),
      icon: const Icon(
        Icons.more_vert,
        size: 20,
        color: AppColors.lightTextSecondary,
      ),
      onSelected: (action) {
        switch (action) {
          case _ExpenseAction.edit:
            onEdit?.call();
          case _ExpenseAction.delete:
            onDelete?.call();
        }
      },
      itemBuilder: (context) => [
        if (onEdit != null)
          const PopupMenuItem<_ExpenseAction>(
            value: _ExpenseAction.edit,
            height: 44,
            child: _MenuRow(
              icon: Icons.edit_outlined,
              label: 'Edit expense',
              color: AppColors.lightTextPrimary,
            ),
          ),
        if (onDelete != null)
          const PopupMenuItem<_ExpenseAction>(
            value: _ExpenseAction.delete,
            height: 44,
            child: _MenuRow(
              icon: Icons.delete_outline,
              label: 'Delete',
              color: AppColors.negativeAmount,
            ),
          ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
