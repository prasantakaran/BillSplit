import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../../core/exceptions/data_exception.dart';
import '../../../expenses/domain/models/room_expense.dart';
import '../../../expenses/domain/repositories/room_expenses_repository.dart';
import '../../../membership/domain/models/room.dart';
import '../../../membership/domain/models/room_member.dart';
import '../../../membership/domain/repositories/rooms_repository.dart';
import '../../../settlements/domain/models/room_cycle.dart';
import '../../../settlements/domain/models/room_payment.dart';
import '../../../settlements/domain/repositories/room_cycles_repository.dart';
import '../../../settlements/domain/services/payment_ledger.dart';
import '../../../shared/domain/cycle_id.dart';

/// Coordinates the current room, roster, expenses, cycle and payments.
/// Only changes to the settlement inputs invalidate the current ledger.
class RoomBoardState extends ChangeNotifier {
  RoomBoardState({
    required RoomsRepository roomsRepository,
    required RoomExpensesRepository expensesRepository,
    required RoomCyclesRepository cyclesRepository,
    required this.roomId,
    DateTime? now,
  }) : _rooms = roomsRepository,
       _expenses = expensesRepository,
       _cycles = cyclesRepository,
       _cycleId = CycleId.forDate(now ?? DateTime.now()) {
    _start();
  }

  final RoomsRepository _rooms;
  final RoomExpensesRepository _expenses;
  final RoomCyclesRepository _cycles;

  final String roomId;
  final String _cycleId;

  StreamSubscription<Room?>? _roomSub;
  StreamSubscription<List<RoomMember>>? _membersSub;
  StreamSubscription<List<RoomExpense>>? _expensesSub;
  StreamSubscription<List<RoomPayment>>? _paymentsSub;
  StreamSubscription<RoomCycle?>? _cycleSub;

  bool _disposed = false;

  Room? _room;
  List<RoomMember> _members = const [];
  Map<String, String> _memberNames = const {};
  List<RoomExpense> _expenseList = const [];
  List<RoomPayment> _paymentList = const [];
  RoomCycle? _cycle;

  bool _isLoading = true;
  String? _error;
  late PaymentLedger _ledger = _newLedger();

  String get cycleId => _cycleId;
  String get cycleLabel => CycleId.label(_cycleId);
  Room? get room => _room;
  List<RoomMember> get members => _members;
  List<RoomMember> get activeMembers =>
      _members.where((m) => m.isActive).toList();
  List<RoomExpense> get expenses => _expenseList;
  PaymentLedger get ledger => _ledger;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> deleteExpense(RoomExpense expense) =>
      _expenses.deleteExpense(roomId: roomId, expense: expense);

  String displayNameOf(String uid) => _memberNames[uid] ?? 'Someone';

  void _start() {
    _roomSub = _rooms.watchRoom(roomId).listen((room) {
      _room = room;
      _isLoading = false;
      notifyListeners();
    }, onError: _fail);

    _membersSub = _rooms.watchMembers(roomId).listen((members) {
      _members = members;
      _memberNames = {
        for (final member in members) member.uid: member.displayName,
      };
      _recompute();
    }, onError: _fail);

    _expensesSub = _expenses
        .watchExpenses(roomId: roomId, cycleId: _cycleId)
        .listen((expenses) {
          _expenseList = expenses;
          _recompute();
        }, onError: _fail);

    _paymentsSub = _cycles
        .watchPayments(roomId: roomId, cycleId: _cycleId)
        .listen((payments) {
          _paymentList = payments;
          _recompute();
        }, onError: _fail);

    unawaited(_openCycle());
  }

  /// Creates this month's cycle the first time anyone opens the room in it,
  /// then keeps watching it.
  Future<void> _openCycle() async {
    try {
      await _cycles.ensureCurrentCycle(roomId: roomId, cycleId: _cycleId);
    } on DataException catch (e) {
      _fail(e);
      return;
    }
    // The screen can be popped while this await is in flight.
    if (_disposed) {
      return;
    }

    _cycleSub = _cycles.watchCycle(roomId: roomId, cycleId: _cycleId).listen((
      cycle,
    ) {
      _cycle = cycle;
      _recompute();
    }, onError: _fail);
  }

  void _fail(Object error) {
    if (_disposed) {
      return;
    }
    _isLoading = false;
    _error = error is DataException ? error.message : error.toString();
    notifyListeners();
  }

  void _recompute() {
    if (_disposed) {
      return;
    }
    _ledger = _newLedger();
    notifyListeners();
  }

  PaymentLedger _newLedger() => PaymentLedger(
    cycleId: _cycleId,
    members: _members,
    expenses: _expenseList,
    payments: _paymentList,
    cycle: _cycle,
  );

  @override
  void dispose() {
    _disposed = true;
    _roomSub?.cancel();
    _membersSub?.cancel();
    _expensesSub?.cancel();
    _paymentsSub?.cancel();
    _cycleSub?.cancel();
    super.dispose();
  }
}
