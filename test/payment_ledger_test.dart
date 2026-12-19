import 'dart:async';

import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/history/presentation/providers/room_history_state.dart';
import 'package:bill_split/features/rooms/settlements/data/mappers/room_cycle_mapper.dart';
import 'package:bill_split/features/rooms/settlements/data/mappers/room_payment_mapper.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_cycle.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_payment.dart';
import 'package:bill_split/features/rooms/settlements/domain/services/payment_ledger.dart';
import 'package:bill_split/features/rooms/shared/domain/money.dart';
import 'package:flutter_test/flutter_test.dart';

import 'room_history_fixtures.dart';

RoomPayment receipt(String id, int amount, {String? reversalOf}) => RoomPayment(
  id: id,
  fromUid: 'b',
  toUid: 'a',
  amountPaise: amount,
  cycleId: '2024-02',
  paidAt: DateTime(2024, 3, 2),
  method: PaymentMethod.upi,
  reversalOf: reversalOf,
  note: reversalOf == null ? 'Taxi' : 'Incorrect receipt',
);

PaymentLedger ledger(List<RoomPayment> payments, {RoomCycle? cycle}) =>
    PaymentLedger(
      cycleId: '2024-02',
      members: roomMembers,
      expenses: [taxi],
      payments: payments,
      cycle: cycle,
    );

void main() {
  test(
    'only receiver can confirm from the outstanding transfer, in exact paise',
    () {
      final initial = ledger([]);
      final t = initial.result.transfers.single;
      expect(initial.status, SettlementStatus.pending);
      expect(initial.canConfirm('b', t), isFalse);
      expect(initial.canConfirm('a', t), isTrue);
      PaymentRequest confirm(int amount) => initial.confirm(
        uid: 'a',
        transfer: t,
        amountPaise: amount,
        method: PaymentMethod.upi,
        note: '  test  ',
      );
      expect(confirm(1234).note, 'test');
      expect(confirm(1234).expectedPaise, 5000);
      expect(() => confirm(5001), throwsArgumentError);
      expect(() => confirm(0), throwsArgumentError);
      expect(Money.parseRupees('0.01'), 1);
      expect(Money.parseRupees('0.001'), isNull);
      expect(Money.parseRupees('-1'), isNull);
      final closed = ledger(
        [],
        cycle: RoomCycleMapper.fromMap('2024-02', {'status': 'closed'}),
      );
      expect(closed.canConfirm('a', t), isFalse);
    },
  );

  test(
    'partial and full receipts reduce both balances without changing spending',
    () {
      final first = receipt('r1', 2001);
      final partial = ledger([first]);
      expect(partial.status, SettlementStatus.partial);
      expect(partial.remainingFor('a'), 2999);
      expect(partial.remainingFor('b'), -2999);
      expect(partial.outstandingPaise, 2999);
      expect(partial.received, {'a': 2001});
      expect(partial.sent, {'b': 2001});
      final full = ledger([receipt('r2', 2999), first]);
      expect(full.status, SettlementStatus.settled);
      expect(full.result.transfers, isEmpty);
      expect(full.remainingFor('a'), 0);
      expect(full.remainingFor('b'), 0);
      expect(full.result.totalSpentPaise, 10000);
      final updated = PaymentLedger(
        cycleId: '2024-02',
        members: roomMembers,
        expenses: [taxi, taxi.copyWith(amountPaise: 1000)],
        payments: full.payments,
      );
      expect(updated.outstandingPaise, 500);
      expect(updated.confirmed, hasLength(2));
    },
  );

  test(
    'reversals keep audit trail, reopen balances and cannot be repeated',
    () {
      final paid = receipt('r', 5000);
      final settled = ledger([paid]);
      expect(settled.canReverse('b', paid), isFalse);
      expect(settled.reverse('a', paid, 'Mistake').reversalOf, paid.id);
      expect(() => settled.reverse('a', paid, ''), throwsArgumentError);
      final correction = receipt('c', 5000, reversalOf: paid.id);
      expect(RoomPaymentMapper.fromMap('c', correction.toMap()), correction);
      final reopened = ledger([correction, paid]);
      expect(reopened.confirmed, isEmpty);
      expect(reopened.receipts.single, paid);
      expect(reopened.reversals[paid.id], correction);
      expect(reopened.canReverse('a', paid), isFalse);
      expect(reopened.outstandingPaise, 5000);
      expect(reopened.status, SettlementStatus.pending);
    },
  );

  test(
    'a late payment stays in its booking month, including after deletion of the expense',
    () async {
      final payments = StreamController<List<RoomPayment>>(sync: true);
      final expenses = StreamController<List<RoomExpense>>(sync: true);
      final history = RoomHistoryState(
        expenses.stream,
        roomMembers,
        payments: payments.stream,
      );
      expenses.add([taxi, januaryExpense]);
      expect(history.loading, isTrue);
      payments.add([]);
      final other = history.report('2024-01');
      payments.add([receipt('r', 5000)]);
      expect(history.report('2024-01'), same(other));
      expect(
        history.report('2024-02')!.ledger.status,
        SettlementStatus.settled,
      );
      expect(history.report('2024-03'), isNull);
      expenses.add([]);
      expect(history.ids, ['2024-02']);
      expect(history.report('2024-02')!.summary.totalPaise, 0);
      expect(history.report('2024-02')!.ledger.receipts, hasLength(1));
      history.dispose();
      expect(payments.hasListener, isFalse);
      await payments.close();
      await expenses.close();
    },
  );
}
