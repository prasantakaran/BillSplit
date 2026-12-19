import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../expenses/domain/repositories/room_expenses_repository.dart';
import '../../../history/presentation/providers/room_history_state.dart';
import '../../../membership/domain/repositories/rooms_repository.dart';
import '../../../settlements/domain/repositories/room_cycles_repository.dart';
import 'room_board_state.dart';

/// One live board per room. History is subscribed lazily on the first visit
/// and reused while viewing the monthly reports.
class RoomScope extends StatelessWidget {
  const RoomScope({super.key, required this.roomId, required this.child});

  final String roomId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rooms = context.watch<RoomsRepository?>();
    final expenses = context.watch<RoomExpensesRepository?>();
    final cycles = context.watch<RoomCyclesRepository?>();
    if (rooms == null || expenses == null || cycles == null) {
      return const SizedBox.shrink();
    }
    return MultiProvider(
      key: ValueKey((roomId, rooms, expenses, cycles)),
      providers: [
        ChangeNotifierProvider<RoomBoardState>(
          create: (_) => RoomBoardState(
            roomsRepository: rooms,
            expensesRepository: expenses,
            cyclesRepository: cycles,
            roomId: roomId,
          ),
        ),
        ChangeNotifierProvider<RoomHistoryState>(
          create: (context) {
            final board = context.read<RoomBoardState>();
            return RoomHistoryState(
              expenses.watchAllExpenses(roomId),
              board.members,
              roomId: roomId,
              payments: cycles.watchAllPayments(roomId),
              cycles: cycles.watchAllCycles(roomId),
            )..bindMembers(board, () => board.members);
          },
        ),
      ],
      child: child,
    );
  }
}
