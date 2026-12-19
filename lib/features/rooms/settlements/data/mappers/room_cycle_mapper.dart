import '../../domain/models/room_cycle.dart';
import 'settlement_transfer_mapper.dart';

extension RoomCycleMapper on RoomCycle {
  static RoomCycle fromMap(String id, Map<String, dynamic> map) {
    final num? closedAtMillis = map['closedAtMillis'] as num?;
    return RoomCycle(
      id: id,
      status: RoomCycleStatus.fromName(map['status'] as String?),
      startAt: DateTime.fromMillisecondsSinceEpoch(
        (map['startAtMillis'] as num? ?? 0).toInt(),
      ),
      endAt: DateTime.fromMillisecondsSinceEpoch(
        (map['endAtMillis'] as num? ?? 0).toInt(),
      ),
      openingBalancesPaise: _balances(map['openingBalancesPaise']),
      closingBalancesPaise: _balances(map['closingBalancesPaise']),
      transfers: (map['transfers'] as List? ?? const [])
          .map(
            (t) => SettlementTransferMapper.fromMap(
              Map<String, dynamic>.from(t as Map),
            ),
          )
          .toList(),
      totalSpentPaise: (map['totalSpentPaise'] as num? ?? 0).toInt(),
      closedAt: closedAtMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(closedAtMillis.toInt()),
      closedByUid: map['closedByUid'] as String?,
    );
  }

  /// Firestore hands back whole numbers as `int` and anything fractional as
  /// `double`, so a balance map has to be read through `num`.
  static Map<String, int> _balances(Object? raw) {
    if (raw is! Map) {
      return const {};
    }
    return {
      for (final MapEntry<Object?, Object?> entry in raw.entries)
        entry.key.toString(): (entry.value as num? ?? 0).toInt(),
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'status': status.name,
      'startAtMillis': startAt.millisecondsSinceEpoch,
      'endAtMillis': endAt.millisecondsSinceEpoch,
      'openingBalancesPaise': openingBalancesPaise,
      'closingBalancesPaise': closingBalancesPaise,
      'transfers': transfers.map((t) => t.toMap()).toList(),
      'totalSpentPaise': totalSpentPaise,
      if (closedAt != null) 'closedAtMillis': closedAt!.millisecondsSinceEpoch,
      if (closedByUid != null) 'closedByUid': closedByUid,
    };
  }
}
