import 'dart:async';

import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/history/domain/services/month_report.dart';
import 'package:bill_split/features/rooms/history/domain/services/month_report_exporter.dart';
import 'package:bill_split/features/rooms/history/presentation/providers/room_history_state.dart';
import 'package:bill_split/features/rooms/history/presentation/screens/month_report_screen.dart';
import 'package:bill_split/features/rooms/history/presentation/widgets/month_summary_card.dart';
import 'package:bill_split/features/rooms/shared/presentation/room_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'room_history_fixtures.dart';

class _Exporter implements MonthReportExporter {
  MonthReport? saved;
  MonthReport? shared;

  @override
  Future<bool> save(String roomName, MonthReport report) async {
    saved = report;
    return false; // Native picker dismissed.
  }

  @override
  Future<void> share(String roomName, MonthReport report) async {
    shared = report;
  }
}

void main() {
  late StreamController<List<RoomExpense>> source;
  late RoomHistoryState history;
  late _Exporter exporter;

  setUp(() {
    source = StreamController(sync: true);
    history = RoomHistoryState(source.stream, roomMembers);
    source.add([...february, januaryExpense]);
    exporter = _Exporter();
  });

  tearDown(() async {
    history.dispose();
    await source.close();
  });

  Future<void> open(WidgetTester tester, {double width = 390}) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      Provider<MonthReportExporter>.value(
        value: exporter,
        child: MaterialApp(
          home: MonthReportScreen(
            history: history,
            initialId: '2024-02',
            roomName: 'Park Street Apartment',
            myUid: 'a',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('overview shows personal amounts and opens on tap', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthSummaryCard(
            roomId: 'park',
            report: history.report('2024-02')!,
            myUid: 'a',
            isCurrent: true,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );
    expect(find.text('3 entries · 3 members'), findsOneWidget);
    expect(find.text('Current'), findsOneWidget);
    expect(find.text(roomMoney(10000)), findsOneWidget);
    expect(find.text(roomMoney(9501)), findsOneWidget);
    // Groceries were dated February but booked in March. They count towards
    // February spending and March's outstanding balance.
    expect(find.text('+${roomMoney(5000)}'), findsOneWidget);
    await tap(tester, find.text('February 2024'));
    expect(tapped, isTrue);
  });

  testWidgets(
    'daily groups, item search, read-only details and full-month export',
    (tester) async {
      await open(tester);
      expect(find.text('3 entries · 3 members'), findsOneWidget);
      expect(find.text('Chitra paid · Added by you'), findsOneWidget);
      expect(find.text('Your share ${roomMoney(4501)}'), findsOneWidget);
      expect(find.text(roomMoney(17000)), findsOneWidget);
      await tap(tester, find.text('Thu, 29 Feb'));
      expect(find.text('Groceries'), findsNothing);
      await tester.enterText(find.byType(TextField), 'milk');
      await tester.pumpAndSettle();
      expect(
        find.text('1 entry · Filtered total ${roomMoney(12001)}'),
        findsOneWidget,
      );
      expect(find.text('Dinner'), findsNothing);
      expect(find.text(roomMoney(29001)), findsOneWidget);
      await tap(tester, find.text('Groceries'));
      expect(find.text('Expense details'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      expect(find.byTooltip('Edit expense'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Export full month'));
      await tap(tester, find.text('Save full month as PDF'));
      expect(exporter.saved!.entries, hasLength(3));
      expect(find.text('Monthly report saved.'), findsNothing);
      await tap(tester, find.byTooltip('Export full month'));
      await tap(tester, find.text('Share monthly PDF'));
      expect(exporter.shared, same(exporter.saved));
    },
  );

  testWidgets('member and insight taps open the corresponding expenses', (
    tester,
  ) async {
    await open(tester, width: 340);
    await tap(tester, find.text('Members'));
    expect(find.text('Asha (you)'), findsOneWidget);
    await tap(tester, find.text('In split (2)'));
    expect(find.text('Your share ${roomMoney(9501)}'), findsOneWidget);
    expect(find.text('Dinner'), findsNothing);
    expect(
      find.text('2 entries · Filtered total ${roomMoney(22001)}'),
      findsOneWidget,
    );
    await tap(tester, find.text('Insights'));
    expect(find.text('January 2024'), findsOneWidget);
    expect(find.textContaining('190.0% more'), findsOneWidget);
    await tap(tester, find.text('Highest spending day'));
    expect(find.text('8 Feb'), findsOneWidget);
    expect(find.text('Groceries'), findsNothing);
    expect(find.text('Dinner'), findsOneWidget);
    expect(
      find.text('2 entries · Filtered total ${roomMoney(17000)}'),
      findsOneWidget,
    );
    await tap(tester, find.text('Clear all'));
    expect(find.text('Groceries'), findsOneWidget);
  });

  testWidgets(
    'date navigation clears filters and live edits update the selected month',
    (tester) async {
      await open(tester);
      final appBar = find.byType(AppBar);
      expect(find.text('Park Street Apartment'), findsNothing);
      expect(find.text('February 2024'), findsOneWidget);
      expect(find.widgetWithText(AppBar, 'February 2024'), findsOneWidget);
      expect(tester.getSize(appBar).height, lessThan(kToolbarHeight));
      await tap(tester, find.text('Paid by me'));
      expect(find.text('Groceries'), findsNothing);
      expect(find.text('Taxi'), findsOneWidget);
      await tap(tester, find.byTooltip('Previous month with entries'));
      expect(find.widgetWithText(AppBar, 'January 2024'), findsOneWidget);
      expect(find.text('Train'), findsOneWidget);
      expect(find.text('Clear all'), findsNothing);
      await tap(tester, find.byTooltip('Next month with entries'));
      expect(find.text('Groceries'), findsOneWidget);
      source.add([taxi.copyWith(description: 'Airport taxi'), januaryExpense]);
      await tester.pumpAndSettle();
      expect(find.text('Airport taxi'), findsOneWidget);
      expect(find.text('1 entry · 2 members'), findsOneWidget);
      source.add([januaryExpense]);
      await tester.pumpAndSettle();
      expect(find.text('No entries left in this month.'), findsOneWidget);
    },
  );

  testWidgets(
    'advanced filters validate rupee bounds and sort the matching list',
    (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Filter and sort'));
      await tap(tester, find.text('Newest first'));
      await tap(tester, find.text('Highest amount').last);
      await tester.enterText(find.byType(TextFormField).first, '100');
      await tester.enterText(find.byType(TextFormField).last, '99.99');
      await tap(tester, find.text('Apply filters'));
      expect(find.text('Below minimum'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).last, '120.01');
      await tap(tester, find.text('Apply filters'));
      expect(find.text('Dinner'), findsNothing);
      expect(find.textContaining('Highest amount'), findsOneWidget);
      expect(
        find.text('2 entries · Filtered total ${roomMoney(22001)}'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Groceries')).dy,
        lessThan(tester.getTopLeft(find.text('Taxi')).dy),
      );
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();
      expect(
        find.text('No entries match your search or filters.'),
        findsOneWidget,
      );
    },
  );
}
