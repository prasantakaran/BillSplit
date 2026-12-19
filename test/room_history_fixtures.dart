import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/history/domain/services/month_report.dart';
import 'package:bill_split/features/rooms/history/domain/services/monthly_history.dart';
import 'package:bill_split/features/rooms/membership/domain/models/room_member.dart';

final roomMembers = [
  RoomMember(uid: 'a', displayName: 'Asha', joinedAt: DateTime(2023)),
  RoomMember(uid: 'b', displayName: 'Basu', joinedAt: DateTime(2023)),
  RoomMember(
    uid: 'c',
    displayName: 'Chitra',
    joinedAt: DateTime(2023),
    leftAt: DateTime(2024, 3),
  ),
];

final groceries = RoomExpense(
  id: 'g',
  cycleId: '2024-03',
  spentAt: DateTime(2024, 2, 29, 11),
  payerUid: 'c',
  createdByUid: 'a',
  description: 'Groceries',
  participantUids: const ['b', 'a'],
  amountPaise: 1, // Intentionally stale. The items are authoritative.
  items: const [
    RoomExpenseItem(id: '1', name: 'Rice', amountPaise: 9001),
    RoomExpenseItem(
      id: '2',
      name: 'Milk',
      amountPaise: 3000,
      participantUids: ['b'],
    ),
  ],
);

final taxi = RoomExpense(
  id: 't',
  cycleId: '2024-02',
  spentAt: DateTime(2024, 2, 8, 18, 10),
  payerUid: 'a',
  createdByUid: 'a',
  description: 'Taxi',
  amountPaise: 10000,
);

final dinner = RoomExpense(
  id: 'd',
  cycleId: '2024-02',
  spentAt: DateTime(2024, 2, 8, 20, 10),
  payerUid: 'b',
  createdByUid: 'b',
  description: 'Dinner',
  participantUids: const ['b', 'c'],
  amountPaise: 7000,
);

final february = [taxi, groceries, dinner];
final januaryExpense = RoomExpense(
  id: 'j',
  cycleId: '2024-01',
  payerUid: 'a',
  createdByUid: 'a',
  amountPaise: 10000,
  spentAt: DateTime(2024, 1, 1),
  description: 'Train',
);
MonthReport reportFor(List<RoomExpense> expenses) =>
    MonthReport(MonthlyHistory.group(expenses).single, roomMembers);
