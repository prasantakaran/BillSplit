import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/history/domain/services/monthly_history.dart';
import 'package:flutter_test/flutter_test.dart';

int _n = 0;

RoomExpense _expense({
  required DateTime spentAt,
  required int amountPaise,
  String cycleId = '2026-07',
}) {
  return RoomExpense(
    id: 'e${_n++}',
    cycleId: cycleId,
    spentAt: spentAt,
    payerUid: 'p',
    description: 'Groceries',
    amountPaise: amountPaise,
    createdByUid: 'p',
  );
}

void main() {
  group('MonthlyHistory.group', () {
    test('buckets expenses into months, newest first', () {
      final List<MonthSummary> months = MonthlyHistory.group([
        _expense(spentAt: DateTime(2026, 8, 2), amountPaise: 5000),
        _expense(spentAt: DateTime(2026, 7, 25), amountPaise: 8900),
        _expense(spentAt: DateTime(2026, 7, 26), amountPaise: 19500),
        _expense(spentAt: DateTime(2025, 12, 31), amountPaise: 1000),
      ]);

      expect(months.map((m) => m.cycleId), ['2026-08', '2026-07', '2025-12']);
      expect(months[0].label, 'August 2026');
      expect(months[1].label, 'July 2026');
    });

    test('totals each month independently', () {
      final List<MonthSummary> months = MonthlyHistory.group([
        _expense(spentAt: DateTime(2026, 7, 25), amountPaise: 8900),
        _expense(spentAt: DateTime(2026, 7, 26), amountPaise: 19500),
        _expense(spentAt: DateTime(2026, 8, 2), amountPaise: 5000),
      ]);

      // The Saturday + Sunday cycle from the group chat.
      expect(months[1].totalPaise, 28400);
      expect(months[1].entryCount, 2);
      expect(months[0].totalPaise, 5000);
      expect(months[0].entryCount, 1);
    });

    test('sorts entries within a month newest first', () {
      final List<MonthSummary> months = MonthlyHistory.group([
        _expense(spentAt: DateTime(2026, 7, 10), amountPaise: 100),
        _expense(spentAt: DateTime(2026, 7, 28), amountPaise: 200),
        _expense(spentAt: DateTime(2026, 7, 19), amountPaise: 300),
      ]);

      expect(
        months.single.expenses.map((e) => e.spentAt.day),
        [28, 19, 10],
      );
    });

    test('files a back-dated entry under the month it happened in', () {
      // Recorded during August but dated July: it belongs to July.
      final List<MonthSummary> months = MonthlyHistory.group([
        _expense(
          spentAt: DateTime(2026, 7, 30),
          amountPaise: 4000,
          cycleId: '2026-08',
        ),
      ]);

      expect(months.single.cycleId, '2026-07');
    });

    test('uses itemised totals rather than the stored amount', () {
      final RoomExpense itemised = RoomExpense(
        id: 'e-items',
        cycleId: '2026-07',
        spentAt: DateTime(2026, 7, 29),
        payerUid: 'p',
        description: 'Doi + Dudh',
        // Deliberately stale; the items are authoritative.
        amountPaise: 999999,
        createdByUid: 'p',
        items: const [
          RoomExpenseItem(id: 'i1', name: 'Doi', amountPaise: 2000),
          RoomExpenseItem(id: 'i2', name: 'Dudh', amountPaise: 1000),
        ],
      );

      expect(MonthlyHistory.group([itemised]).single.totalPaise, 3000);
    });

    test('returns nothing for an empty room', () {
      expect(MonthlyHistory.group(const []), isEmpty);
    });
  });
}
