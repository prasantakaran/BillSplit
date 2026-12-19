import '../models/room_expense.dart';

abstract interface class RoomExpenseReader {
  /// Expenses in one cycle, newest first.
  Stream<List<RoomExpense>> watchExpenses({
    required String roomId,
    required String cycleId,
  });

  /// Every expense the room has ever recorded, newest first.
  ///
  /// The month-by-month history is built from these rather than from the
  /// cycle documents, because a cycle only stores its total once it has been
  /// closed — this way past months are accurate from the day they happen.
  Stream<List<RoomExpense>> watchAllExpenses(String roomId);
}

abstract interface class RoomExpenseWriter {
  Future<void> addExpense({
    required String roomId,
    required RoomExpense expense,
  });

  Future<void> updateExpense({
    required String roomId,
    required RoomExpense expense,
  });

  Future<void> deleteExpense({
    required String roomId,
    required RoomExpense expense,
  });
}

abstract interface class RoomExpensesRepository
    implements RoomExpenseReader, RoomExpenseWriter {}
