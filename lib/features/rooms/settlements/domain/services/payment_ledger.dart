import '../../../expenses/domain/models/room_expense.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../shared/domain/models/member_balance.dart';
import '../models/room_cycle.dart';
import '../models/room_payment.dart';
import '../models/settlement_transfer.dart';
import 'room_settlement_calculator.dart';

enum SettlementStatus { pending, partial, settled }

/// The booking cycle owns the debt. A receipt keeps that cycle even when the
/// money arrives later. Closed cycles remain historical snapshots.
class PaymentLedger {
  PaymentLedger({
    required this.cycleId,
    required this.members,
    required this.expenses,
    required this.payments,
    this.cycle,
  });

  final String cycleId;
  final List<RoomMember> members;
  final List<RoomExpense> expenses;
  final List<RoomPayment> payments;
  final RoomCycle? cycle;
  bool get isOpen => cycle?.isOpen ?? true;

  late final result = RoomSettlementCalculator.calculate(
    members: members,
    expenses: expenses,
    payments: payments,
    openingBalancesPaise: cycle?.openingBalancesPaise ?? const {},
  );

  /// Projections add the draft once, so exclude its original saved amount.
  List<MemberBalance> balancesBeforeEdit(String? expenseId) {
    if (expenseId == null) return result.balances;
    return RoomSettlementCalculator.calculate(
      members: members,
      expenses: expenses.where((e) => e.id != expenseId).toList(),
      payments: payments,
      openingBalancesPaise: cycle?.openingBalancesPaise ?? const {},
    ).balances;
  }

  late final reversals = {
    for (final p in payments)
      if (p.isReversal) p.reversalOf!: p,
  };
  late final receipts = payments
      .where((p) => !p.isReversal)
      .toList(growable: false);
  late final confirmed = receipts
      .where((p) => !reversals.containsKey(p.id))
      .toList(growable: false);
  late final sent = _totals((p) => p.fromUid);
  late final received = _totals((p) => p.toUid);
  Map<String, int> _totals(String Function(RoomPayment) key) {
    final totals = <String, int>{};
    for (final p in confirmed) {
      final uid = key(p);
      totals[uid] = (totals[uid] ?? 0) + p.amountPaise;
    }
    return totals;
  }

  late final remaining = {for (final b in result.balances) b.uid: b.netPaise};
  int remainingFor(String uid) => remaining[uid] ?? 0;
  late final outstandingPaise = result.transfers.fold<int>(
    0,
    (n, t) => n + t.amountPaise,
  );

  SettlementStatus get status {
    if (remaining.values.every((n) => n == 0)) return SettlementStatus.settled;
    return confirmed.isEmpty
        ? SettlementStatus.pending
        : SettlementStatus.partial;
  }

  bool canConfirm(String uid, SettlementTransfer transfer) =>
      isOpen && uid == transfer.toUid && result.transfers.contains(transfer);
  bool canReverse(String uid, RoomPayment receipt) =>
      isOpen && uid == receipt.toUid && confirmed.contains(receipt);

  PaymentRequest confirm({
    required String uid,
    required SettlementTransfer transfer,
    required int amountPaise,
    required PaymentMethod method,
    required String note,
  }) {
    if (!canConfirm(uid, transfer) ||
        amountPaise < 1 ||
        amountPaise > transfer.amountPaise ||
        note.trim().length > 200) {
      throw ArgumentError('Invalid payment confirmation');
    }
    return PaymentRequest._(
      cycleId,
      transfer.fromUid,
      uid,
      amountPaise,
      transfer.amountPaise,
      payments.length,
      method,
      note.trim(),
      null,
    );
  }

  PaymentRequest reverse(String uid, RoomPayment receipt, String reason) {
    if (!canReverse(uid, receipt) ||
        reason.trim().isEmpty ||
        reason.trim().length > 200) {
      throw ArgumentError('Invalid payment correction');
    }
    return PaymentRequest._(
      cycleId,
      receipt.fromUid,
      uid,
      receipt.amountPaise,
      receipt.amountPaise,
      payments.length,
      receipt.method,
      reason.trim(),
      receipt.id,
    );
  }
}

/// A request is never counted as a payment until the trusted service posts it.
class PaymentRequest {
  const PaymentRequest._(
    this.cycleId,
    this.fromUid,
    this.toUid,
    this.amountPaise,
    this.expectedPaise,
    this.expectedCount,
    this.method,
    this.note,
    this.reversalOf,
  );
  final String cycleId;
  final String fromUid;
  final String toUid;
  final int amountPaise;
  final int expectedPaise;
  final int expectedCount;
  final PaymentMethod method;
  final String note;
  final String? reversalOf;
}

enum PaymentOutcome { confirmed, queued, changed, rejected }
