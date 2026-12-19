import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/models/room_member.dart';
import '../../domain/money.dart';
import '../../domain/services/expense_shares.dart';

/// The full breakdown of one expense: every item, what it cost, and what
/// each person ends up owing for it.
///
/// [RoomExpenseCard] only shows the headline (day, total, payer) because
/// item names are optional and can be long; this screen is where the detail
/// lives once someone taps in.
class RoomExpenseDetailScreen extends StatelessWidget {
  const RoomExpenseDetailScreen({
    super.key,
    required this.expense,
    required this.members,
    this.onEdit,
  });

  final RoomExpense expense;
  final List<RoomMember> members;

  /// Opens the editor for this expense, for fixing a wrong price, payer or
  /// day. Omitted where the entry is shown read-only, such as in the
  /// month-by-month history.
  final VoidCallback? onEdit;

  static final DateFormat _dayFormat = DateFormat('EEEE, d MMM yyyy');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  String _nameOf(String uid) {
    for (final RoomMember member in members) {
      if (member.uid == uid) {
        return member.displayName;
      }
    }
    return 'Former member';
  }

  @override
  Widget build(BuildContext context) {
    final List<String> activeUids = members
        .where((m) => m.isActive)
        .map((m) => m.uid)
        .toList();

    final Map<String, int> shares = ExpenseShareCalculator.calculate(
      expense: expense,
      activeUids: activeUids,
    );
    final List<MapEntry<String, int>> sortedShares = shares.entries.toList()
      ..sort((a, b) {
        final int byAmount = b.value.compareTo(a.value);
        return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
      });

    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppBar(
        title: const Text('Expense details'),
        centerTitle: true,
        backgroundColor: AppColors.brandNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (onEdit != null)
            IconButton(
              tooltip: 'Edit expense',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                // This screen holds the expense as it was when it opened, so
                // leaving first avoids dropping the reader back onto figures
                // they have just changed.
                Navigator.of(context).pop();
                onEdit!();
              },
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _SummaryCard(
              expense: expense,
              payerName: _nameOf(expense.payerUid),
              dayFormat: _dayFormat,
              timeFormat: _timeFormat,
            ),
            const SizedBox(height: 20),
            if (expense.isItemised) ...[
              const _SectionTitle('Items'),
              const SizedBox(height: 10),
              _ItemsCard(expense: expense, nameOf: _nameOf),
              const SizedBox(height: 20),
            ] else if (expense.description.trim().isNotEmpty) ...[
              const _SectionTitle('Description'),
              const SizedBox(height: 10),
              _DescriptionCard(description: expense.description),
              const SizedBox(height: 20),
            ],
            const _SectionTitle('Each person to pay'),
            const SizedBox(height: 10),
            _SharesCard(shares: sortedShares, nameOf: _nameOf),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.expense,
    required this.payerName,
    required this.dayFormat,
    required this.timeFormat,
  });

  final RoomExpense expense;
  final String payerName;
  final DateFormat dayFormat;
  final DateFormat timeFormat;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dayFormat.format(expense.spentAt),
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            timeFormat.format(expense.spentAt),
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.lightBorder),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text(
                'Total',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.lightTextSecondary,
                ),
              ),
              const Spacer(),
              Text(
                CurrencyFormatter.format(Money.toRupees(expense.totalPaise)),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandNavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text(
                'Paid by',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.lightTextSecondary,
                ),
              ),
              const Spacer(),
              Text(
                payerName,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.expense, required this.nameOf});

  final RoomExpense expense;
  final String Function(String uid) nameOf;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        children: [
          for (int i = 0; i < expense.items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.lightBorder),
            _ItemRow(item: expense.items[i], nameOf: nameOf),
          ],
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.nameOf});

  final RoomExpenseItem item;
  final String Function(String uid) nameOf;

  @override
  Widget build(BuildContext context) {
    final String sharedBy = item.participantUids.isEmpty
        ? 'Everyone'
        : item.participantUids.map(nameOf).join(', ');

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.name.trim().isEmpty ? 'Item' : item.name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                CurrencyFormatter.format(Money.toRupees(item.amountPaise)),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Shared by $sharedBy',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Text(
        description,
        style: const TextStyle(fontSize: 14, color: AppColors.lightTextPrimary),
      ),
    );
  }
}

class _SharesCard extends StatelessWidget {
  const _SharesCard({required this.shares, required this.nameOf});

  final List<MapEntry<String, int>> shares;
  final String Function(String uid) nameOf;

  @override
  Widget build(BuildContext context) {
    if (shares.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.lightSurface,
          borderRadius: AppRadii.panel,
          border: Border.all(color: AppColors.lightBorder),
        ),
        child: const Text(
          'Nobody is sharing this expense yet.',
          style: TextStyle(fontSize: 13.5, color: AppColors.lightTextSecondary),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        children: [
          for (int i = 0; i < shares.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.lightBorder),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      nameOf(shares[i].key),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(Money.toRupees(shares[i].value)),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandNavy,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.lightTextPrimary,
      ),
    );
  }
}
