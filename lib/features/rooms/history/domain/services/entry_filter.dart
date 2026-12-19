import 'month_report.dart';

enum EntryOrder { newest, oldest, highest, lowest }

/// Inclusive days within a single month. Sorting by amount ranks the entire
/// result, so two entries on different days can be compared directly.
class EntryFilter {
  const EntryFilter({
    this.payerUid,
    this.creatorUid,
    this.participantUid,
    this.firstDay,
    this.lastDay,
    this.minPaise,
    this.maxPaise,
    this.order = EntryOrder.newest,
  });

  final String? payerUid;
  final String? creatorUid;
  final String? participantUid;
  final int? firstDay;
  final int? lastDay;
  final int? minPaise;
  final int? maxPaise;
  final EntryOrder order;

  bool get hasLimits =>
      payerUid != null ||
      creatorUid != null ||
      participantUid != null ||
      firstDay != null ||
      lastDay != null ||
      minPaise != null ||
      maxPaise != null;

  bool get byAmount =>
      order == EntryOrder.highest || order == EntryOrder.lowest;

  EntryResults apply(List<ReportEntry> entries, String search) {
    final needle = search.trim().toLowerCase();
    final matches = <ReportEntry>[];
    final days = <int, int>{};
    var total = 0;
    var participantTotal = 0;
    for (final entry in entries) {
      final expense = entry.expense;
      final share = participantUid == null
          ? null
          : entry.shares[participantUid];
      if ((payerUid != null && expense.payerUid != payerUid) ||
          (creatorUid != null && expense.createdByUid != creatorUid) ||
          (participantUid != null && share == null) ||
          (firstDay != null && entry.day < firstDay!) ||
          (lastDay != null && entry.day > lastDay!) ||
          (minPaise != null && entry.totalPaise < minPaise!) ||
          (maxPaise != null && entry.totalPaise > maxPaise!) ||
          (needle.isNotEmpty && !entry.searchText.contains(needle))) {
        continue;
      }
      matches.add(entry);
      days[entry.day] = (days[entry.day] ?? 0) + entry.totalPaise;
      total += entry.totalPaise;
      participantTotal += share ?? 0;
    }
    if (byAmount) {
      matches.sort((a, b) {
        final amount = a.totalPaise.compareTo(b.totalPaise);
        if (amount != 0) return order == EntryOrder.highest ? -amount : amount;
        return b.expense.spentAt.compareTo(a.expense.spentAt);
      });
    }
    return EntryResults(
      order == EntryOrder.oldest ? matches.reversed.toList() : matches,
      days,
      total,
      participantUid == null ? null : participantTotal,
    );
  }
}

class EntryResults {
  const EntryResults(
    this.entries,
    this.dayTotals,
    this.totalPaise,
    this.participantTotalPaise,
  );
  final List<ReportEntry> entries;

  Map<int, List<ReportEntry>> groupByDay() {
    final days = <int, List<ReportEntry>>{};
    for (final entry in entries) {
      (days[entry.day] ??= []).add(entry);
    }
    return days;
  }

  final Map<int, int> dayTotals;
  final int totalPaise;

  /// The selected member's portion of the matching expenses.
  final int? participantTotalPaise;
}
