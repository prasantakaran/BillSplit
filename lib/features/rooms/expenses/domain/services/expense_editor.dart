import '../../../shared/domain/money.dart';
import '../models/room_expense.dart';
import '../repositories/room_expenses_repository.dart';

enum DraftProblem { missingPayer, missingPrice, unassigned }

/// Edits one room expense, keeping the original identity and author on save.
/// Each mutation replaces its item list before notifying the form.
abstract class ExpenseEditor {
  ExpenseEditor({
    required String Function() nextId,
    required DateTime Function() now,
  }) : _nextId = nextId,
       _now = now,
       _spentAt = now();

  final String Function() _nextId;
  final DateTime Function() _now;

  /// The presentation adapter decides how to publish a change.
  void onChanged();

  String _roomId = '';
  String _cycleId = '';
  List<String> _memberUids = const [];

  DateTime _spentAt;
  String _payerUid = '';
  List<RoomExpenseItem> _items = [];
  RoomExpenseSource _source = RoomExpenseSource.manual;

  /// Who gets pre-ticked on a newly added row — everyone, by default.

  /// The entry being corrected, when the draft was opened from one that is
  /// already saved. Null while adding.
  RoomExpense? _editing;

  /// True when saving should replace an existing entry rather than add one.
  bool get isEditing => _editing != null;

  String get roomId => _roomId;
  String get cycleId => _cycleId;
  List<String> get memberUids => _memberUids;

  DateTime get spentAt => _spentAt;
  String get payerUid => _payerUid;
  List<RoomExpenseItem> get items => List.unmodifiable(_items);
  RoomExpenseSource get source => _source;

  int get totalPaise => _items.fold(0, (sum, item) => sum + item.amountPaise);

  bool get hasItems => _items.isNotEmpty;

  /// True when every item has at least one person on it, so no cost is
  /// charged to nobody.
  bool get allItemsAssigned =>
      _items.isNotEmpty && _items.every((i) => i.participantUids.isNotEmpty);

  DraftProblem? get problem {
    if (_payerUid.isEmpty) return DraftProblem.missingPayer;
    if (totalPaise <= 0) return DraftProblem.missingPrice;
    if (!allItemsAssigned) return DraftProblem.unassigned;
    return null;
  }

  bool get isValid => problem == null;

  Future<void> save(RoomExpenseWriter writer, String createdByUid) {
    if (!isValid) throw StateError('Cannot save an incomplete expense.');
    final expense = toExpense(createdByUid: createdByUid);
    return isEditing
        ? writer.updateExpense(roomId: roomId, expense: expense)
        : writer.addExpense(roomId: roomId, expense: expense);
  }

  void startNewExpense({
    required String roomId,
    required String cycleId,
    required List<String> memberUids,
    required String payerUid,
  }) {
    _roomId = roomId;
    _cycleId = cycleId;
    _memberUids = List.unmodifiable(memberUids);
    _spentAt = _now();
    _payerUid = payerUid;
    _source = RoomExpenseSource.manual;
    _editing = null;
    // Open on a usable row rather than an empty screen.
    _items = [_newItem()];
    onChanged();
  }

  /// Loads an entry that is already saved back into the draft, so a wrong
  /// price or the wrong payer can be corrected.
  ///
  /// Everything that identifies the entry — its id, cycle, source, recurring
  /// link and original author — is held aside and put back by [toExpense], so
  /// a correction stays the same entry instead of becoming a second one.
  void startEditing({
    required String roomId,
    required List<String> memberUids,
    required RoomExpense expense,
  }) {
    _roomId = roomId;
    _cycleId = expense.cycleId;
    _memberUids = List.unmodifiable(memberUids);
    _spentAt = expense.spentAt;
    _payerUid = expense.payerUid;
    _source = expense.source;
    _editing = expense;

    // An expense-level participant list is what a row falls back to when it
    // names nobody, so spelling it out per row here keeps the split exactly
    // as it was while making every row independently editable.
    final List<String> inherited = expense.participantUids.isNotEmpty
        ? List<String>.of(expense.participantUids)
        : List<String>.of(memberUids);

    _items = expense.isItemised
        ? expense.items
              .map(
                (item) => item.participantUids.isEmpty
                    ? item.copyWith(participantUids: inherited)
                    : item.copyWith(
                        participantUids: List<String>.of(item.participantUids),
                      ),
              )
              .toList()
        // A flat expense has no rows to show, so it opens as a single row
        // holding the whole amount — the same split, now editable.
        : [
            RoomExpenseItem(
              id: _nextId(),
              name: expense.description,
              amountPaise: expense.totalPaise,
              participantUids: inherited,
            ),
          ];
    onChanged();
  }

  void setDate(DateTime date) {
    _spentAt = date;
    onChanged();
  }

  void setPayer(String uid) {
    _payerUid = uid;
    onChanged();
  }

  void addItem({String name = '', int amountPaise = 0}) {
    _items = List<RoomExpenseItem>.of(_items)
      ..add(_newItem(name: name, amountPaise: amountPaise));
    onChanged();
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
    onChanged();
  }

  void removeItem(String id) {
    _items = List<RoomExpenseItem>.of(_items)
      ..removeWhere((item) => item.id == id);
    onChanged();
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
    onChanged();
  }

  /// Materialises the draft. Callers should check [isValid] first.
  RoomExpense toExpense({required String createdByUid}) {
    // The date is the entry's identity; the description is a detail line
    // built from whatever the items were called.
    final String itemNames = _items
        .map((i) => i.name.trim())
        .where((n) => n.isNotEmpty)
        .join(', ');

    final RoomExpense? editing = _editing;
    if (editing != null) {
      // copyWith carries the identity fields over untouched, so the entry
      // keeps its id, cycle, source and the person who first recorded it.
      return editing.copyWith(
        spentAt: _spentAt,
        payerUid: _payerUid,
        description: itemNames,
        amountPaise: totalPaise,
        // Every row now names its own people, so an expense-level list would
        // only be a stale second opinion on the same split.
        participantUids: const [],
        items: _items,
      );
    }

    return RoomExpense(
      id: _nextId(),
      cycleId: _cycleId,
      spentAt: _spentAt,
      payerUid: _payerUid,
      description: itemNames,
      amountPaise: totalPaise,
      items: _items,
      source: _source,
      createdByUid: createdByUid,
    );
  }

  void reset() {
    _roomId = '';
    _cycleId = '';
    _memberUids = const [];
    _spentAt = _now();
    _payerUid = '';
    _items = [];
    _source = RoomExpenseSource.manual;
    _editing = null;
    onChanged();
  }

  RoomExpenseItem _newItem({String name = '', int amountPaise = 0}) {
    return RoomExpenseItem(
      id: _nextId(),
      name: name,
      amountPaise: amountPaise,
      participantUids: List<String>.of(_memberUids),
    );
  }
}
