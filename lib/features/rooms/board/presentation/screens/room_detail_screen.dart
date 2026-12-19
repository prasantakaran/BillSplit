import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../../core/exceptions/data_exception.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../shared/widgets/app_snackbar.dart';
import '../../../../auth/domain/entities/app_user.dart';
import '../../../expenses/domain/models/room_expense.dart';
import '../../../expenses/presentation/providers/room_expense_draft.dart';
import '../../../expenses/presentation/screens/add_room_expense_screen.dart';
import '../../../expenses/presentation/widgets/room_expenses_tab.dart';
import '../../../history/presentation/widgets/room_history_tab.dart';
import '../../../membership/presentation/screens/room_settings_screen.dart';
import '../../../shared/presentation/room_style.dart';
import '../providers/room_board_state.dart';
import '../providers/room_scope.dart';
import '../widgets/cycle_header_card.dart';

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
    return RoomScope(
      roomId: roomId,
      child: _RoomDetailView(roomId: roomId, roomName: roomName),
    );
  }
}

class _RoomDetailView extends StatelessWidget {
  const _RoomDetailView({required this.roomId, required this.roomName});

  final String roomId;
  final String roomName;

  static final DateFormat _deleteDayFormat = DateFormat('EEEE, d MMM');

  Future<void> _openEditor(
    BuildContext context,
    RoomBoardState board, {
    RoomExpense? expense,
  }) async {
    final uid = context.read<AppUser?>()?.uid;
    if (uid == null) return;
    final members = board.activeMembers;
    if (members.isEmpty) {
      AppSnackbar.showError(context, 'This room has no active members yet.');
      return;
    }
    final memberUids = members.map((m) => m.uid).toList();
    final balances = board.ledger.balancesBeforeEdit(expense?.id);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider<RoomExpenseDraft>(
          create: (_) {
            final draft = RoomExpenseDraft();
            if (expense == null) {
              draft.startNewExpense(
                roomId: roomId,
                cycleId: board.cycleId,
                memberUids: memberUids,
                payerUid: uid,
              );
            } else {
              draft.startEditing(
                roomId: roomId,
                memberUids: memberUids,
                expense: expense,
              );
            }
            return draft;
          },
          child: AddRoomExpenseScreen(
            members: members,
            previousBalances: balances,
          ),
        ),
      ),
    );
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
              ' · ${roomMoney(expense.totalPaise)}'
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
      await context.read<RoomBoardState>().deleteExpense(expense);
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
          onPressed: () => _openEditor(context, board),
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
                          child: RoomExpensesTab(
                            expenses: board.expenses,
                            members: board.members,
                            nameOf: board.displayNameOf,
                            onEdit: (expense) =>
                                _openEditor(context, board, expense: expense),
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
