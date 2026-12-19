import '../../../expenses/domain/models/room_expense.dart';
import '../../../shared/domain/cycle_id.dart';

/// One month of the room's spending, as shown in the History tab.
class MonthSummary {
  const MonthSummary({
    required this.cycleId,
    required this.expenses,
    required this.totalPaise,
  });

  /// `'YYYY-MM'`.
  final String cycleId;

  /// Newest first, as they came off the stream.
  final List<RoomExpense> expenses;

  final int totalPaise;

  String get label => CycleId.label(cycleId);

  int get entryCount => expenses.length;
}

/// Groups a room's whole expense history into months.
///
/// Months are derived from each expense's own date rather than its stored
/// `cycleId`, so back-dating an entry files it under the month it actually
/// happened in.
abstract final class MonthlyHistory {
  /// Newest month first.
  static List<MonthSummary> group(List<RoomExpense> expenses) {
    final Map<String, List<RoomExpense>> byMonth = {};
    for (final RoomExpense expense in expenses) {
      byMonth
          .putIfAbsent(CycleId.forDate(expense.spentAt), () => [])
          .add(expense);
    }

    final List<String> months = byMonth.keys.toList()
      // 'YYYY-MM' sorts chronologically as plain text.
      ..sort((a, b) => b.compareTo(a));

    return [
      for (final String month in months)
        MonthSummary(
          cycleId: month,
          expenses: byMonth[month]!
            ..sort((a, b) => b.spentAt.compareTo(a.spentAt)),
          totalPaise: byMonth[month]!.fold(
            0,
            (sum, expense) => sum + expense.totalPaise,
          ),
        ),
    ];
  }
}
