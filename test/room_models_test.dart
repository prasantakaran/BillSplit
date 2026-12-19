import 'package:bill_split/features/rooms/expenses/data/mappers/room_expense_mapper.dart';
import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/membership/data/mappers/room_mapper.dart';
import 'package:bill_split/features/rooms/membership/data/mappers/room_member_mapper.dart';
import 'package:bill_split/features/rooms/membership/domain/models/room.dart';
import 'package:bill_split/features/rooms/membership/domain/models/room_member.dart';
import 'package:bill_split/features/rooms/settlements/data/mappers/room_cycle_mapper.dart';
import 'package:bill_split/features/rooms/settlements/data/mappers/room_payment_mapper.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_cycle.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_payment.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/settlement_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Room', () {
    final Room room = Room(
      id: 'room-1',
      name: 'Our Room',
      ownerUid: 'uid-prasanta',
      inviteCode: '7K2QX9',
      memberUids: const ['uid-prasanta', 'uid-sayak'],
      currentCycleId: '2026-07',
      createdAt: DateTime.fromMillisecondsSinceEpoch(1753500000000),
    );

    test('round-trips through toMap/fromMap', () {
      expect(RoomMapper.fromMap(room.id, room.toMap()), room);
    });

    test('stores createdAt as epoch millis', () {
      expect(room.toMap()['createdAtMillis'], 1753500000000);
    });

    test('fills defaults for a document missing fields', () {
      final Room empty = RoomMapper.fromMap('room-2', const {});

      expect(empty.name, '');
      expect(empty.memberUids, isEmpty);
      expect(empty.createdAt.millisecondsSinceEpoch, 0);
    });

    test('copyWith keeps identity fields and replaces the rest', () {
      final Room renamed = room.copyWith(
        name: 'Flat 3B',
        currentCycleId: '2026-08',
      );

      expect(renamed.name, 'Flat 3B');
      expect(renamed.currentCycleId, '2026-08');
      expect(renamed.id, room.id);
      expect(renamed.ownerUid, room.ownerUid);
      expect(renamed.createdAt, room.createdAt);
    });
  });

  group('RoomMember', () {
    final RoomMember member = RoomMember(
      uid: 'uid-sayak',
      displayName: 'Sayak',
      upiId: 'sayak@okaxis',
      joinedAt: DateTime.fromMillisecondsSinceEpoch(1753500000000),
    );

    test('round-trips through toMap/fromMap', () {
      expect(RoomMemberMapper.fromMap(member.uid, member.toMap()), member);
    });

    test('omits null optionals so absent fields stay absent', () {
      final Map<String, dynamic> map = member.toMap();

      expect(map.containsKey('photoUrl'), isFalse);
      expect(map.containsKey('leftAtMillis'), isFalse);
    });

    test('is active until leftAt is set', () {
      expect(member.isActive, isTrue);

      final RoomMember movedOut = member.copyWith(
        leftAt: DateTime.fromMillisecondsSinceEpoch(1756000000000),
      );

      expect(movedOut.isActive, isFalse);
      expect(
        RoomMemberMapper.fromMap(movedOut.uid, movedOut.toMap()),
        movedOut,
      );
    });
  });

  group('RoomExpense', () {
    final RoomExpense flat = RoomExpense(
      id: 'e1',
      cycleId: '2026-07',
      spentAt: DateTime.fromMillisecondsSinceEpoch(1753500000000),
      payerUid: 'uid-prasanta',
      description: 'Saturday',
      amountPaise: 8900,
      participantUids: const ['uid-prasanta', 'uid-sayak'],
      createdByUid: 'uid-prasanta',
    );

    final RoomExpense itemised = flat.copyWith(
      items: const [
        RoomExpenseItem(
          id: 'i1',
          name: 'Doi',
          amountPaise: 2000,
          participantUids: ['uid-prasanta', 'uid-sayak'],
        ),
        RoomExpenseItem(
          id: 'i2',
          name: 'Dudh',
          amountPaise: 1000,
          participantUids: ['uid-prasanta'],
        ),
      ],
    );

    test('round-trips a flat expense', () {
      expect(RoomExpenseMapper.fromMap(flat.id, flat.toMap()), flat);
    });

    test('round-trips nested items', () {
      final RoomExpense restored = RoomExpenseMapper.fromMap(
        itemised.id,
        itemised.toMap(),
      );

      expect(restored.items, hasLength(2));
      expect(restored.items[1].name, 'Dudh');
      expect(restored.items[1].participantUids, ['uid-prasanta']);
    });

    test(
      'derives the total from items and persists that, not the stale field',
      () {
        expect(itemised.totalPaise, 3000);
        // amountPaise was carried over from the flat expense (8900) but the
        // items are authoritative — otherwise the payer's credit and the
        // members' shares would disagree.
        expect(itemised.toMap()['amountPaise'], 3000);
        expect(
          RoomExpenseMapper.fromMap('e1', itemised.toMap()).totalPaise,
          3000,
        );
      },
    );

    test('falls back to a manual source for an unknown stored value', () {
      final RoomExpense restored = RoomExpenseMapper.fromMap('e1', {
        ...flat.toMap(),
        'source': 'something-we-removed',
      });

      expect(restored.source, RoomExpenseSource.manual);
    });

    test('fills defaults for a document missing fields', () {
      final RoomExpense empty = RoomExpenseMapper.fromMap('e2', const {});

      expect(empty.amountPaise, 0);
      expect(empty.items, isEmpty);
      expect(empty.participantUids, isEmpty);
      expect(empty.isItemised, isFalse);
    });
  });

  group('RoomPayment', () {
    final RoomPayment payment = RoomPayment(
      id: 'pay1',
      cycleId: '2026-07',
      fromUid: 'uid-sayak',
      toUid: 'uid-prasanta',
      amountPaise: 4700,
      paidAt: DateTime.fromMillisecondsSinceEpoch(1753500000000),
    );

    test('round-trips through toMap/fromMap', () {
      expect(RoomPaymentMapper.fromMap(payment.id, payment.toMap()), payment);
    });

    test('omits a null note', () {
      expect(payment.toMap().containsKey('note'), isFalse);
    });
  });

  group('RoomCycle', () {
    final RoomCycle cycle = RoomCycle(
      id: '2026-07',
      status: RoomCycleStatus.closed,
      startAt: DateTime(2026, 7),
      endAt: DateTime(2026, 8),
      openingBalancesPaise: const {'uid-sayak': 9500, 'uid-prasanta': -9500},
      closingBalancesPaise: const {'uid-sayak': -4700, 'uid-prasanta': 4700},
      transfers: const [
        SettlementTransfer(
          fromUid: 'uid-sayak',
          toUid: 'uid-prasanta',
          amountPaise: 4700,
        ),
      ],
      totalSpentPaise: 28400,
      closedAt: DateTime(2026, 7, 31),
      closedByUid: 'uid-prasanta',
    );

    test('round-trips including balances and transfers', () {
      expect(RoomCycleMapper.fromMap(cycle.id, cycle.toMap()), cycle);
    });

    test('reads a balance map Firestore returned as ints', () {
      // Firestore hands whole numbers back as int, not double — reading
      // these through `as double` would throw on real data.
      final RoomCycle restored = RoomCycleMapper.fromMap('2026-07', {
        ...cycle.toMap(),
        'openingBalancesPaise': {'uid-sayak': 9500, 'uid-prasanta': -9500},
      });

      expect(restored.openingBalancesPaise['uid-sayak'], 9500);
    });

    test('defaults to an open cycle for an unknown status', () {
      final RoomCycle restored = RoomCycleMapper.fromMap('2026-07', const {
        'status': 'archived',
      });

      expect(restored.status, RoomCycleStatus.open);
      expect(restored.isOpen, isTrue);
      expect(restored.openingBalancesPaise, isEmpty);
      expect(restored.transfers, isEmpty);
    });
  });
}
