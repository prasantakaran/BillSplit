import 'package:equatable/equatable.dart';

/// Where an expense came from, so the UI can label it and recurring charges
/// can be matched back to their template.
enum RoomExpenseSource {
  manual,
  scan,
  recurring;

  static RoomExpenseSource fromName(String? name) {
    for (final RoomExpenseSource source in RoomExpenseSource.values) {
      if (source.name == name) {
        return source;
      }
    }
    return RoomExpenseSource.manual;
  }
}

/// One line of a shopping trip — "dudh 10" — with its own participants.
///
/// An item whose [participantUids] is a single person is how the WhatsApp
/// "only dudh = 10" case is expressed: everyone shares the yoghurt, one
/// person drank the milk.
class RoomExpenseItem extends Equatable {
  final String id;
  final String name;
  final int amountPaise;

  /// Empty means "inherit the expense's participants".
  final List<String> participantUids;

  const RoomExpenseItem({
    required this.id,
    required this.name,
    required this.amountPaise,
    this.participantUids = const [],
  });

  @override
  List<Object?> get props => [id, name, amountPaise, participantUids];

  RoomExpenseItem copyWith({
    String? name,
    int? amountPaise,
    List<String>? participantUids,
  }) {
    return RoomExpenseItem(
      id: id,
      name: name ?? this.name,
      amountPaise: amountPaise ?? this.amountPaise,
      participantUids: participantUids ?? this.participantUids,
    );
  }
}

/// Something one member paid for on behalf of the room.
class RoomExpense extends Equatable {
  final String id;
  final String cycleId;
  final DateTime spentAt;

  /// Who actually handed over the money.
  final String payerUid;

  final String description;

  /// The expense total. When [items] is non-empty this is kept in sync with
  /// their sum; [totalPaise] is what callers should read.
  final int amountPaise;

  /// Empty means "everyone active in the room".
  final List<String> participantUids;

  /// Empty means a flat split of [amountPaise].
  final List<RoomExpenseItem> items;

  final RoomExpenseSource source;
  final String? recurringChargeId;
  final String createdByUid;

  const RoomExpense({
    required this.id,
    required this.cycleId,
    required this.spentAt,
    required this.payerUid,
    required this.description,
    required this.amountPaise,
    required this.createdByUid,
    this.participantUids = const [],
    this.items = const [],
    this.source = RoomExpenseSource.manual,
    this.recurringChargeId,
  });

  /// The authoritative total.
  ///
  /// Itemised expenses derive it from the items so the amount charged to
  /// people can never drift from the amount credited to the payer — that
  /// equality is what keeps every member's balance summing to zero.
  int get totalPaise => items.isEmpty
      ? amountPaise
      : items.fold(0, (sum, item) => sum + item.amountPaise);

  bool get isItemised => items.isNotEmpty;

  @override
  List<Object?> get props => [
    id,
    cycleId,
    spentAt,
    payerUid,
    description,
    amountPaise,
    participantUids,
    items,
    source,
    recurringChargeId,
    createdByUid,
  ];

  RoomExpense copyWith({
    DateTime? spentAt,
    String? payerUid,
    String? description,
    int? amountPaise,
    List<String>? participantUids,
    List<RoomExpenseItem>? items,
  }) {
    return RoomExpense(
      id: id,
      cycleId: cycleId,
      spentAt: spentAt ?? this.spentAt,
      payerUid: payerUid ?? this.payerUid,
      description: description ?? this.description,
      amountPaise: amountPaise ?? this.amountPaise,
      participantUids: participantUids ?? this.participantUids,
      items: items ?? this.items,
      source: source,
      recurringChargeId: recurringChargeId,
      createdByUid: createdByUid,
    );
  }
}
