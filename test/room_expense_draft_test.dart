import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/expenses/presentation/providers/room_expense_draft.dart';
import 'package:bill_split/features/rooms/membership/domain/models/room_member.dart';
import 'package:bill_split/features/rooms/settlements/domain/services/room_settlement_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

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

List<RoomMember> get _pair => [
  RoomMember(uid: p, displayName: 'Prasanta', joinedAt: DateTime(2026, 7)),
  RoomMember(uid: s, displayName: 'Sayak', joinedAt: DateTime(2026, 7)),
];

void main() {
  group('RoomExpenseDraft — starting an entry', () {
    test('opens on one usable row with everyone ticked', () {
      final RoomExpenseDraft draft = _draft();

      expect(draft.payerUid, p);
      expect(draft.items, hasLength(1));
      expect(draft.items.single.participantUids, [p, s]);
      expect(draft.totalPaise, 0);
      expect(draft.isValid, isFalse, reason: 'no price yet');
    });

    test('defaults the date to today and keeps the chosen day', () {
      final RoomExpenseDraft draft = _draft();
      final DateTime wednesday = DateTime(2026, 7, 29, 21, 33);

      expect(draft.spentAt.day, DateTime.now().day);

      draft.setDate(wednesday);
      expect(draft.spentAt, wednesday);
    });

    test('converts rupees to whole paise', () {
      final RoomExpenseDraft draft = _draft();
      draft.updateItem(draft.items.first.id, name: 'Soyabin', amount: 30.5);

      expect(draft.items.single.amountPaise, 3050);
      expect(draft.totalPaise, 3050);
      expect(draft.isValid, isTrue);
    });

    test('newly added rows inherit every member', () {
      final RoomExpenseDraft draft = _draft()..addItem();

      expect(draft.items, hasLength(2));
      expect(draft.items.last.participantUids, [p, s]);
    });
  });

  group('RoomExpenseDraft — validation', () {
    test('explains what is missing, in the order it can be fixed', () {
      final RoomExpenseDraft draft = _draft();
      expect(draft.validationMessage, 'Add at least one item with a price.');

      draft.updateItem(draft.items.first.id, amount: 100);
      expect(draft.validationMessage, isNull);
      expect(draft.isValid, isTrue);
    });

    test('refuses to save an item nobody is on', () {
      final RoomExpenseDraft draft = _draft();
      final String itemId = draft.items.first.id;
      draft.updateItem(itemId, name: 'Dudh', amount: 10);

      draft
        ..toggleItemParticipant(itemId, p)
        ..toggleItemParticipant(itemId, s);

      expect(draft.allItemsAssigned, isFalse);
      expect(draft.isValid, isFalse);
      expect(draft.validationMessage, 'Every item needs at least one person.');
    });

    test('totals ignore rows still left blank', () {
      final RoomExpenseDraft draft = _draft();
      draft.updateItem(draft.items.first.id, name: 'Doi', amount: 20);
      draft.addItem();

      expect(draft.totalPaise, 2000);
    });
  });

  group('RoomExpenseDraft — building the expense', () {
    test('produces the "only dudh" split the group chat describes', () {
      final RoomExpenseDraft draft = _draft();

      draft.updateItem(draft.items.first.id, name: 'Doi', amount: 20);
      draft.addItem();
      final String dudhId = draft.items.last.id;
      draft.updateItem(dudhId, name: 'Dudh', amount: 10);
      // Only Prasanta drank the milk.
      draft.toggleItemParticipant(dudhId, s);

      final RoomExpense expense = draft.toExpense(createdByUid: p);

      expect(expense.totalPaise, 3000);
      // Each item carries its own participants; the expense level stays empty.
      expect(expense.participantUids, isEmpty);
      expect(expense.items[1].participantUids, [p]);
      expect(expense.description, 'Doi, Dudh');

      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [expense],
            payments: const [],
          );

      expect(result.balanceOf(s)!.owedPaise, 1000);
      expect(result.balanceOf(p)!.owedPaise, 2000);
    });

    test('carries the chosen day and payer onto the expense', () {
      final RoomExpenseDraft draft = _draft()
        ..setDate(DateTime(2026, 7, 29, 21, 33))
        ..setPayer(s);
      draft.updateItem(draft.items.first.id, name: 'Muri', amount: 60);

      final RoomExpense expense = draft.toExpense(createdByUid: p);

      expect(expense.spentAt, DateTime(2026, 7, 29, 21, 33));
      expect(expense.payerUid, s);
      // Recorded by one person on behalf of another.
      expect(expense.createdByUid, p);
      expect(expense.cycleId, '2026-07');
    });

    test('leaves the description empty when no item was named', () {
      final RoomExpenseDraft draft = _draft();
      draft.updateItem(draft.items.first.id, amount: 128);

      final RoomExpense expense = draft.toExpense(createdByUid: p);

      // The card falls back to the day, so an unnamed entry is still usable.
      expect(expense.description, isEmpty);
      expect(expense.totalPaise, 12800);
    });

    test('rebuilds the Wednesday message as one entry', () {
      // "muri 2ta + dim 2 + biscuit = 60 + 18 + 50 = 128 taka"
      final RoomExpenseDraft draft = _draft();
      draft.updateItem(draft.items.first.id, name: 'Muri', amount: 60);
      draft.addItem();
      draft.updateItem(draft.items.last.id, name: 'Dim', amount: 18);
      draft.addItem();
      draft.updateItem(draft.items.last.id, name: 'Biscuit', amount: 50);

      final RoomExpense expense = draft.toExpense(createdByUid: p);

      expect(expense.totalPaise, 12800);
      expect(expense.description, 'Muri, Dim, Biscuit');

      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [expense],
            payments: const [],
          );

      // 128 / 2 = 64 each.
      expect(result.balanceOf(p)!.owedPaise, 6400);
      expect(result.balanceOf(s)!.owedPaise, 6400);
    });
  });

  group('RoomExpenseDraft — correcting a saved entry', () {
    RoomExpense saved({
      List<RoomExpenseItem> items = const [],
      List<String> participantUids = const [],
      int amountPaise = 0,
      String description = '',
    }) {
      return RoomExpense(
        id: 'expense-1',
        cycleId: '2026-07',
        spentAt: DateTime(2026, 7, 29, 21, 33),
        payerUid: p,
        description: description,
        amountPaise: amountPaise,
        participantUids: participantUids,
        items: items,
        source: RoomExpenseSource.scan,
        createdByUid: s,
      );
    }

    RoomExpenseDraft editing(RoomExpense expense) {
      return RoomExpenseDraft()
        ..startEditing(
          roomId: 'room-1',
          memberUids: const [p, s],
          expense: expense,
        );
    }

    test('opens on the saved day, payer and rows', () {
      final RoomExpenseDraft draft = editing(
        saved(
          description: 'Muri, Dudh',
          items: const [
            RoomExpenseItem(
              id: 'item-1',
              name: 'Muri',
              amountPaise: 6000,
              participantUids: [p, s],
            ),
            RoomExpenseItem(
              id: 'item-2',
              name: 'Dudh',
              amountPaise: 1000,
              participantUids: [p],
            ),
          ],
        ),
      );

      expect(draft.isEditing, isTrue);
      expect(draft.spentAt, DateTime(2026, 7, 29, 21, 33));
      expect(draft.payerUid, p);
      expect(draft.items, hasLength(2));
      expect(draft.items.last.participantUids, [p]);
      expect(draft.totalPaise, 7000);
      expect(draft.isValid, isTrue);
    });

    test('replaces the same entry rather than adding a corrected copy', () {
      final RoomExpense original = saved(
        description: 'Muri',
        items: const [
          RoomExpenseItem(
            id: 'item-1',
            name: 'Muri',
            amountPaise: 6000,
            participantUids: [p, s],
          ),
        ],
      );
      final RoomExpenseDraft draft = editing(original);

      // The 60 should have been 80, and Sayak actually paid.
      draft
        ..updateItem('item-1', amount: 80)
        ..setPayer(s);

      final RoomExpense corrected = draft.toExpense(createdByUid: p);

      expect(corrected.id, 'expense-1');
      expect(corrected.cycleId, '2026-07');
      expect(corrected.totalPaise, 8000);
      expect(corrected.payerUid, s);
      // Identity stays with the original entry: who first recorded it, and
      // where it came from.
      expect(corrected.createdByUid, s);
      expect(corrected.source, RoomExpenseSource.scan);
    });

    test('reopens a flat expense as one editable row, split unchanged', () {
      final RoomExpense flat = saved(
        description: 'Gas cylinder',
        amountPaise: 90000,
        participantUids: const [p, s],
      );
      final RoomExpenseDraft draft = editing(flat);

      expect(draft.items, hasLength(1));
      expect(draft.items.single.name, 'Gas cylinder');
      expect(draft.items.single.amountPaise, 90000);
      expect(draft.items.single.participantUids, [p, s]);

      final RoomExpense corrected = draft.toExpense(createdByUid: p);

      final CycleSettlementResult result = RoomSettlementCalculator.calculate(
        members: _pair,
        expenses: [corrected],
        payments: const [],
      );
      expect(result.balanceOf(p)!.owedPaise, 45000);
      expect(result.balanceOf(s)!.owedPaise, 45000);
    });

    test('spells out the rows that inherited the expense participants', () {
      final RoomExpenseDraft draft = editing(
        saved(
          participantUids: const [s],
          items: const [
            RoomExpenseItem(id: 'item-1', name: 'Dudh', amountPaise: 1000),
          ],
        ),
      );

      // The row named nobody, so it fell back to the expense — that fallback
      // is now on the row itself, where it can be edited.
      expect(draft.items.single.participantUids, [s]);
      expect(draft.allItemsAssigned, isTrue);

      final RoomExpense corrected = draft.toExpense(createdByUid: p);
      expect(corrected.participantUids, isEmpty);
      expect(corrected.items.single.participantUids, [s]);
    });

    test('starting a new entry afterwards is no longer an edit', () {
      final RoomExpenseDraft draft = editing(
        saved(
          items: const [
            RoomExpenseItem(
              id: 'item-1',
              name: 'Muri',
              amountPaise: 6000,
              participantUids: [p],
            ),
          ],
        ),
      );
      expect(draft.isEditing, isTrue);

      draft.startNewExpense(
        roomId: 'room-1',
        cycleId: '2026-08',
        memberUids: const [p, s],
        payerUid: p,
      );

      expect(draft.isEditing, isFalse);
      draft.updateItem(draft.items.first.id, name: 'Doi', amount: 20);
      expect(draft.toExpense(createdByUid: p).id, isNot('expense-1'));
    });

    test('reset clears the edit, so the next save adds', () {
      final RoomExpenseDraft draft = editing(
        saved(
          items: const [
            RoomExpenseItem(
              id: 'item-1',
              name: 'Muri',
              amountPaise: 6000,
              participantUids: [p],
            ),
          ],
        ),
      )..reset();

      expect(draft.isEditing, isFalse);
    });
  });

  group('RoomExpenseDraft — lifecycle', () {
    test('removing a row drops it from the total', () {
      final RoomExpenseDraft draft = _draft();
      draft.updateItem(draft.items.first.id, name: 'Doi', amount: 20);
      draft.addItem();
      draft.updateItem(draft.items.last.id, name: 'Dudh', amount: 10);
      expect(draft.totalPaise, 3000);

      draft.removeItem(draft.items.last.id);

      expect(draft.items, hasLength(1));
      expect(draft.totalPaise, 2000);
    });

    test('reset clears everything for the next entry', () {
      final RoomExpenseDraft draft = _draft();
      draft.updateItem(draft.items.first.id, amount: 500);
      draft.reset();

      expect(draft.roomId, isEmpty);
      expect(draft.payerUid, isEmpty);
      expect(draft.totalPaise, 0);
      expect(draft.items, isEmpty);
      expect(draft.isValid, isFalse);
    });

    test('notifies listeners as the draft changes', () {
      final RoomExpenseDraft draft = _draft();
      int notifications = 0;
      draft.addListener(() => notifications++);

      draft
        ..setPayer(s)
        ..addItem()
        ..setDate(DateTime(2026, 7, 29));

      expect(notifications, 3);
    });

    test('ignores edits to an item that is no longer there', () {
      final RoomExpenseDraft draft = _draft();
      final String goneId = draft.items.first.id;
      draft.removeItem(goneId);

      // Must not throw — a stale row callback can outlive its widget.
      draft.updateItem(goneId, name: 'Ghost', amount: 99);
      draft.toggleItemParticipant(goneId, p);

      expect(draft.items, isEmpty);
      expect(draft.totalPaise, 0);
    });
  });
}
