import '../../domain/models/room_expense.dart';

extension RoomExpenseItemMapper on RoomExpenseItem {
  static RoomExpenseItem fromMap(Map<String, dynamic> map) {
    return RoomExpenseItem(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      amountPaise: (map['amountPaise'] as num? ?? 0).toInt(),
      participantUids: List<String>.from(
        map['participantUids'] as List? ?? const [],
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amountPaise': amountPaise,
      'participantUids': participantUids,
    };
  }
}

extension RoomExpenseMapper on RoomExpense {
  static RoomExpense fromMap(String id, Map<String, dynamic> map) {
    return RoomExpense(
      id: id,
      cycleId: map['cycleId'] as String? ?? '',
      spentAt: DateTime.fromMillisecondsSinceEpoch(
        (map['spentAtMillis'] as num? ?? 0).toInt(),
      ),
      payerUid: map['payerUid'] as String? ?? '',
      description: map['description'] as String? ?? '',
      amountPaise: (map['amountPaise'] as num? ?? 0).toInt(),
      participantUids: List<String>.from(
        map['participantUids'] as List? ?? const [],
      ),
      items: (map['items'] as List? ?? const [])
          .map(
            (item) => RoomExpenseItemMapper.fromMap(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      source: RoomExpenseSource.fromName(map['source'] as String?),
      recurringChargeId: map['recurringChargeId'] as String?,
      createdByUid: map['createdByUid'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'cycleId': cycleId,
      'spentAtMillis': spentAt.millisecondsSinceEpoch,
      'payerUid': payerUid,
      'description': description,
      'amountPaise': totalPaise,
      'participantUids': participantUids,
      'items': items.map((item) => item.toMap()).toList(),
      'source': source.name,
      if (recurringChargeId != null) 'recurringChargeId': recurringChargeId,
      'createdByUid': createdByUid,
    };
  }
}
