import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/exceptions/data_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../home/presentation/widgets/dashboard_message.dart';
import '../../domain/models/member_balance.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/models/room_member.dart';
import '../../domain/models/settlement_transfer.dart';
import '../../domain/money.dart';
import '../../domain/repositories/room_cycles_repository.dart';
import '../../domain/repositories/room_expenses_repository.dart';
import '../../domain/repositories/rooms_repository.dart';
import '../providers/room_board_state.dart';
import '../providers/room_expense_draft.dart';
import '../widgets/cycle_header_card.dart';
import '../widgets/member_balance_card.dart';
import '../widgets/room_expense_card.dart';
import '../widgets/transfer_card.dart';
import 'add_room_expense_screen.dart';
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
    return ChangeNotifierProvider<RoomBoardState>(
      create: (_) => RoomBoardState(
        roomsRepository: context.read<RoomsRepository?>()!,
        expensesRepository: context.read<RoomExpensesRepository?>()!,
        cyclesRepository: context.read<RoomCyclesRepository?>()!,
        roomId: roomId,
      ),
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
        builder: (_) => AddRoomExpenseScreen(members: members),
      ),
    );
  }

  Future<void> _deleteExpense(
    BuildContext context,
    RoomBoardState board,
    RoomExpense expense,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.lightBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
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
        expenseId: expense.id,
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
              Tab(text: 'Balances'),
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
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: CycleHeaderCard(
                        cycleLabel: board.cycleLabel,
                        totalSpentPaise: board.result.totalSpentPaise,
                        myBalance: board.result.balanceOf(myUid),
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _ExpensesTab(
                            board: board,
                            onDelete: (expense) =>
                                _deleteExpense(context, board, expense),
                          ),
                          _BalancesTab(board: board, myUid: myUid),
                        ],
                      ),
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

class _ExpensesTab extends StatelessWidget {
  const _ExpensesTab({required this.board, required this.onDelete});

  final RoomBoardState board;
  final ValueChanged<RoomExpense> onDelete;

  /// How many people an expense is split between, phrased for the card.
  String _shareLabel(RoomExpense expense) {
    if (expense.isItemised) {
      final int count = expense.items.length;
      return count == 1 ? '1 item' : '$count items';
    }
    final int count = expense.participantUids.isNotEmpty
        ? expense.participantUids.length
        : board.activeMembers.length;
    return count == 1 ? 'One person' : 'Split $count ways';
  }

  @override
  Widget build(BuildContext context) {
    if (board.expenses.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: DashboardMessage(
          icon: Icons.receipt_long_outlined,
          title: 'Nothing added this month',
          subtitle:
              'Tap Add Expense when someone buys groceries for the room.',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: board.expenses.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final RoomExpense expense = board.expenses[index];
        return RoomExpenseCard(
          expense: expense,
          payerName: board.displayNameOf(expense.payerUid),
          shareLabel: _shareLabel(expense),
          onDelete: () => onDelete(expense),
        );
      },
    );
  }
}

class _BalancesTab extends StatelessWidget {
  const _BalancesTab({required this.board, required this.myUid});

  final RoomBoardState board;
  final String myUid;

  @override
  Widget build(BuildContext context) {
    final List<MemberBalance> balances = board.result.balances;
    final List<SettlementTransfer> transfers = board.result.transfers;

    if (balances.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: DashboardMessage(
          icon: Icons.balance_outlined,
          title: 'No balances yet',
          subtitle: 'Add an expense and everyone\'s share appears here.',
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (transfers.isNotEmpty) ...[
          const _SectionTitle('Settle up'),
          const SizedBox(height: 10),
          ...transfers.map(
            (transfer) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TransferCard(
                transfer: transfer,
                fromName: board.displayNameOf(transfer.fromUid),
                toName: board.displayNameOf(transfer.toUid),
                myUid: myUid,
              ),
            ),
          ),
          const SizedBox(height: 14),
        ] else ...[
          const _AllSquare(),
          const SizedBox(height: 14),
        ],
        const _SectionTitle('Everyone'),
        const SizedBox(height: 10),
        ...balances.map(
          (balance) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MemberBalanceCard(
              balance: balance,
              isMe: balance.uid == myUid,
            ),
          ),
        ),
      ],
    );
  }
}

class _AllSquare extends StatelessWidget {
  const _AllSquare();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.positiveAmount.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.check_circle_outline,
            color: AppColors.positiveAmount,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Everyone is square this month.',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.lightTextPrimary,
              ),
            ),
          ),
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
