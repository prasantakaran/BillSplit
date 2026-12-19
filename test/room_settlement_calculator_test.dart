import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/membership/domain/models/room_member.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_payment.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/settlement_transfer.dart';
import 'package:bill_split/features/rooms/settlements/domain/services/room_settlement_calculator.dart';
import 'package:bill_split/features/rooms/shared/domain/models/member_balance.dart';
import 'package:flutter_test/flutter_test.dart';

const String p = 'uid-prasanta';
const String s = 'uid-sayak';

RoomMember _member(String uid, String name, {DateTime? leftAt}) => RoomMember(
  uid: uid,
  displayName: name,
  joinedAt: DateTime(2026, 7),
  leftAt: leftAt,
);

final List<RoomMember> _pair = [
  _member(p, 'Prasanta'),
  _member(s, 'Sayak'),
];

int _n = 0;

RoomExpense _expense({
  required String payerUid,
  required int amountPaise,
  List<String> participantUids = const [],
  List<RoomExpenseItem> items = const [],
  String description = 'Groceries',
}) {
  return RoomExpense(
    id: 'e${_n++}',
    cycleId: '2026-07',
    spentAt: DateTime(2026, 7, 25),
    payerUid: payerUid,
    description: description,
    amountPaise: amountPaise,
    participantUids: participantUids,
    items: items,
    createdByUid: payerUid,
  );
}

RoomPayment _payment({
  required String fromUid,
  required String toUid,
  required int amountPaise,
}) {
  return RoomPayment(
    id: 'pay${_n++}',
    cycleId: '2026-07',
    fromUid: fromUid,
    toUid: toUid,
    amountPaise: amountPaise,
    paidAt: DateTime(2026, 7, 26),
  );
}

int _netOf(CycleSettlementResult result, String uid) =>
    result.balanceOf(uid)!.netPaise;

void main() {
  group('RoomSettlementCalculator — the WhatsApp ledger', () {
    test('reproduces the Saturday + Sunday cycle exactly', () {
      // From the group chat:
      //   Saturday  Maggi 60 + dim 16 + jol 13   = 89   (Prasanta paid)
      //   Sunday    chicken 160 + tometo 15
      //             + adarosun 10 + mosla 10     = 195  (Prasanta paid)
      //   Total 284 / 2 = 142 per head
      //   Sayak carried a 95 credit forward ("age pass")
      //   => 142 - 95 = 47 "prasanta pabe"
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [
              _expense(payerUid: p, amountPaise: 8900, description: 'Saturday'),
              _expense(payerUid: p, amountPaise: 19500, description: 'Sunday'),
            ],
            payments: const [],
            openingBalancesPaise: const {s: 9500, p: -9500},
          );

      expect(result.totalSpentPaise, 28400);

      // ₹142.00 each.
      expect(result.balanceOf(p)!.owedPaise, 14200);
      expect(result.balanceOf(s)!.owedPaise, 14200);

      expect(_netOf(result, p), 4700);
      expect(_netOf(result, s), -4700);

      expect(result.transfers, hasLength(1));
      expect(
        result.transfers.single,
        const SettlementTransfer(fromUid: s, toUid: p, amountPaise: 4700),
      );
    });

    test('charges a solo item to one person only ("only dudh = 10")', () {
      // Thursday: Doi 20 shared, Dudh 10 drunk by Prasanta alone.
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [
              _expense(
                payerUid: s,
                amountPaise: 3000,
                description: 'Doi + Dudh',
                items: const [
                  RoomExpenseItem(
                    id: 'i1',
                    name: 'Doi',
                    amountPaise: 2000,
                    participantUids: [p, s],
                  ),
                  RoomExpenseItem(
                    id: 'i2',
                    name: 'Dudh',
                    amountPaise: 1000,
                    participantUids: [p],
                  ),
                ],
              ),
            ],
            payments: const [],
          );

      // Sayak only shared the yoghurt; Prasanta had half the yoghurt plus
      // all the milk.
      expect(result.balanceOf(s)!.owedPaise, 1000);
      expect(result.balanceOf(p)!.owedPaise, 2000);

      // Sayak paid the whole 30 and consumed 10 of it.
      expect(_netOf(result, s), 2000);
      expect(_netOf(result, p), -2000);
    });

    test('itemised totals drive the payer credit, so nothing leaks', () {
      // amountPaise deliberately disagrees with the items; the items win.
      final RoomExpense expense = _expense(
        payerUid: p,
        amountPaise: 999999,
        items: const [
          RoomExpenseItem(id: 'i1', name: 'Muri', amountPaise: 6000),
          RoomExpenseItem(id: 'i2', name: 'Dim', amountPaise: 1800),
          RoomExpenseItem(id: 'i3', name: 'Biscuit', amountPaise: 5000),
        ],
      );

      expect(expense.totalPaise, 12800);

      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [expense],
            payments: const [],
          );

      expect(result.totalSpentPaise, 12800);
      expect(result.balanceOf(p)!.paidPaise, 12800);
      // Items with no participants of their own fall back to the room.
      expect(result.balanceOf(p)!.owedPaise, 6400);
      expect(result.balanceOf(s)!.owedPaise, 6400);
    });
  });

  group('RoomSettlementCalculator — splitting', () {
    test('divides an indivisible amount without losing a paisa', () {
      final List<RoomMember> three = [
        _member('a', 'Asha'),
        _member('b', 'Bala'),
        _member('c', 'Chitra'),
      ];

      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: three,
            expenses: [_expense(payerUid: 'a', amountPaise: 8900)],
            payments: const [],
          );

      final List<int> shares = [
        for (final MemberBalance b in result.balances) b.owedPaise,
      ];

      expect(shares.fold(0, (sum, v) => sum + v), 8900);
      expect(shares..sort(), [2966, 2967, 2967]);
    });

    test('credits a payer who did not consume any of it', () {
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [
              _expense(
                payerUid: p,
                amountPaise: 5000,
                participantUids: const [s],
              ),
            ],
            payments: const [],
          );

      expect(result.balanceOf(p)!.owedPaise, 0);
      expect(_netOf(result, p), 5000);
      expect(_netOf(result, s), -5000);
    });

    test('falls back to every active member when no participants are set', () {
      final List<RoomMember> withLeaver = [
        ..._pair,
        _member('uid-gone', 'Former', leftAt: DateTime(2026, 6)),
      ];

      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: withLeaver,
            expenses: [_expense(payerUid: p, amountPaise: 10000)],
            payments: const [],
          );

      // Split two ways, not three — the member who moved out is not a
      // default participant.
      expect(result.balanceOf(p)!.owedPaise, 5000);
      expect(result.balanceOf(s)!.owedPaise, 5000);
      expect(result.balanceOf('uid-gone')!.owedPaise, 0);
    });

    test('keeps a departed member visible when they still have history', () {
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: [
              ..._pair,
              _member('uid-gone', 'Former', leftAt: DateTime(2026, 7, 20)),
            ],
            expenses: [
              _expense(
                payerUid: 'uid-gone',
                amountPaise: 6000,
                participantUids: const [p, s, 'uid-gone'],
              ),
            ],
            payments: const [],
          );

      expect(_netOf(result, 'uid-gone'), 4000);
      expect(result.transfers.every((t) => t.toUid == 'uid-gone'), isTrue);
    });
  });

  group('RoomSettlementCalculator — payments and carry-forward', () {
    test('a partial payment leaves only the remainder outstanding', () {
      // Sayak owes 47 and pays 30 of it back.
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [
              _expense(payerUid: p, amountPaise: 8900),
              _expense(payerUid: p, amountPaise: 19500),
            ],
            payments: [_payment(fromUid: s, toUid: p, amountPaise: 3000)],
            openingBalancesPaise: const {s: 9500, p: -9500},
          );

      expect(result.transfers, hasLength(1));
      expect(
        result.transfers.single,
        const SettlementTransfer(fromUid: s, toUid: p, amountPaise: 1700),
      );
    });

    test('a payment that clears the debt leaves no transfers', () {
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [_expense(payerUid: p, amountPaise: 10000)],
            payments: [_payment(fromUid: s, toUid: p, amountPaise: 5000)],
          );

      expect(result.transfers, isEmpty);
      expect(result.balances.every((b) => b.isSettled), isTrue);
    });

    test('an empty cycle still reports the carried-forward debt', () {
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: const [],
            payments: const [],
            openingBalancesPaise: const {s: 9500, p: -9500},
          );

      expect(result.totalSpentPaise, 0);
      expect(
        result.transfers.single,
        const SettlementTransfer(fromUid: p, toUid: s, amountPaise: 9500),
      );
    });
  });

  group('RoomSettlementCalculator — invariants', () {
    final List<RoomMember> five = [
      _member('a', 'Asha'),
      _member('b', 'Bala'),
      _member('c', 'Chitra'),
      _member('d', 'Dev'),
      _member('e', 'Esha'),
    ];

    final List<int> awkward = [
      8900, 19500, 12833, 4567, 101, 99999, 7, 250, 33333, 1, 64, 87654,
    ];

    late CycleSettlementResult result;

    setUp(() {
      result = RoomSettlementCalculator.calculate(
        members: five,
        expenses: [
          for (int i = 0; i < awkward.length; i++)
            _expense(
              payerUid: five[i % five.length].uid,
              amountPaise: awkward[i],
            ),
        ],
        payments: const [],
        openingBalancesPaise: const {'a': 1234, 'b': -1234},
      );
    });

    test('nets always sum to the sum of the opening balances', () {
      final int netSum = result.balances.fold(0, (sum, b) => sum + b.netPaise);

      expect(netSum, 0);
    });

    test('transfers move exactly what the creditors are owed', () {
      final int credit = result.balances
          .where((b) => b.isOwed)
          .fold(0, (sum, b) => sum + b.netPaise);
      final int moved = result.transfers.fold(
        0,
        (sum, t) => sum + t.amountPaise,
      );

      expect(moved, credit);
    });

    test('uses at most one fewer transfer than there are members', () {
      expect(result.transfers.length, lessThanOrEqualTo(five.length - 1));
    });

    test('nobody both sends and receives', () {
      final Set<String> senders = result.transfers.map((t) => t.fromUid).toSet();
      final Set<String> receivers = result.transfers.map((t) => t.toUid).toSet();

      expect(senders.intersection(receivers), isEmpty);
    });

    test('every transfer is a positive amount between two people', () {
      for (final SettlementTransfer t in result.transfers) {
        expect(t.amountPaise, greaterThan(0));
        expect(t.fromUid, isNot(t.toUid));
      }
    });

    test('is deterministic across runs', () {
      final CycleSettlementResult again = RoomSettlementCalculator.calculate(
        members: five.reversed.toList(),
        expenses: [
          for (int i = 0; i < awkward.length; i++)
            _expense(
              payerUid: five[i % five.length].uid,
              amountPaise: awkward[i],
            ),
        ],
        payments: const [],
        openingBalancesPaise: const {'b': -1234, 'a': 1234},
      );

      expect(again.transfers, result.transfers);
      expect(
        again.balances.map((b) => b.netPaise),
        result.balances.map((b) => b.netPaise),
      );
    });
  });

  group('RoomSettlementCalculator — edge cases', () {
    test('an empty room produces nothing rather than throwing', () {
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: const [],
            expenses: const [],
            payments: const [],
          );

      expect(result.balances, isEmpty);
      expect(result.transfers, isEmpty);
      expect(result.totalSpentPaise, 0);
    });

    test('an expense with no one to charge still credits the payer', () {
      // No members at all: the cost cannot be attributed, so it must not
      // silently vanish from the payer's side either.
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: const [],
            expenses: [_expense(payerUid: p, amountPaise: 5000)],
            payments: const [],
          );

      expect(result.balanceOf(p)!.paidPaise, 5000);
      expect(result.balanceOf(p)!.owedPaise, 0);
    });

    test('sorts balances by who is owed most', () {
      final CycleSettlementResult result =
          RoomSettlementCalculator.calculate(
            members: _pair,
            expenses: [_expense(payerUid: p, amountPaise: 10000)],
            payments: const [],
          );

      expect(result.balances.first.uid, p);
      expect(result.balances.last.uid, s);
    });
  });
}
