import '../../../expenses/domain/models/room_expense.dart';
import '../../../expenses/domain/services/expense_shares.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../settlements/domain/services/payment_ledger.dart';
import '../../../settlements/domain/services/room_settlement_calculator.dart';
import '../../../shared/domain/cycle_id.dart';
import '../../../shared/domain/models/member_balance.dart';
import 'monthly_history.dart';

/// A calendar month's spending, independent of settlement payments and debt
/// carried between financial cycles. All values are in integer paise.
class MonthReport {
  MonthReport(this.summary, this.members, {PaymentLedger? ledger})
    : ledger =
          ledger ??
          PaymentLedger(
            cycleId: summary.cycleId,
            members: members,
            expenses: summary.expenses,
            payments: const [],
          );

  final MonthSummary summary;
  final List<RoomMember> members;
  final PaymentLedger ledger;
  bool get hasBookingDifferences =>
      !identical(ledger.expenses, summary.expenses);

  late final profiles = {for (final member in members) member.uid: member};
  String nameOf(String uid) => profiles[uid]?.displayName ?? 'Former member';

  late final settlement =
      !hasBookingDifferences &&
          ledger.payments.isEmpty &&
          (ledger.cycle?.openingBalancesPaise.isEmpty ?? true)
      ? ledger.result
      : RoomSettlementCalculator.calculate(
          members: members,
          expenses: summary.expenses,
          payments: const [],
        );

  // Exclude people with no activity, e.g. people who joined after this month.
  late final balances = _balances();
  List<MemberBalance> _balances() {
    final byId = {
      for (final b in settlement.balances)
        if (b.paidPaise != 0 || b.owedPaise != 0) b.uid: b,
    };
    for (final b in ledger.result.balances) {
      if (b.netPaise != 0 ||
          ledger.sent.containsKey(b.uid) ||
          ledger.received.containsKey(b.uid)) {
        byId.putIfAbsent(
          b.uid,
          () => MemberBalance(uid: b.uid, displayName: b.displayName),
        );
      }
    }
    return byId.values.toList(growable: false);
  }

  // Only materialise the item splits and searchable text for an opened month.
  late final entries = _entries();
  List<ReportEntry> _entries() {
    final active = members.where((m) => m.isActive).map((m) => m.uid).toList();
    return [
      for (final expense in summary.expenses)
        ReportEntry(
          expense,
          ExpenseShareCalculator.calculate(
            expense: expense,
            activeUids: active,
          ),
        ),
    ];
  }

  late final Map<String, int> paidCounts = _counts((e) => [e.expense.payerUid]);
  late final Map<String, int> shareCounts = _counts((e) => e.shares.keys);
  Map<String, int> _counts(Iterable<String> Function(ReportEntry) uids) {
    final counts = <String, int>{};
    for (final entry in entries) {
      for (final uid in uids(entry)) {
        counts[uid] = (counts[uid] ?? 0) + 1;
      }
    }
    return counts;
  }

  late final insights = MonthInsights(this);
}

class ReportEntry {
  ReportEntry(this.expense, this.shares);

  final RoomExpense expense;
  final Map<String, int> shares;
  late final totalPaise = expense.totalPaise;
  int get day => expense.spentAt.day;
  late final String title = _title();
  late final String searchText = [
    expense.description,
    for (final item in expense.items) item.name,
  ].join(' ').toLowerCase();

  String _title() {
    final description = expense.description.trim();
    if (description.isNotEmpty) return description;
    final names = expense.items
        .map((i) => i.name.trim())
        .where((s) => s.isNotEmpty)
        .join(', ');
    return names.isEmpty ? 'Room expense' : names;
  }
}

class MonthInsights {
  MonthInsights(MonthReport report) {
    final days = CycleId.daysInMonth(report.summary.cycleId);
    final weeks = List.filled((days + 6) ~/ 7, 0);
    final totals = <int, int>{};
    var largest = report.entries.first;
    for (final entry in report.entries) {
      final day = entry.day;
      totals[day] = (totals[day] ?? 0) + entry.totalPaise;
      weeks[(day - 1) ~/ 7] += entry.totalPaise;
      if (entry.totalPaise > largest.totalPaise) largest = entry;
    }
    highestEntry = largest;
    highestDay = totals.entries.reduce((a, b) => a.value >= b.value ? a : b);
    weeklyTotals = List.unmodifiable(weeks);
    averagePaise = (report.summary.totalPaise / report.summary.entryCount)
        .round();
    contributors = report.balances.where((b) => b.paidPaise > 0).toList()
      ..sort((a, b) => b.paidPaise.compareTo(a.paidPaise));
  }

  late final ReportEntry highestEntry;
  late final MapEntry<int, int> highestDay;
  late final List<int> weeklyTotals;
  late final int averagePaise;
  late final List<MemberBalance> contributors;
}
