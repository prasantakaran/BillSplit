import '../models/room_expense.dart';

abstract class RoomExpensesRepository {
  /// Expenses in one cycle, newest first.
  Stream<List<RoomExpense>> watchExpenses({
    required String roomId,
    required String cycleId,
  });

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
    required String expenseId,
  });
}
