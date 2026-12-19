import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/exceptions/data_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../home/presentation/widgets/dashboard_message.dart';
import '../../domain/models/member_balance.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/models/room_member.dart';
import '../../domain/money.dart';
import '../../domain/repositories/room_cycles_repository.dart';
import '../../domain/repositories/room_expenses_repository.dart';
import '../../domain/repositories/rooms_repository.dart';
import '../../domain/services/room_settlement_calculator.dart';
import '../providers/room_board_state.dart';
import '../providers/room_expense_draft.dart';
import '../providers/room_history_state.dart';
import '../widgets/cycle_header_card.dart';
import '../widgets/room_expense_card.dart';
import '../widgets/room_history_tab.dart';
import 'add_room_expense_screen.dart';
import 'room_expense_detail_screen.dart';
import 'room_settings_screen.dart';

/// The hub for one room: this month's expenses and where everyone stands.
class RoomDetailScreen extends StatelessWidget {
  const RoomDetailScreen({
    super.key,
    required this.roomId,
    required this.roomName,
  });

  final String roomId;
  final String roomName;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      key: ValueKey(roomId),
      providers: [
        ChangeNotifierProvider<RoomBoardState>(
          create: (context) => RoomBoardState(
            roomsRepository: context.read<RoomsRepository?>()!,
            expensesRepository: context.read<RoomExpensesRepository?>()!,
            cyclesRepository: context.read<RoomCyclesRepository?>()!,
            roomId: roomId,
          ),
        ),
        // Lazy until History is opened. Keep the subscription alive across
        // tab switches and while the user is reading the month route.
        ChangeNotifierProvider<RoomHistoryState>(
          create: (context) => RoomHistoryState.forBoard(
            context.read<RoomExpensesRepository?>()!.watchAllExpenses(roomId),
            context.read<RoomBoardState>(),
            context.read<RoomCyclesRepository?>()!,
          ),
        ),
      ],
      child: _RoomDetailView(roomId: roomId, roomName: roomName),
    );
  }
}

class _RoomDetailView extends StatelessWidget {
  const _RoomDetailView({required this.roomId, required this.roomName});

  final String roomId;
  final String roomName;

  static final DateFormat _deleteDayFormat = DateFormat('EEEE, d MMM');

  Future<void> _addExpense(BuildContext context, RoomBoardState board) async {
    final String? uid = context.read<AppUser?>()?.uid;
    if (uid == null) {
      return;
    }
    final List<RoomMember> members = board.activeMembers;
    if (members.isEmpty) {
      AppSnackbar.showError(context, 'This room has no active members yet.');
      return;
    }

    context.read<RoomExpenseDraft>().startNewExpense(
      roomId: roomId,
      cycleId: board.cycleId,
      memberUids: members.map((m) => m.uid).toList(),
      payerUid: uid,
    );

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddRoomExpenseScreen(
          members: members,
          previousBalances: board.result.balances,
        ),
      ),
    );
  }

  /// Reopens a saved entry in the same editor it was written in, for when
  /// someone typed the wrong price, picked the wrong payer or the wrong day.
  Future<void> _editExpense(
    BuildContext context,
    RoomBoardState board,
    RoomExpense expense,
  ) async {
    final List<RoomMember> members = board.activeMembers;
    if (members.isEmpty) {
      AppSnackbar.showError(context, 'This room has no active members yet.');
      return;
    }

    context.read<RoomExpenseDraft>().startEditing(
      roomId: roomId,
      memberUids: members.map((m) => m.uid).toList(),
      expense: expense,
    );

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddRoomExpenseScreen(
          members: members,
          previousBalances: _balancesWithout(board, expense),
        ),
      ),
    );
  }

  /// Where everyone would stand if this expense did not exist.
  ///
  /// The editor's projections add the draft on top of what it is given, and
  /// the entry being corrected is already inside the room's balances — so
  /// passing them unchanged would count its old figures twice.
  static List<MemberBalance> _balancesWithout(
    RoomBoardState board,
    RoomExpense expense,
  ) {
    return RoomSettlementCalculator.calculate(
      members: board.members,
      expenses: board.expenses.where((e) => e.id != expense.id).toList(),
      payments: board.payments,
      openingBalancesPaise: board.cycle?.openingBalancesPaise ?? const {},
    ).balances;
  }

  Future<void> _deleteExpense(BuildContext context, RoomExpense expense) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.lightBackground,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.panel),
            title: const Text(
              'Delete this expense?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextPrimary,
              ),
            ),
            content: Text(
              // Item names are optional, so identify the entry by its day
              // and amount the way the list does.
              '${_deleteDayFormat.format(expense.spentAt)}'
              ' · ${CurrencyFormatter.format(Money.toRupees(expense.totalPaise))}'
              ' will be removed and everyone\'s balance recalculated.',
              style: const TextStyle(color: AppColors.lightTextSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.lightTextSecondary),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.negativeAmount,
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed || !context.mounted) {
      return;
    }

    try {
      await context.read<RoomExpensesRepository?>()!.deleteExpense(
        roomId: roomId,
        expense: expense,
      );
    } on DataException catch (e) {
      if (!context.mounted) {
        return;
      }
      AppSnackbar.showError(context, 'Could not delete: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoomBoardState board = context.watch<RoomBoardState>();
    final String myUid = context.watch<AppUser?>()?.uid ?? '';

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.lightBackground,
        appBar: AppBar(
          title: Text(board.room?.name ?? roomName),
          centerTitle: true,
          backgroundColor: AppColors.brandNavy,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'Room settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RoomSettingsScreen(roomId: roomId),
                ),
              ),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: AppColors.brandTeal,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Expenses'),
              Tab(text: 'History'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'roomAddExpenseFab',
          onPressed: () => _addExpense(context, board),
          backgroundColor: AppColors.brandBlue,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('Add Expense'),
        ),
        body: SafeArea(
          child: board.isLoading
              ? const Center(child: CircularProgressIndicator())
              : board.error != null
              ? _ErrorBody(message: board.error!)
              : TabBarView(
                  children: [
                    Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: CycleHeaderCard(
                            cycleLabel: board.cycleLabel,
                            ledger: board.ledger,
                            myUid: myUid,
                            nameOf: board.displayNameOf,
                          ),
                        ),
                        Expanded(
                          child: _ExpensesTab(
                            board: board,
                            onEdit: (expense) =>
                                _editExpense(context, board, expense),
                            onDelete: (expense) =>
                                _deleteExpense(context, expense),
                          ),
                        ),
                      ],
                    ),
                    RoomHistoryTab(
                      currentId: board.cycleId,
                      roomName: board.room?.name ?? roomName,
                      myUid: myUid,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Could not load this room.\n$message',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.lightTextSecondary),
        ),
      ),
    );
  }
}

class _ExpensesTab extends StatefulWidget {
  const _ExpensesTab({
    required this.board,
    required this.onEdit,
    required this.onDelete,
  });

  final RoomBoardState board;
  final ValueChanged<RoomExpense> onEdit;
  final ValueChanged<RoomExpense> onDelete;

  @override
  State<_ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<_ExpensesTab> {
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
      _query.value = _searchController.text.trim().toLowerCase();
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
  String _shareLabel(RoomExpense expense) {
    if (expense.isItemised) {
      final int count = expense.items.length;
      return count == 1 ? '1 item' : '$count items';
    }
    final int count = expense.participantUids.isNotEmpty
        ? expense.participantUids.length
        : widget.board.activeMembers.length;
    return count == 1 ? 'One person' : 'Split $count ways';
  }

  bool _matchesQuery(RoomExpense expense, String query) {
    return query.isEmpty ||
        _searchDayFormat.format(expense.spentAt).toLowerCase().contains(query);
  }

  bool _matchesRange(RoomExpense expense, DateTimeRange? range) {
    if (range == null) {
      return true;
    }
    final DateTime day = DateUtils.dateOnly(expense.spentAt);
    return !day.isBefore(DateUtils.dateOnly(range.start)) &&
        !day.isAfter(DateUtils.dateOnly(range.end));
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
    final RoomBoardState board = widget.board;

    if (board.expenses.isEmpty) {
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
              final List<RoomExpense> filtered = board.expenses
                  .where(
                    (expense) =>
                        _matchesQuery(expense, query) &&
                        _matchesRange(expense, range),
                  )
                  .toList();

              final int rangeTotalPaise = filtered.fold(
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
                                      '${CurrencyFormatter.format(Money.toRupees(rangeTotalPaise))}',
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
                                payerName: board.displayNameOf(
                                  expense.payerUid,
                                ),
                                shareLabel: _shareLabel(expense),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RoomExpenseDetailScreen(
                                      expense: expense,
                                      members: board.members,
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
