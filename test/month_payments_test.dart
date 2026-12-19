import 'dart:async';

import 'package:bill_split/core/theme/app_theme.dart';
import 'package:bill_split/features/rooms/board/presentation/widgets/cycle_header_card.dart';
import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/history/presentation/providers/room_history_state.dart';
import 'package:bill_split/features/rooms/history/presentation/screens/month_report_screen.dart';
import 'package:bill_split/features/rooms/history/presentation/widgets/month_summary_card.dart';
import 'package:bill_split/features/rooms/history/presentation/widgets/room_history_tab.dart';
import 'package:bill_split/features/rooms/settlements/data/mappers/room_cycle_mapper.dart';
import 'package:bill_split/features/rooms/settlements/domain/models/room_payment.dart';
import 'package:bill_split/features/rooms/settlements/domain/repositories/room_cycles_repository.dart';
import 'package:bill_split/features/rooms/settlements/domain/services/payment_ledger.dart';
import 'package:bill_split/features/rooms/shared/presentation/room_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'room_history_fixtures.dart';

class _Repository implements RoomCyclesRepository {
  final requests = <PaymentRequest>[];
  final records = <RoomPayment>[];
  final payments = StreamController<List<RoomPayment>>.broadcast();
  bool queueOnly = false;

  @override
  Future<PaymentOutcome> submitPayment({
    required String roomId,
    required PaymentRequest request,
  }) async {
    expect(roomId, 'room');
    requests.add(request);
    if (queueOnly) return PaymentOutcome.queued;
    records.insert(
      0,
      RoomPayment(
        id: requests.length.toString(),
        cycleId: request.cycleId,
        fromUid: request.fromUid,
        toUid: request.toUid,
        amountPaise: request.amountPaise,
        method: request.method,
        note: request.note,
        paidAt: DateTime(2024, 3, 1, 11),
        reversalOf: request.reversalOf,
      ),
    );
    payments.add(List.of(records));
    return PaymentOutcome.confirmed;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Repository repository;

  Future<void> openCards(
    WidgetTester tester,
    String uid, {
    bool closed = false,
    List<RoomExpense>? expenses,
  }) async {
    tester.view.physicalSize = const Size(360, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    repository = _Repository();
    final state = RoomHistoryState(
      Stream.value(expenses ?? [taxi, januaryExpense]),
      roomMembers,
      roomId: 'room',
      payments: repository.payments.stream,
      cycles: Stream.value([
        if (closed) RoomCycleMapper.fromMap('2024-01', {'status': 'closed'}),
      ]),
    );
    repository.payments.add([]);
    addTearDown(repository.payments.close);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<RoomCyclesRepository?>.value(value: repository),
          ChangeNotifierProvider.value(value: state),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: RoomHistoryTab(
              currentId: '2024-02',
              roomName: 'Park Street',
              myUid: uid,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder onCard(String id, String label) =>
      find.descendant(of: find.byKey(ValueKey(id)), matching: find.text(label));

  testWidgets(
    'previous month Clear records a partial then full receipt in that month only',
    (tester) async {
      await openCards(tester, 'a');
      final clear = onCard('2024-01', 'Clear');
      expect(clear, findsOneWidget);
      await tester.ensureVisible(clear);
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.byType(MonthReportScreen), findsNothing);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('January 2024'),
        ),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextFormField).first, '20.25');
      await tap(tester, 'Confirm received');
      expect(repository.requests.single.cycleId, '2024-01');
      expect(repository.requests.single.fromUid, 'b');
      expect(onCard('2024-01', 'Partially settled'), findsOneWidget);
      expect(onCard('2024-01', roomMoney(2975)), findsOneWidget);
      await tester.ensureVisible(clear);
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.text('29.75'), findsOneWidget);
      await tap(tester, 'Confirm received');
      expect(clear, findsNothing);
      expect(onCard('2024-01', 'RECEIVED'), findsOneWidget);
      expect(onCard('2024-02', 'Clear'), findsOneWidget);
      expect(repository.requests.last.cycleId, '2024-01');
      await tap(tester, 'January 2024');
      expect(find.byType(MonthReportScreen), findsOneWidget);
    },
  );

  testWidgets('previous month denies payer and closed-cycle confirmations', (
    tester,
  ) async {
    await openCards(tester, 'b');
    expect(find.byType(MonthSummaryCard), findsNWidgets(2));
    expect(find.text('Clear'), findsNothing);
    expect(onCard('2024-01', 'You pay Asha'), findsOneWidget);
    await openCards(tester, 'a', closed: true);
    expect(onCard('2024-01', 'Closed'), findsOneWidget);
    expect(onCard('2024-01', 'Clear'), findsNothing);
    expect(onCard('2024-02', 'Clear'), findsOneWidget);
  });

  testWidgets(
    'each person has a separate amount and Clear target on a prior card',
    (tester) async {
      await openCards(
        tester,
        'a',
        expenses: [
          januaryExpense.copyWith(participantUids: ['b', 'c']),
        ],
      );
      final buttons = onCard('2024-01', 'Clear');
      expect(buttons, findsNWidgets(2));
      await tester.tap(buttons.last);
      await tester.pumpAndSettle();
      expect(find.text('Chitra → You'), findsOneWidget);
      await tap(tester, 'Confirm received');
      expect(repository.requests.single.fromUid, 'c');
      expect(buttons, findsOneWidget);
      expect(onCard('2024-01', 'Basu pays you'), findsOneWidget);
    },
  );

  testWidgets('compact header names who pays and who received without Clear', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(350, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> render(String uid, List<RoomPayment> payments) async {
      final ledger = PaymentLedger(
        cycleId: '2024-02',
        members: roomMembers,
        expenses: [taxi],
        payments: payments,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CycleHeaderCard(
              cycleLabel: 'February 2024',
              ledger: ledger,
              myUid: uid,
              nameOf: (id) => ledger.result.balanceOf(id)!.displayName,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await render('a', []);
    expect(find.text('Clear'), findsNothing);
    expect(find.text('February 2024'), findsOneWidget);
    expect(find.text('Spent ${roomMoney(10000)}'), findsOneWidget);
    expect(find.text(roomMoney(5000)), findsOneWidget);
    expect(tester.getSize(find.byType(CycleHeaderCard)).height, lessThan(90));
    expect(find.text('Basu pays you'), findsOneWidget);
    expect(find.text('To Receive'), findsOneWidget);
    await render('b', []);
    expect(find.text('Clear'), findsNothing);
    expect(find.text('To Pay'), findsOneWidget);
    expect(find.text('You pay Asha'), findsOneWidget);
    final partial = RoomPayment(
      id: 'partial',
      cycleId: '2024-02',
      fromUid: 'b',
      toUid: 'a',
      amountPaise: 2000,
      paidAt: DateTime(2024, 2, 27),
    );
    await render('a', [partial]);
    expect(find.textContaining('Basu paid you'), findsOneWidget);
    expect(find.textContaining(roomMoney(2000)), findsOneWidget);
    expect(find.text(roomMoney(3000)), findsOneWidget);
    expect(find.text('Basu pays you'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);
    final receipt = RoomPayment(
      id: 'receipt',
      cycleId: '2024-02',
      fromUid: 'b',
      toUid: 'a',
      amountPaise: 5000,
      paidAt: DateTime(2024, 2, 28),
    );
    await render('b', [receipt]);
    expect(find.text('To Pay'), findsNothing);
    expect(find.textContaining('You paid Asha'), findsOneWidget);
    expect(find.text('You pay Asha'), findsNothing);
    expect(find.text('PAID'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);
    await render('a', [receipt]);
    expect(find.textContaining('Basu paid you'), findsOneWidget);
    expect(find.text('Basu pays you'), findsNothing);
    expect(find.text('RECEIVED'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);
  });

  Future<void> open(WidgetTester tester, String uid) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    repository = _Repository();
    final history = RoomHistoryState(
      Stream.value([taxi]),
      roomMembers,
      roomId: 'room',
      payments: repository.payments.stream,
    );
    repository.payments.add([]);
    addTearDown(() async {
      history.dispose();
      await repository.payments.close();
    });
    await tester.pump();
    await tester.pumpWidget(
      Provider<RoomCyclesRepository?>.value(
        value: repository,
        child: MaterialApp(
          home: MonthReportScreen(
            history: history,
            initialId: '2024-02',
            roomName: 'Flat',
            myUid: uid,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Payments');
  }

  testWidgets(
    'receiver confirms a partial payment, clears the rest and reverses an error',
    (tester) async {
      await open(tester, 'a');
      await tap(tester, 'Clear');
      expect(find.text('50.00'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '51');
      await tap(tester, 'Confirm received');
      expect(
        find.text('Amount exceeds the outstanding balance'),
        findsOneWidget,
      );
      expect(repository.requests, isEmpty);
      await tester.enterText(find.byType(TextFormField).first, '20.01');
      await tester.enterText(find.byType(TextFormField).last, 'Taxi share');
      await tap(tester, 'UPI');
      await tap(tester, 'Confirm received');
      expect(repository.requests.single.amountPaise, 2001);
      expect(repository.requests.single.method, PaymentMethod.upi);
      expect(find.text('Partially settled'), findsOneWidget);
      expect(find.text('Taxi share'), findsOneWidget);
      expect(find.text('RECEIVED'), findsOneWidget);
      expect(find.text(roomMoney(2999)), findsOneWidget);
      await tap(tester, 'Clear');
      await tap(tester, 'Confirm received');
      expect(repository.requests.last.expectedCount, 1);
      expect(find.text('Clear'), findsNothing);
      expect(find.text('Settled'), findsOneWidget);
      await tap(tester, 'Reverse');
      await tester.enterText(find.byType(TextFormField), 'Entered twice');
      await tap(tester, 'Confirm reversal');
      expect(find.text('REVERSED'), findsOneWidget);
      expect(find.text('Entered twice'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
    },
  );

  testWidgets(
    'payer cannot clear or reverse, and sees a paid stamp after sync',
    (tester) async {
      await open(tester, 'b');
      expect(find.text('Clear'), findsNothing);
      expect(find.text('You pay Asha'), findsOneWidget);
      repository.payments.add([
        RoomPayment(
          id: 'p',
          cycleId: '2024-02',
          fromUid: 'b',
          toUid: 'a',
          amountPaise: 5000,
          paidAt: DateTime(2024, 2, 29),
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('PAID'), findsOneWidget);
      expect(find.text('Reverse'), findsNothing);
      expect(find.text('You pay Asha'), findsNothing);
    },
  );

  testWidgets('queued request never paints a paid stamp before verification', (
    tester,
  ) async {
    await open(tester, 'a');
    repository.queueOnly = true;
    await tap(tester, 'Clear');
    await tap(tester, 'Confirm received');
    expect(find.textContaining('Awaiting server confirmation'), findsOneWidget);
    expect(find.text('RECEIVED'), findsNothing);
    expect(find.text('Clear'), findsOneWidget);
  });
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
