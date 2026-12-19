import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/expenses/presentation/widgets/room_expense_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

RoomExpense _expense({
  List<RoomExpenseItem> items = const [],
  int amountPaise = 12800,
}) {
  return RoomExpense(
    id: 'expense-1',
    cycleId: '2026-07',
    spentAt: DateTime(2026, 7, 29, 21, 33),
    payerUid: 'uid-prasanta',
    description: 'Muri, Dim, Biscuit',
    amountPaise: amountPaise,
    items: items,
    createdByUid: 'uid-prasanta',
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: card),
      ),
    ),
  );
}

void main() {
  group('RoomExpenseCard', () {
    testWidgets('leads with the day, the amount and who paid', (tester) async {
      await _pump(
        tester,
        RoomExpenseCard(
          expense: _expense(),
          payerName: 'Prasanta',
          shareLabel: '3 items',
        ),
      );

      // The calendar tile and the weekday carry the date between them.
      expect(find.text('29'), findsOneWidget);
      expect(find.text('JUL'), findsOneWidget);
      expect(find.text('Wednesday'), findsOneWidget);
      expect(find.text('₹128.00'), findsOneWidget);
      // Who is owed sits under the day; the time shares the last line with
      // the split, pushed to the far side of it.
      expect(find.text('Prasanta paid'), findsOneWidget);
      expect(find.text('3 items'), findsOneWidget);
      expect(find.text('9:33 PM'), findsOneWidget);
    });

    testWidgets('puts the time on the far side of the split', (tester) async {
      await _pump(
        tester,
        RoomExpenseCard(
          expense: _expense(),
          payerName: 'Prasanta',
          shareLabel: '3 items',
        ),
      );

      final double splitRight = tester.getBottomRight(find.text('3 items')).dx;
      final double timeLeft = tester.getBottomLeft(find.text('9:33 PM')).dx;
      final double timeRight = tester.getBottomRight(find.text('9:33 PM')).dx;
      final double amountRight = tester.getBottomRight(find.text('₹128.00')).dx;

      expect(timeLeft, greaterThan(splitRight));
      // Flush with the amount above it, so the card has one clean right edge.
      expect(timeRight, closeTo(amountRight, 1));
      // Both sit on one line.
      expect(
        tester.getCenter(find.text('9:33 PM')).dy,
        closeTo(tester.getCenter(find.text('3 items')).dy, 1),
      );
    });

    testWidgets('fits a long name and a big amount on a narrow phone', (
      tester,
    ) async {
      await _pump(
        tester,
        RoomExpenseCard(
          expense: _expense(amountPaise: 1250075),
          payerName: 'Shubhankar Chatterjee',
          shareLabel: 'Split 12 ways',
          onTap: () {},
          onEdit: () {},
          onDelete: () {},
        ),
      );

      // Both chips give way before the row can overflow — a RenderFlex
      // overflow would have thrown during layout. Note the test font makes
      // every glyph a full em square, so this is a harsher fit than a real
      // device applies.
      expect(tester.takeException(), isNull);
      // The amount is never the thing that gets shortened.
      expect(find.text('₹12,500.75'), findsOneWidget);
    });

    testWidgets('opens the entry when the card itself is tapped', (
      tester,
    ) async {
      int taps = 0;
      await _pump(
        tester,
        RoomExpenseCard(
          expense: _expense(),
          payerName: 'Prasanta',
          shareLabel: '3 items',
          onTap: () => taps++,
          onEdit: () {},
          onDelete: () {},
        ),
      );

      await tester.tap(find.text('Wednesday'));
      expect(taps, 1);
    });

    testWidgets('keeps edit and delete behind the overflow menu', (
      tester,
    ) async {
      int edits = 0;
      int deletes = 0;
      int taps = 0;
      await _pump(
        tester,
        RoomExpenseCard(
          expense: _expense(),
          payerName: 'Prasanta',
          shareLabel: '3 items',
          onTap: () => taps++,
          onEdit: () => edits++,
          onDelete: () => deletes++,
        ),
      );

      // Nothing destructive is reachable without opening the menu first.
      expect(find.text('Delete'), findsNothing);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit expense'));
      await tester.pumpAndSettle();

      expect(edits, 1);
      expect(deletes, 0);
      // Opening the menu must not read as opening the entry.
      expect(taps, 0);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(deletes, 1);
    });

    testWidgets('shows a chevron when the reader can only look', (
      tester,
    ) async {
      await _pump(
        tester,
        RoomExpenseCard(
          expense: _expense(),
          payerName: 'Prasanta',
          shareLabel: '3 items',
          onTap: () {},
        ),
      );

      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.byIcon(Icons.more_vert), findsNothing);
    });
  });
}
