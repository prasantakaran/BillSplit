import 'dart:async';

import 'package:bill_split/core/theme/app_theme.dart';
import 'package:bill_split/features/auth/domain/entities/app_user.dart';
import 'package:bill_split/features/rooms/domain/models/room.dart';
import 'package:bill_split/features/rooms/domain/models/room_cycle.dart';
import 'package:bill_split/features/rooms/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/domain/models/room_member.dart';
import 'package:bill_split/features/rooms/domain/models/room_payment.dart';
import 'package:bill_split/features/rooms/domain/repositories/room_cycles_repository.dart';
import 'package:bill_split/features/rooms/domain/repositories/room_expenses_repository.dart';
import 'package:bill_split/features/rooms/domain/repositories/rooms_repository.dart';
import 'package:bill_split/features/rooms/presentation/screens/room_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'room_history_fixtures.dart';

class _RoomData
    implements RoomsRepository, RoomExpensesRepository, RoomCyclesRepository {
  final members = StreamController<List<RoomMember>>();
  final history = StreamController<List<RoomExpense>>();
  int historyWatches = 0;

  @override
  Stream<Room?> watchRoom(String roomId) => Stream.value(null);

  @override
  Stream<List<RoomMember>> watchMembers(String roomId) => members.stream;

  @override
  Stream<List<RoomExpense>> watchAllExpenses(String roomId) {
    historyWatches++;
    return history.stream;
  }

  @override
  Stream<List<RoomExpense>> watchExpenses({
    required String roomId,
    required String cycleId,
  }) => Stream.value([]);

  @override
  Stream<List<RoomPayment>> watchAllPayments(String roomId) => Stream.value([]);

  @override
  Stream<List<RoomCycle>> watchAllCycles(String roomId) => Stream.value([]);

  @override
  Stream<List<RoomPayment>> watchPayments({
    required String roomId,
    required String cycleId,
  }) => Stream.value([]);

  @override
  Stream<RoomCycle?> watchCycle({
    required String roomId,
    required String cycleId,
  }) => Stream.value(null);

  @override
  Future<RoomCycle> ensureCurrentCycle({
    required String roomId,
    required String cycleId,
    Map<String, int> openingBalancesPaise = const {},
  }) async => RoomCycle.fromMap(cycleId, const {});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'room opens one live history stream and keeps it across routes and tabs',
    (tester) async {
      final data = _RoomData();
      addTearDown(data.members.close);
      addTearDown(data.history.close);
      data.members.add(roomMembers);
      data.history.add([]);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AppUser?>.value(value: const AppUser(uid: 'a')),
            Provider<RoomsRepository?>.value(value: data),
            Provider<RoomExpensesRepository?>.value(value: data),
            Provider<RoomCyclesRepository?>.value(value: data),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const RoomDetailScreen(
              roomId: 'park',
              roomName: 'Park Street',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(data.historyWatches, 0);
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('No history yet'), findsOneWidget);
      data.history.add([...february, januaryExpense]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('February 2024'));
      await tester.pumpAndSettle();
      expect(find.text('Groceries'), findsOneWidget);
      data.members.add([
        ...roomMembers.take(2),
        roomMembers.last.copyWith(displayName: 'Chetna'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Chetna paid · Added by you'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Expenses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(data.historyWatches, 1);
      expect(find.text('January 2024'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(data.history.hasListener, isFalse);
    },
  );
}
