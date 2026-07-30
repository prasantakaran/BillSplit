import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/room_expense.dart';
import '../../domain/money.dart';

/// The in-progress room expense, mirroring [BillFlowState] for the bill flow.
///
/// Quick-add keeps a single [amount] split across [participantUids]. Turning
/// on [itemMode] switches to per-item lines, each with its own participants —
/// that is what expresses "everyone shared the yoghurt, one person had the
/// milk" without splitting the trip into two entries.
class RoomExpenseDraft extends ChangeNotifier {
  static const Uuid _uuid = Uuid();

  String _roomId = '';
  String _cycleId = '';
  List<String> _memberUids = const [];

  DateTime _spentAt = DateTime.now();
  String _payerUid = '';
  String _description = '';
  int _amountPaise = 0;
  List<String> _participantUids = [];
  List<RoomExpenseItem> _items = [];
  bool _itemMode = false;
  RoomExpenseSource _source = RoomExpenseSource.manual;

  String get roomId => _roomId;
  String get cycleId => _cycleId;
  List<String> get memberUids => List.unmodifiable(_memberUids);

  DateTime get spentAt => _spentAt;
  String get payerUid => _payerUid;
  String get description => _description;
  int get amountPaise => _amountPaise;
  List<String> get participantUids => List.unmodifiable(_participantUids);
  List<RoomExpenseItem> get items => List.unmodifiable(_items);
  bool get itemMode => _itemMode;
  RoomExpenseSource get source => _source;

  int get itemsSubtotalPaise =>
      _items.fold(0, (sum, item) => sum + item.amountPaise);

  /// What the expense will actually cost — the item sum in item mode.
  int get totalPaise => _itemMode ? itemsSubtotalPaise : _amountPaise;

  bool get hasItems => _items.isNotEmpty;

  /// True when every item has at least one person on it, so nothing is
  /// charged to nobody.
  bool get allItemsAssigned =>
      _items.isNotEmpty && _items.every((i) => i.participantUids.isNotEmpty);

  bool get isValid {
    if (_payerUid.isEmpty || totalPaise <= 0) {
      return false;
    }
    return _itemMode ? allItemsAssigned : _participantUids.isNotEmpty;
  }

  /// Why [isValid] is false, for the disabled-button hint.
  String? get validationMessage {
    if (_payerUid.isEmpty) {
      return 'Choose who paid.';
    }
    if (totalPaise <= 0) {
      return _itemMode
          ? 'Add at least one item with an amount.'
          : 'Enter an amount.';
    }
    if (_itemMode && !allItemsAssigned) {
      return 'Every item needs at least one person.';
    }
    if (!_itemMode && _participantUids.isEmpty) {
      return 'Choose who shares this.';
    }
    return null;
  }

  void startNewExpense({
    required String roomId,
    required String cycleId,
    required List<String> memberUids,
    required String payerUid,
  }) {
    _roomId = roomId;
    _cycleId = cycleId;
    _memberUids = memberUids;
    _spentAt = DateTime.now();
    _payerUid = payerUid;
    _description = '';
    _amountPaise = 0;
    // Everyone shares by default; the user narrows it down.
    _participantUids = List<String>.of(memberUids);
    _items = [];
    _itemMode = false;
    _source = RoomExpenseSource.manual;
    notifyListeners();
  }

  void setDate(DateTime date) {
    _spentAt = date;
    notifyListeners();
  }

  void setPayer(String uid) {
    _payerUid = uid;
    notifyListeners();
  }

  void setDescription(String value) {
    _description = value.trim();
    // No notify: the text field already holds this and nothing else renders
    // it while editing.
  }

  void setAmount(double rupees) {
    _amountPaise = Money.toPaise(rupees);
    notifyListeners();
  }

  void toggleParticipant(String uid) {
    final List<String> next = List<String>.of(_participantUids);
    next.contains(uid) ? next.remove(uid) : next.add(uid);
    _participantUids = next;
    notifyListeners();
  }

  void setItemMode(bool enabled) {
    _itemMode = enabled;
    // Opening item mode with nothing in it leaves a dead screen, so seed the
    // first row and carry the amount already typed onto it.
    if (enabled && _items.isEmpty) {
      _items = [
        RoomExpenseItem(
          id: _uuid.v4(),
          name: '',
          amountPaise: _amountPaise,
          participantUids: List<String>.of(_participantUids),
        ),
      ];
    }
    notifyListeners();
  }

  void addItem({String name = '', int amountPaise = 0}) {
    _items = List<RoomExpenseItem>.of(_items)
      ..add(
        RoomExpenseItem(
          id: _uuid.v4(),
          name: name,
          amountPaise: amountPaise,
          participantUids: List<String>.of(_participantUids),
        ),
      );
    notifyListeners();
  }

  void updateItem(String id, {String? name, double? amount}) {
    final int index = _items.indexWhere((item) => item.id == id);
    if (index == -1) {
      return;
    }
    final List<RoomExpenseItem> next = List<RoomExpenseItem>.of(_items);
    next[index] = next[index].copyWith(
      name: name,
      amountPaise: amount == null ? null : Money.toPaise(amount),
    );
    _items = next;
    notifyListeners();
  }

  void removeItem(String id) {
    _items = List<RoomExpenseItem>.of(_items)
      ..removeWhere((item) => item.id == id);
    notifyListeners();
  }

  void toggleItemParticipant(String itemId, String uid) {
    final int index = _items.indexWhere((item) => item.id == itemId);
    if (index == -1) {
      return;
    }
    final RoomExpenseItem item = _items[index];
    final List<String> participants = List<String>.of(item.participantUids);
    participants.contains(uid)
        ? participants.remove(uid)
        : participants.add(uid);

    final List<RoomExpenseItem> next = List<RoomExpenseItem>.of(_items);
    next[index] = item.copyWith(participantUids: participants);
    _items = next;
    notifyListeners();
  }

  /// Materialises the draft. Callers should check [isValid] first.
  RoomExpense toExpense({required String createdByUid}) {
    final String fallbackDescription = _itemMode && _items.isNotEmpty
        ? _items.map((i) => i.name.trim()).where((n) => n.isNotEmpty).join(', ')
        : '';

    return RoomExpense(
      id: _uuid.v4(),
      cycleId: _cycleId,
      spentAt: _spentAt,
      payerUid: _payerUid,
      description: _description.isNotEmpty
          ? _description
          : (fallbackDescription.isNotEmpty ? fallbackDescription : 'Expense'),
      amountPaise: totalPaise,
      participantUids: _itemMode ? const [] : _participantUids,
      items: _itemMode ? _items : const [],
      source: _source,
      createdByUid: createdByUid,
    );
  }

  void reset() {
    _roomId = '';
    _cycleId = '';
    _memberUids = const [];
    _spentAt = DateTime.now();
    _payerUid = '';
    _description = '';
    _amountPaise = 0;
    _participantUids = [];
    _items = [];
    _itemMode = false;
    _source = RoomExpenseSource.manual;
    notifyListeners();
  }
}
