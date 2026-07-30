import 'package:flutter_test/flutter_test.dart';

import 'package:bill_split/features/rooms/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/domain/models/room_member.dart';
import 'package:bill_split/features/rooms/domain/services/room_settlement_calculator.dart';
import 'package:bill_split/features/rooms/presentation/providers/room_expense_draft.dart';

const String p = 'uid-prasanta';
const String s = 'uid-sayak';

RoomExpenseDraft _draft() {
  return RoomExpenseDraft()
    ..startNewExpense(
      roomId: 'room-1',
      cycleId: '2026-07',
      memberUids: const [p, s],
      payerUid: p,
    );
}

void main() {
  group('RoomExpenseDraft — quick add', () {
    test('starts with everyone sharing and the payer preselected', () {
      final RoomExpenseDraft draft = _draft();

      expect(draft.payerUid, p);
      expect(draft.participantUids, [p, s]);
      expect(draft.itemMode, isFalse);
      expect(draft.isValid, isFalse, reason: 'no amount yet');
    });

    test('converts rupees to whole paise', () {
      final RoomExpenseDraft draft = _draft()..setAmount(142.5);

      expect(draft.amountPaise, 14250);
      expect(draft.totalPaise, 14250);
      expect(draft.isValid, isTrue);
    });

    test('explains why it cannot be saved', () {
      final RoomExpenseDraft draft = _draft();
      expect(draft.validationMessage, 'Enter an amount.');

      draft.setAmount(100);
      expect(draft.validationMessage, isNull);

      draft
        ..toggleParticipant(p)
        ..toggleParticipant(s);
      expect(draft.participantUids, isEmpty);
      expect(draft.validationMessage, 'Choose who shares this.');
      expect(draft.isValid, isFalse);
    });

    test('builds an expense carrying the flat participants', () {
      final RoomExpenseDraft draft = _draft()
        ..setAmount(284)
        ..setDescription('Saturday + Sunday')
        ..toggleParticipant(s);

      final RoomExpense expense = draft.toExpense(createdByUid: p);

      expect(expense.amountPaise, 28400);
      expect(expense.description, 'Saturday + Sunday');
      expect(expense.participantUids, [p]);
      expect(expense.items, isEmpty);
      expect(expense.createdByUid, p);
    });
  });

  group('RoomExpenseDraft — split by items', () {
    test('seeds the first row from what was already typed', () {
      final RoomExpenseDraft draft = _draft()
        ..setAmount(30)
        ..setItemMode(true);

      expect(draft.items, hasLength(1));
      expect(draft.items.single.amountPaise, 3000);
      // The seeded row inherits the expense-level participants.
      expect(draft.items.single.participantUids, [p, s]);
    });

    test('total follows the items once item mode is on', () {
      final RoomExpenseDraft draft = _draft()
        ..setAmount(999)
        ..setItemMode(true);

      draft.updateItem(draft.items.first.id, name: 'Doi', amount: 20);
      draft.addItem();
      draft.updateItem(draft.items.last.id, name: 'Dudh', amount: 10);

      expect(draft.itemsSubtotalPaise, 3000);
      expect(draft.totalPaise, 3000, reason: 'the typed 999 is superseded');
    });

    test('refuses to save an item nobody is on', () {
      final RoomExpenseDraft draft = _draft()
        ..setAmount(10)
        ..setItemMode(true);

      draft
        ..toggleItemParticipant(draft.items.first.id, p)
        ..toggleItemParticipant(draft.items.first.id, s);

      expect(draft.allItemsAssigned, isFalse);
      expect(draft.isValid, isFalse);
      expect(
        draft.validationMessage,
        'Every item needs at least one person.',
      );
    });

    test('produces the "only dudh" split the group chat describes', () {
      final RoomExpenseDraft draft = _draft()..setItemMode(true);

      draft.updateItem(draft.items.first.id, name: 'Doi', amount: 20);
      draft.addItem();
      final String dudhId = draft.items.last.id;
      draft.updateItem(dudhId, name: 'Dudh', amount: 10);
      // Only Prasanta drank the milk.
      draft.toggleItemParticipant(dudhId, s);

      final RoomExpense expense = draft.toExpense(createdByUid: p);

      expect(expense.totalPaise, 3000);
      // Item mode clears the expense-level list; each item carries its own.
      expect(expense.participantUids, isEmpty);
      expect(expense.items[1].participantUids, [p]);
      // Description falls back to the item names when none was typed.
      expect(expense.description, 'Doi, Dudh');

      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: [
              RoomMember(
                uid: p,
                displayName: 'Prasanta',
                joinedAt: DateTime(2026, 7),
              ),
              RoomMember(
                uid: s,
                displayName: 'Sayak',
                joinedAt: DateTime(2026, 7),
              ),
            ],
            expenses: [expense],
            payments: const [],
          );

      expect(result.balanceOf(s)!.owedPaise, 1000);
      expect(result.balanceOf(p)!.owedPaise, 2000);
    });
  });

  group('RoomExpenseDraft — lifecycle', () {
    test('reset clears everything for the next entry', () {
      final RoomExpenseDraft draft = _draft()
        ..setAmount(500)
        ..setItemMode(true)
        ..reset();

      expect(draft.roomId, isEmpty);
      expect(draft.payerUid, isEmpty);
      expect(draft.totalPaise, 0);
      expect(draft.items, isEmpty);
      expect(draft.itemMode, isFalse);
      expect(draft.isValid, isFalse);
    });

    test('notifies listeners as the draft changes', () {
      final RoomExpenseDraft draft = _draft();
      int notifications = 0;
      draft.addListener(() => notifications++);

      draft
        ..setAmount(100)
        ..toggleParticipant(s)
        ..setItemMode(true);

      expect(notifications, 3);
    });
  });
}
