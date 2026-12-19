import '../../../shared/domain/money.dart';
import '../models/room_expense.dart';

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

    if (!expense.isItemised) {
      return Money.splitPaise(expense.totalPaise, participants);
    }
    return splitItems(expense.items, fallback: participants);
  }

  static List<MapEntry<String, int>> byAmount({
    required RoomExpense expense,
    required List<String> activeUids,
  }) {
    return calculate(expense: expense, activeUids: activeUids).entries.toList()
      ..sort((a, b) {
        final byAmount = b.value.compareTo(a.value);
        return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
      });
  }

  /// Saved entries inherit the expense participants. Drafts leave unassigned
  /// items out of the preview until someone is selected.
  static Map<String, int> splitItems(
    List<RoomExpenseItem> items, {
    List<String> fallback = const [],
  }) {
    final shares = <String, int>{};
    for (final item in items) {
      final List<String> itemParticipants = item.participantUids.isNotEmpty
          ? item.participantUids
          : fallback;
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
