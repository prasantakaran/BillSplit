import '../models/member_balance.dart';
import '../models/room_expense.dart';
import '../models/room_member.dart';
import '../models/room_payment.dart';
import '../models/settlement_transfer.dart';
import '../money.dart';

/// Everything the balances view needs for one cycle.
class CycleSettlementResult {
  const CycleSettlementResult({
    required this.balances,
    required this.transfers,
    required this.totalSpentPaise,
  });

  /// Sorted by net descending — whoever is owed most comes first.
  final List<MemberBalance> balances;

  /// The shortest set of payments that clears the cycle.
  final List<SettlementTransfer> transfers;

  final int totalSpentPaise;

  static const CycleSettlementResult empty = CycleSettlementResult(
    balances: [],
    transfers: [],
    totalSpentPaise: 0,
  );

  MemberBalance? balanceOf(String uid) {
    for (final MemberBalance balance in balances) {
      if (balance.uid == uid) {
        return balance;
      }
    }
    return null;
  }

  /// Transfers involving [uid], in either direction.
  List<SettlementTransfer> transfersFor(String uid) => transfers
      .where((t) => t.fromUid == uid || t.toUid == uid)
      .toList();
}

/// Works out who owes whom across a whole cycle of room expenses.
///
/// This is the multi-payer counterpart to [SettlementCalculator], which
/// assumes the signed-in user paid for everything. Here anyone can pay, so
/// the answer is a net position per member plus a set of transfers, not a
/// list of debts to one person.
///
/// Everything is computed in whole paise via [Money.splitPaise], so shares
/// always add back up to the total and the transfers reconcile exactly.
abstract final class RoomSettlementCalculator {
  static CycleSettlementResult calculate({
    required List<RoomMember> members,
    required List<RoomExpense> expenses,
    required List<RoomPayment> payments,
    Map<String, int> openingBalancesPaise = const {},
  }) {
    final List<String> activeUids =
        members.where((m) => m.isActive).map((m) => m.uid).toList()..sort();

    final Map<String, int> paid = {};
    final Map<String, int> owed = {};
    final Map<String, int> settled = {};
    int totalSpentPaise = 0;

    for (final RoomExpense expense in expenses) {
      final int total = expense.totalPaise;
      totalSpentPaise += total;

      // The payer is credited the full amount whether or not they consumed
      // any of it — someone can shop for the room without eating.
      paid[expense.payerUid] = (paid[expense.payerUid] ?? 0) + total;

      final List<String> expenseParticipants = expense.participantUids.isNotEmpty
          ? expense.participantUids
          : activeUids;

      if (!expense.isItemised) {
        _addShares(owed, Money.splitPaise(total, expenseParticipants));
        continue;
      }

      for (final RoomExpenseItem item in expense.items) {
        // An item with its own participants is the "only dudh = 10" case:
        // one line of the trip consumed by a subset of the room.
        final List<String> itemParticipants = item.participantUids.isNotEmpty
            ? item.participantUids
            : expenseParticipants;
        _addShares(owed, Money.splitPaise(item.amountPaise, itemParticipants));
      }
    }

    for (final RoomPayment payment in payments) {
      // Paying someone reduces what you owe and what they are owed.
      settled[payment.fromUid] =
          (settled[payment.fromUid] ?? 0) + payment.amountPaise;
      settled[payment.toUid] =
          (settled[payment.toUid] ?? 0) - payment.amountPaise;
    }

    final Map<String, String> namesByUid = {
      for (final RoomMember member in members) member.uid: member.displayName,
    };

    // Anyone who appears anywhere gets a balance, including members who have
    // left but still have history, and uids carried in from a closed cycle.
    final Set<String> uids = <String>{
      ...activeUids,
      ...namesByUid.keys,
      ...openingBalancesPaise.keys,
      ...paid.keys,
      ...owed.keys,
      ...settled.keys,
    };

    final List<MemberBalance> balances =
        uids
            .map(
              (uid) => MemberBalance(
                uid: uid,
                displayName: namesByUid[uid] ?? 'Former member',
                openingPaise: openingBalancesPaise[uid] ?? 0,
                paidPaise: paid[uid] ?? 0,
                owedPaise: owed[uid] ?? 0,
                settledPaise: settled[uid] ?? 0,
              ),
            )
            .toList()
          ..sort(_byNetThenUid);

    return CycleSettlementResult(
      balances: balances,
      transfers: _minimalTransfers(balances),
      totalSpentPaise: totalSpentPaise,
    );
  }

  static void _addShares(Map<String, int> owed, Map<String, int> shares) {
    for (final MapEntry<String, int> share in shares.entries) {
      owed[share.key] = (owed[share.key] ?? 0) + share.value;
    }
  }

  /// Descending by net, uid as tie-break so the ordering is stable.
  static int _byNetThenUid(MemberBalance a, MemberBalance b) {
    final int byNet = b.netPaise.compareTo(a.netPaise);
    return byNet != 0 ? byNet : a.uid.compareTo(b.uid);
  }

  /// Greedily settles the largest creditor against the largest debtor.
  ///
  /// Each step zeroes out at least one person, so this produces at most
  /// `n - 1` transfers and nobody ever both sends and receives money.
  static List<SettlementTransfer> _minimalTransfers(
    List<MemberBalance> balances,
  ) {
    final List<_Position> creditors = [
      for (final MemberBalance b in balances)
        if (b.netPaise > 0) _Position(b.uid, b.netPaise),
    ]..sort(_byAmountThenUid);

    final List<_Position> debtors = [
      for (final MemberBalance b in balances)
        if (b.netPaise < 0) _Position(b.uid, -b.netPaise),
    ]..sort(_byAmountThenUid);

    final List<SettlementTransfer> transfers = [];
    int creditorIndex = 0;
    int debtorIndex = 0;

    while (creditorIndex < creditors.length && debtorIndex < debtors.length) {
      final _Position creditor = creditors[creditorIndex];
      final _Position debtor = debtors[debtorIndex];
      final int amount = creditor.amount < debtor.amount
          ? creditor.amount
          : debtor.amount;

      transfers.add(
        SettlementTransfer(
          fromUid: debtor.uid,
          toUid: creditor.uid,
          amountPaise: amount,
        ),
      );

      creditor.amount -= amount;
      debtor.amount -= amount;
      if (creditor.amount == 0) {
        creditorIndex++;
      }
      if (debtor.amount == 0) {
        debtorIndex++;
      }
    }

    return transfers;
  }

  static int _byAmountThenUid(_Position a, _Position b) {
    final int byAmount = b.amount.compareTo(a.amount);
    return byAmount != 0 ? byAmount : a.uid.compareTo(b.uid);
  }
}

/// Mutable scratch entry used while matching creditors to debtors.
class _Position {
  _Position(this.uid, this.amount);

  final String uid;
  int amount;
}
