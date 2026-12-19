import '../../../expenses/domain/models/room_expense.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../settlements/domain/models/room_cycle.dart';
import '../../../settlements/domain/models/room_payment.dart';
import '../../../settlements/domain/services/payment_ledger.dart';
import '../../../shared/domain/cycle_id.dart';
import 'month_report.dart';
import 'monthly_history.dart';

/// Expenses are displayed by calendar month, while debts and receipts belong
/// to the booked cycle. Only rebuild reports whose inputs changed.
class HistoryIndex {
  HistoryIndex(this._members);

  Map<String, List<RoomExpense>> _booked = {};
  Map<String, List<RoomPayment>> _payments = {};
  Map<String, RoomCycle> _cycles = {};
  List<RoomMember> _members;
  Map<String, MonthSummary> _months = {};
  final _reports = <String, MonthReport>{};
  List<String> _ids = const [];

  List<String> get ids => _ids;
  int? previousTotal(String id) => _months[CycleId.previous(id)]?.totalPaise;

  MonthReport? report(String id) {
    if (!_available.contains(id)) return null;
    return _reports.putIfAbsent(id, () {
      final summary =
          _months[id] ??
          MonthSummary(cycleId: id, expenses: const [], totalPaise: 0);
      final charges = _booked[id] ?? const <RoomExpense>[];
      return MonthReport(
        summary,
        _members,
        ledger: PaymentLedger(
          cycleId: id,
          members: _members,
          cycle: _cycles[id],
          expenses: _same(charges, summary.expenses)
              ? summary.expenses
              : charges,
          payments: _payments[id] ?? const [],
        ),
      );
    });
  }

  Set<String> _available = {};

  Map<String, List<T>> _group<T>(List<T> rows, String Function(T) key) {
    final result = <String, List<T>>{};
    for (final row in rows) {
      result.putIfAbsent(key(row), () => []).add(row);
    }
    return result;
  }

  void replaceExpenses(List<RoomExpense> expenses) {
    final grouped = MonthlyHistory.group(expenses);
    _months = {for (final month in grouped) month.cycleId: month};
    _booked = _group(expenses, (e) => e.cycleId);
    for (final charges in _booked.values) {
      charges.sort((a, b) => b.spentAt.compareTo(a.spentAt));
    }
    _refresh();
  }

  void replacePayments(List<RoomPayment> payments) {
    _payments = _group(payments, (payment) => payment.cycleId);
    _refresh();
  }

  void replaceCycles(List<RoomCycle> cycles) {
    _cycles = {for (final cycle in cycles) cycle.id: cycle};
    _refresh();
  }

  void _refresh() {
    _available = {
      ..._months.keys,
      ..._payments.keys,
      for (final c in _cycles.values)
        if (_booked.containsKey(c.id) ||
            c.openingBalancesPaise.values.any((v) => v != 0))
          c.id,
    };
    _ids = List.unmodifiable(
      _available.toList()..sort((a, b) => b.compareTo(a)),
    );
    _reports.removeWhere(
      (id, report) =>
          !_available.contains(id) ||
          !_same(report.summary.expenses, _months[id]?.expenses ?? const []) ||
          !_same(report.ledger.expenses, _booked[id] ?? const []) ||
          !_same(report.ledger.payments, _payments[id] ?? const []) ||
          report.ledger.cycle != _cycles[id],
    );
  }

  bool updateMembers(List<RoomMember> members) {
    if (_same(members, _members)) return false;
    _members = members;
    _reports.clear();
    return true;
  }

  static bool _same<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
