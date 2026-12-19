import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/exceptions/data_exception.dart';
import '../../domain/cycle_id.dart';
import '../../domain/models/room.dart';
import '../../domain/models/room_cycle.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/models/room_member.dart';
import '../../domain/models/room_payment.dart';
import '../../domain/repositories/room_cycles_repository.dart';
import '../../domain/repositories/room_expenses_repository.dart';
import '../../domain/repositories/rooms_repository.dart';
import '../../domain/services/room_settlement_calculator.dart';
import '../../domain/services/payment_ledger.dart';

/// Holds everything one room's detail screen needs, recomputing balances
/// whenever any of its four streams ticks.
///
/// The balances view needs members, expenses, the cycle and payments
/// *together* before the calculator can run. Nesting four StreamBuilders is
/// unreadable and combining them would mean a new dependency, so this
/// subscribes once and exposes a single settled view of the room.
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
  List<RoomPayment> get payments => _paymentList;
  RoomCycle? get cycle => _cycle;
  PaymentLedger get ledger => _ledger;
  CycleSettlementResult get result => ledger.result;
  bool get isLoading => _isLoading;
  String? get error => _error;

  String displayNameOf(String uid) {
    for (final RoomMember member in _members) {
      if (member.uid == uid) {
        return member.displayName;
      }
    }
    return 'Someone';
  }

  void _start() {
    _roomSub = _rooms.watchRoom(roomId).listen((room) {
      _room = room;
      _isLoading = false;
      _recompute();
    }, onError: _fail);

    _membersSub = _rooms.watchMembers(roomId).listen((members) {
      _members = members;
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
