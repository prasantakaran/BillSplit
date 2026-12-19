import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../shared/widgets/dashboard_message.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../shared/presentation/room_style.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/services/expense_search.dart';
import '../screens/room_expense_detail_screen.dart';
import 'room_expense_card.dart';

class RoomExpensesTab extends StatefulWidget {
  const RoomExpensesTab({
    super.key,
    required this.expenses,
    required this.members,
    required this.nameOf,
    required this.onEdit,
    required this.onDelete,
  });

  final List<RoomExpense> expenses;
  final List<RoomMember> members;
  final String Function(String) nameOf;
  final ValueChanged<RoomExpense> onEdit;
  final ValueChanged<RoomExpense> onDelete;

  @override
  State<RoomExpensesTab> createState() => _RoomExpensesTabState();
}

class _RoomExpensesTabState extends State<RoomExpensesTab> {
  static final DateFormat _searchDayFormat = DateFormat('EEEE, d MMM yyyy');
  static final DateFormat _chipDateFormat = DateFormat('d MMM yyyy');

  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _query = ValueNotifier<String>('');
  final ValueNotifier<DateTimeRange?> _range = ValueNotifier<DateTimeRange?>(
    null,
  );

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      _query.value = _searchController.text.trim();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _query.dispose();
    _range.dispose();
    super.dispose();
  }

  /// How many people an expense is split between, phrased for the card.
  String _shareLabel(RoomExpense expense, int activeCount) {
    if (expense.isItemised) {
      final int count = expense.items.length;
      return count == 1 ? '1 item' : '$count items';
    }
    final int count = expense.participantUids.isNotEmpty
        ? expense.participantUids.length
        : activeCount;
    return count == 1 ? 'One person' : 'Split $count ways';
  }

  Future<void> _pickRange() async {
    final DateTime now = DateTime.now();
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _range.value,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AppColors.brandNavy,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      _range.value = picked;
    }
  }

  void _clearRange() => _range.value = null;

  @override
  Widget build(BuildContext context) {
    final activeCount = widget.members.where((m) => m.isActive).length;
    if (widget.expenses.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: DashboardMessage(
          icon: Icons.receipt_long_outlined,
          title: 'Nothing added this month',
          subtitle: 'Tap Add Expense when someone buys groceries for the room.',
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: ValueListenableBuilder<String>(
            valueListenable: _query,
            builder: (context, query, _) => Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search by day, e.g. "Wednesday" or "9 Mar"',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: _searchController.clear,
                            ),
                      filled: true,
                      fillColor: AppColors.lightSurface,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 0,
                        horizontal: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: AppRadii.control,
                        borderSide: const BorderSide(
                          color: AppColors.lightBorder,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<DateTimeRange?>(
                  valueListenable: _range,
                  builder: (context, range, _) => IconButton.filledTonal(
                    tooltip: 'Filter by date range',
                    onPressed: _pickRange,
                    icon: Icon(
                      Icons.date_range_outlined,
                      color: range == null
                          ? AppColors.lightTextSecondary
                          : AppColors.brandBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge([_query, _range]),
            builder: (context, _) {
              final String query = _query.value;
              final DateTimeRange? range = _range.value;
              final filtered = ExpenseSearch(
                query: query,
                start: range?.start,
                end: range?.end,
              ).filter(widget.expenses, _searchDayFormat.format);
              final rangeTotalPaise = range == null
                  ? 0
                  : filtered.fold<int>(
                      0,
                      (sum, expense) => sum + expense.totalPaise,
                    );

              return Column(
                children: [
                  if (range != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: InputChip(
                              label: Text(
                                '${_chipDateFormat.format(range.start)}'
                                ' – ${_chipDateFormat.format(range.end)}',
                              ),
                              avatar: const Icon(Icons.date_range, size: 18),
                              onDeleted: _clearRange,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            filtered.isEmpty
                                ? 'No expenses'
                                : '${filtered.length} · '
                                      '${roomMoney(rangeTotalPaise)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: DashboardMessage(
                              icon: Icons.search_off,
                              title: 'No matching expenses',
                              subtitle: query.isNotEmpty || range != null
                                  ? 'Try a different day or date range.'
                                  : 'Tap Add Expense when someone buys'
                                        ' groceries for the room.',
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final RoomExpense expense = filtered[index];
                              return RoomExpenseCard(
                                expense: expense,
                                payerName: widget.nameOf(expense.payerUid),
                                shareLabel: _shareLabel(expense, activeCount),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RoomExpenseDetailScreen(
                                      expense: expense,
                                      members: widget.members,
                                      onEdit: () => widget.onEdit(expense),
                                    ),
                                  ),
                                ),
                                onEdit: () => widget.onEdit(expense),
                                onDelete: () => widget.onDelete(expense),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
