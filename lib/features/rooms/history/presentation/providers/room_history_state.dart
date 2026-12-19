import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../expenses/domain/models/room_expense.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../settlements/domain/models/room_cycle.dart';
import '../../../settlements/domain/models/room_payment.dart';
import '../../domain/services/history_index.dart';
import '../../domain/services/month_report.dart';

/// The overview and month routes share one subscription. Filtering, expanding
/// a day or switching tabs never re-queries Firestore.
class RoomHistoryState extends ChangeNotifier {
  RoomHistoryState(
    Stream<List<RoomExpense>> expenses,
    List<RoomMember> members, {
    this.roomId = '',
    Stream<List<RoomPayment>>? payments,
    Stream<List<RoomCycle>>? cycles,
  }) : _index = HistoryIndex(members) {
    _listen(expenses, _index.replaceExpenses);
    if (payments != null) _listen(payments, _index.replacePayments);
    if (cycles != null) _listen(cycles, _index.replaceCycles);
  }

  final HistoryIndex _index;
  final String roomId;
  final _subscriptions = <StreamSubscription<Object>>[];
  final _waiting = <int>{};
  final _errors = <int>{};
  VoidCallback? _stopMemberUpdates;
  bool get loading => _waiting.isNotEmpty;
  bool get hasError => _errors.isNotEmpty;
  List<String> get ids => _index.ids;
  int? previousTotal(String id) => _index.previousTotal(id);
  MonthReport? report(String id) => _index.report(id);

  /// Use the already active member subscription, even under a nested route.
  void bindMembers(Listenable source, List<RoomMember> Function() read) {
    _stopMemberUpdates?.call();
    void sync() => updateMembers(read());
    source.addListener(sync);
    _stopMemberUpdates = () => source.removeListener(sync);
    sync();
  }

  void updateMembers(List<RoomMember> members) {
    if (_index.updateMembers(members)) notifyListeners();
  }

  void _listen<T>(Stream<List<T>> stream, void Function(List<T>) apply) {
    final index = _subscriptions.length;
    _waiting.add(index);
    _subscriptions.add(
      stream.listen(
        (rows) {
          apply(rows);
          _waiting.remove(index);
          _errors.remove(index);
          notifyListeners();
        },
        onError: (Object _) {
          _errors.add(index);
          notifyListeners();
        },
      ),
    );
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
