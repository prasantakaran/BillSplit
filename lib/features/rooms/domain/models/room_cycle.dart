import 'package:equatable/equatable.dart';

import 'settlement_transfer.dart';

enum RoomCycleStatus {
  open,
  closed;

  static RoomCycleStatus fromName(String? name) {
    for (final RoomCycleStatus status in RoomCycleStatus.values) {
      if (status.name == name) {
        return status;
      }
    }
    return RoomCycleStatus.open;
  }
}

/// One month of a room's ledger.
///
/// A closed cycle is immutable and carries the balances the next cycle opens
/// with, which is what makes "Sayak age pass = 95" auditable rather than a
/// number someone remembered.
class RoomCycle extends Equatable {
  /// Also the Firestore document id, in `'YYYY-MM'` form.
  final String id;

  final RoomCycleStatus status;
  final DateTime startAt;
  final DateTime endAt;

  /// Carried forward from the previous cycle's closing net.
  final Map<String, int> openingBalancesPaise;

  /// Written when the cycle closes; empty while open.
  final Map<String, int> closingBalancesPaise;

  /// The settle-up instructions recorded at close.
  final List<SettlementTransfer> transfers;

  final int totalSpentPaise;
  final DateTime? closedAt;
  final String? closedByUid;

  const RoomCycle({
    required this.id,
    required this.status,
    required this.startAt,
    required this.endAt,
    this.openingBalancesPaise = const {},
    this.closingBalancesPaise = const {},
    this.transfers = const [],
    this.totalSpentPaise = 0,
    this.closedAt,
    this.closedByUid,
  });

  bool get isOpen => status == RoomCycleStatus.open;

  factory RoomCycle.fromMap(String id, Map<String, dynamic> map) {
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
      transfers:
          (map['transfers'] as List? ?? const [])
              .map(
                (t) => SettlementTransfer.fromMap(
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

  @override
  List<Object?> get props => [
    id,
    status,
    startAt,
    endAt,
    openingBalancesPaise,
    closingBalancesPaise,
    transfers,
    totalSpentPaise,
    closedAt,
    closedByUid,
  ];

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
