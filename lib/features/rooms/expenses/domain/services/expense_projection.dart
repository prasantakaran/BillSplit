import '../../../shared/domain/models/member_balance.dart';
import '../models/room_expense.dart';
import 'expense_shares.dart';

/// Estimated balances while the user edits one expense.
class ExpenseProjection {
  ExpenseProjection({
    required List<RoomExpenseItem> items,
    required List<MemberBalance> previous,
    required this.payerUid,
    required this.totalPaise,
  }) : _shares = ExpenseShareCalculator.splitItems(items),
       _previous = {
         for (final balance in previous) balance.uid: balance.netPaise,
       };

  final String payerUid;
  final int totalPaise;
  final Map<String, int> _shares;
  final Map<String, int> _previous;

  int shareOf(String uid) => _shares[uid] ?? 0;
  int previousNet(String uid) => _previous[uid] ?? 0;
  int projectedNet(String uid) =>
      previousNet(uid) + (uid == payerUid ? totalPaise : 0) - shareOf(uid);
}
