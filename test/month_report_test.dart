import 'dart:async';

import 'package:bill_split/features/rooms/expenses/domain/models/room_expense.dart';
import 'package:bill_split/features/rooms/history/domain/services/entry_filter.dart';
import 'package:bill_split/features/rooms/history/presentation/providers/room_history_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'room_history_fixtures.dart';

void main() {
  test(
    'item overrides, absent payer and former members reconcile to the paisa',
    () {
      final report = reportFor(february);
      expect(report.summary.cycleId, '2024-02');
      expect(report.summary.totalPaise, 29001);
      expect(report.entries.first.shares, {'a': 4501, 'b': 7500});
      expect(report.entries.last.shares, {'a': 5000, 'b': 5000});
      expect(report.paidCounts, {'c': 1, 'a': 1, 'b': 1});
      expect(report.shareCounts, {'b': 3, 'a': 2, 'c': 1});
      expect(report.settlement.balanceOf('c')!.netPaise, 8501);
      expect(report.settlement.balanceOf('a')!.netPaise, 499);
      expect(report.balances.fold<int>(0, (n, b) => n + b.netPaise), 0);
      expect(report.balances.fold<int>(0, (n, b) => n + b.owedPaise), 29001);
      expect(report.balances.fold<int>(0, (n, b) => n + b.paidPaise), 29001);
      expect(reportFor([taxi]).balances, hasLength(2));
    },
  );

  test(
    'leap day, weekly boundaries, average and biggest day use real spend dates',
    () {
      final insights = reportFor(february).insights;
      expect(insights.weeklyTotals, [0, 17000, 0, 0, 12001]);
      expect(insights.highestEntry.expense, groceries);
      expect(insights.highestDay.key, 8);
      expect(insights.highestDay.value, 17000);
      expect(insights.averagePaise, 9667);
      expect(insights.contributors.first.uid, 'c');
    },
  );

  test(
    'combines item search with payer, creator, participant and inclusive limits',
    () {
      final entries = reportFor(february).entries;
      const filter = EntryFilter(
        payerUid: 'c',
        creatorUid: 'a',
        participantUid: 'b',
        firstDay: 29,
        lastDay: 29,
        minPaise: 12001,
        maxPaise: 12001,
      );
      final result = filter.apply(entries, '  miLK ');
      expect(result.entries.single.expense, groceries);
      expect(result.dayTotals, {29: 12001});
      expect(result.totalPaise, 12001);
      expect(result.participantTotalPaise, 7500);
      expect(filter.apply(entries, 'dinner').entries, isEmpty);
      expect(
        const EntryFilter(participantUid: 'c').apply(entries, 'rice').entries,
        isEmpty,
      );
      expect(
        const EntryFilter(creatorUid: 'c').apply(entries, '').entries,
        isEmpty,
      );
      expect(
        const EntryFilter(payerUid: 'a').apply(entries, '').totalPaise,
        10000,
      );
      expect(
        const EntryFilter(minPaise: 12002).apply(entries, '').totalPaise,
        0,
      );
      expect(
        const EntryFilter(
          maxPaise: 9999,
        ).apply(entries, '').entries.single.expense,
        dinner,
      );
      expect(
        const EntryFilter(firstDay: 8, lastDay: 8).apply(entries, '').dayTotals,
        {8: 17000},
      );
      expect(
        const EntryFilter().apply(entries, 'tax').entries.single.title,
        'Taxi',
      );
      expect(
        reportFor([groceries.copyWith(description: ' ')]).entries.single.title,
        'Rice, Milk',
      );
    },
  );

  test(
    'sorts amounts across days and keeps the source in newest-first order',
    () {
      final entries = reportFor(february).entries;
      Iterable<String> sorted(EntryOrder order) => EntryFilter(
        order: order,
      ).apply(entries, '').entries.map((v) => v.expense.id);
      expect(sorted(EntryOrder.highest), ['g', 't', 'd']);
      expect(sorted(EntryOrder.lowest), ['d', 't', 'g']);
      expect(sorted(EntryOrder.oldest), ['t', 'd', 'g']);
      expect(sorted(EntryOrder.newest), ['g', 'd', 't']);
    },
  );

  test(
    'live cache refreshes changed months, profiles and calendar comparisons',
    () async {
      final source = StreamController<List<RoomExpense>>(sync: true);
      final history = RoomHistoryState(source.stream, roomMembers);
      expect(history.loading, isTrue);
      final december = taxi.copyWith(spentAt: DateTime(2023, 12, 2));
      source.add([...february, december]);
      expect(history.ids, ['2024-02', '2023-12']);
      expect(history.previousTotal('2024-02'), isNull);
      final cached = history.report('2024-02');
      source.add([...february, januaryExpense, december]);
      expect(history.report('2024-02'), same(cached));
      expect(history.previousTotal('2024-02'), 10000);
      expect(history.previousTotal('2024-01'), 10000);
      source.add([groceries, dinner, taxi.copyWith(amountPaise: 10001)]);
      expect(history.report('2024-02')!.summary.totalPaise, 29002);
      expect(history.report('2024-01'), isNull);
      history.updateMembers([
        roomMembers.first.copyWith(displayName: 'Ann'),
        ...roomMembers.skip(1),
      ]);
      expect(history.report('2024-02')!.nameOf('a'), 'Ann');
      source.addError(StateError('unavailable'));
      expect(history.hasError, isTrue);
      source.add([]);
      expect(history.hasError, isFalse);
      expect(history.ids, isEmpty);
      history.dispose();
      expect(source.hasListener, isFalse);
      await source.close();
    },
  );
}
