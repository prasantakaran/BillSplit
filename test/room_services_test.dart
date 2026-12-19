import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/expenses/domain/repositories/room_expenses_repository.dart';
import 'package:bill_split/features/rooms/expenses/domain/services/expense_projection.dart';
import 'package:bill_split/features/rooms/expenses/domain/services/expense_search.dart';
import 'package:bill_split/features/rooms/expenses/presentation/providers/room_expense_draft.dart';
import 'package:bill_split/features/rooms/membership/data/repositories/shared_home_room_preference.dart';
import 'package:bill_split/features/rooms/settlements/data/mappers/payment_request_mapper.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_payment.dart';
import 'package:bill_split/features/rooms/settlements/domain/services/payment_ledger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'room_history_fixtures.dart';

class _Writer implements RoomExpenseWriter {
  final edits = <RoomExpense>[];

  @override
  Future<void> updateExpense({
    required String roomId,
    required RoomExpense expense,
  }) async {
    expect(roomId, 'park');
    edits.add(expense);
  }

  @override
  Future<void> addExpense({
    required String roomId,
    required RoomExpense expense,
  }) => throw StateError('Editing must update the original document');

  @override
  Future<void> deleteExpense({
    required String roomId,
    required RoomExpense expense,
  }) => throw StateError('Unexpected delete');
}

void main() {
  test(
    'editing excludes the original amount and matches the persisted split',
    () async {
      final writer = _Writer();
      final draft = RoomExpenseDraft(
        nextId: () => 'item',
        now: () => DateTime(2024, 2, 1),
      );
      addTearDown(draft.dispose);
      draft.startEditing(roomId: 'park', memberUids: ['a', 'b'], expense: taxi);
      draft.updateItem('item', amount: 11.01);
      PaymentLedger ledgerFor(RoomExpense e) => PaymentLedger(
        cycleId: e.cycleId,
        members: roomMembers,
        expenses: [e],
        payments: const [],
      );
      final before = ledgerFor(taxi).balancesBeforeEdit(taxi.id);
      final projection = ExpenseProjection(
        items: draft.items,
        previous: before,
        payerUid: draft.payerUid,
        totalPaise: draft.totalPaise,
      );
      await draft.save(writer, 'b');
      final saved = writer.edits.single;
      expect(saved.id, taxi.id);
      expect(saved.createdByUid, taxi.createdByUid);
      expect(saved.totalPaise, 1101);
      final after = ledgerFor(saved);
      expect(projection.shareOf('a'), 551);
      for (final uid in ['a', 'b']) {
        expect(projection.previousNet(uid), 0);
        expect(projection.projectedNet(uid), after.remainingFor(uid));
      }
    },
  );

  test(
    'date range includes both boundary days and combines with text search',
    () {
      final range = ExpenseSearch(
        start: DateTime(2024, 2, 8, 18),
        end: DateTime(2024, 2, 8),
        query: ' THURSDAY ',
      );
      final results = range.filter([
        taxi,
        januaryExpense,
      ], (_) => 'Thursday, 8 Feb');
      expect(results, [taxi]);
      expect(
        ExpenseSearch(query: 'Wed').filter([taxi], (_) => 'Thursday'),
        isEmpty,
      );
    },
  );

  test('a payment request preserves the trusted sender contract', () {
    final ledger = PaymentLedger(
      cycleId: '2024-02',
      members: roomMembers,
      expenses: [taxi],
      payments: const [],
    );
    final request = ledger.confirm(
      uid: 'a',
      transfer: ledger.result.transfers.single,
      amountPaise: 1075,
      method: PaymentMethod.upi,
      note: ' Tea ',
    );
    expect(request.toMap('park'), {
      'roomId': 'park',
      'cycleId': '2024-02',
      'fromUid': 'b',
      'toUid': 'a',
      'amountPaise': 1075,
      'expectedPaise': 5000,
      'expectedCount': 0,
      'method': 'upi',
      'note': 'Tea',
      'reversalOf': '',
    });
    expect(PaymentRequestMapper.outcome(null), PaymentOutcome.queued);
    expect(PaymentRequestMapper.outcome('changed'), PaymentOutcome.changed);
    expect(PaymentRequestMapper.outcome('confirmed'), PaymentOutcome.confirmed);
    expect(PaymentRequestMapper.outcome('unknown'), PaymentOutcome.rejected);
  });

  test('pinned rooms read existing keys and stay isolated by user', () async {
    SharedPreferences.setMockInitialValues({'home_room_a': 'park'});
    const pins = SharedHomeRoomPreference();
    expect(await pins.read('a'), 'park');
    await pins.write('b', 'lake');
    await pins.clear('a');
    expect(await pins.read('a'), isNull);
    expect(await pins.read('b'), 'lake');
  });
}
