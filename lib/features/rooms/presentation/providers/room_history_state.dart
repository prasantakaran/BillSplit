import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/cycle_id.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/models/room_member.dart';
import '../../domain/models/room_cycle.dart';
import '../../domain/models/room_payment.dart';
import '../../domain/repositories/room_cycles_repository.dart';
import '../../domain/services/month_report.dart';
import '../../domain/services/monthly_history.dart';
import '../../domain/services/payment_ledger.dart';
import 'room_board_state.dart';

/// The overview and month routes share one subscription. Filtering, expanding
/// a day or switching tabs never re-queries Firestore.
class RoomHistoryState extends ChangeNotifier {
  /// Listen at the source of member changes. A month may be open on another
  /// route, where notifying during the room's build would be unsafe.
  factory RoomHistoryState.forBoard(
    Stream<List<RoomExpense>> expenses,
    RoomBoardState board,
    RoomCyclesRepository repository,
  ) {
    final state = RoomHistoryState(
      expenses,
      board.members,
      roomId: board.roomId,
      payments: repository.watchAllPayments(board.roomId),
      cycles: repository.watchAllCycles(board.roomId),
    );
    void syncMembers() => state.updateMembers(board.members);
    board.addListener(syncMembers);
    state._stopMemberUpdates = () => board.removeListener(syncMembers);
    return state;
  }

  RoomHistoryState(
    Stream<List<RoomExpense>> expenses,
    List<RoomMember> members, {
    this.roomId = '',
    Stream<List<RoomPayment>>? payments,
    Stream<List<RoomCycle>>? cycles,
  }) : _members = members {
    _listen(expenses, _onExpenses);
    if (payments != null) {
      _listen(payments, (rows) => _payments = _group(rows, (p) => p.cycleId));
    }
    if (cycles != null) {
      _listen(
        cycles,
        (rows) => _cycles = {for (final cycle in rows) cycle.id: cycle},
      );
    }
  }

  final String roomId;
  final _subscriptions = <StreamSubscription<Object>>[];
  final _waiting = <int>{};
  final _errors = <int>{};
  Map<String, List<RoomExpense>> _booked = {};
  Map<String, List<RoomPayment>> _payments = {};
  Map<String, RoomCycle> _cycles = {};
  VoidCallback? _stopMemberUpdates;
  List<RoomMember> _members;
  Map<String, MonthSummary> _months = {};
  final _reports = <String, MonthReport>{};
  List<String> _ids = const [];

  List<String> get ids => _ids;
  bool get loading => _waiting.isNotEmpty;
  bool get hasError => _errors.isNotEmpty;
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
          expenses: listEquals(charges, summary.expenses)
              ? summary.expenses
              : charges,
          payments: _payments[id] ?? const [],
        ),
      );
    });
  }

  Set<String> _available = {};

  void _listen<T>(Stream<List<T>> stream, void Function(List<T>) apply) {
    final index = _subscriptions.length;
    _waiting.add(index);
    _subscriptions.add(
      stream.listen(
        (rows) {
          apply(rows);
          _waiting.remove(index);
          _errors.remove(index);
          _refresh();
        },
        onError: (Object _) {
          _errors.add(index);
          notifyListeners();
        },
      ),
    );
  }

  Map<String, List<T>> _group<T>(List<T> rows, String Function(T) key) {
    final result = <String, List<T>>{};
    for (final row in rows) {
      result.putIfAbsent(key(row), () => []).add(row);
    }
    return result;
  }

  void _onExpenses(List<RoomExpense> expenses) {
    final grouped = MonthlyHistory.group(expenses);
    _months = {for (final month in grouped) month.cycleId: month};
    _booked = _group(expenses, (e) => e.cycleId);
    for (final charges in _booked.values) {
      charges.sort((a, b) => b.spentAt.compareTo(a.spentAt));
    }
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
          !listEquals(
            report.summary.expenses,
            _months[id]?.expenses ?? const [],
          ) ||
          !listEquals(report.ledger.expenses, _booked[id] ?? const []) ||
          !listEquals(report.ledger.payments, _payments[id] ?? const []) ||
          report.ledger.cycle != _cycles[id],
    );
    notifyListeners();
  }

  void updateMembers(List<RoomMember> members) {
    if (listEquals(members, _members)) return;
    _members = members;
    _reports.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _stopMemberUpdates?.call();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }
}
