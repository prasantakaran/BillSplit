import '../models/room_expense.dart';
import '../money.dart';

/// Per-person share of a single expense, itemised or flat.
///
/// Mirrors the aggregation [RoomSettlementCalculator] does across a whole
/// cycle, but scoped to one expense — for screens that explain "who owes
/// what" on that expense alone.
abstract final class ExpenseShareCalculator {
  static Map<String, int> calculate({
    required RoomExpense expense,
    required List<String> activeUids,
  }) {
    final List<String> participants = expense.participantUids.isNotEmpty
        ? expense.participantUids
        : activeUids;

    final Map<String, int> shares = {};

    if (!expense.isItemised) {
      _addShares(shares, Money.splitPaise(expense.totalPaise, participants));
      return shares;
    }

    for (final RoomExpenseItem item in expense.items) {
      final List<String> itemParticipants = item.participantUids.isNotEmpty
          ? item.participantUids
          : participants;
      _addShares(shares, Money.splitPaise(item.amountPaise, itemParticipants));
    }
    return shares;
  }

  static void _addShares(Map<String, int> shares, Map<String, int> add) {
    for (final MapEntry<String, int> entry in add.entries) {
      shares[entry.key] = (shares[entry.key] ?? 0) + entry.value;
    }
  }
}
