import 'package:equatable/equatable.dart';

/// "X pays Y ₹Z" — one instruction in the shortest set of payments that
/// clears a cycle.
///
/// Unlike [Settlement] in the bill flow, this has two ends: the signed-in
/// user may be either the sender or the receiver.
class SettlementTransfer extends Equatable {
  final String fromUid;
  final String toUid;
  final int amountPaise;

  const SettlementTransfer({
    required this.fromUid,
    required this.toUid,
    required this.amountPaise,
  });

  factory SettlementTransfer.fromMap(Map<String, dynamic> map) {
    return SettlementTransfer(
      fromUid: map['fromUid'] as String? ?? '',
      toUid: map['toUid'] as String? ?? '',
      amountPaise: (map['amountPaise'] as num? ?? 0).toInt(),
    );
  }

  @override
  List<Object?> get props => [fromUid, toUid, amountPaise];

  Map<String, dynamic> toMap() {
    return {'fromUid': fromUid, 'toUid': toUid, 'amountPaise': amountPaise};
  }
}
