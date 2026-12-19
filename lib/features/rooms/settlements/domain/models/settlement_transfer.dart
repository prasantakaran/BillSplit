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

  @override
  List<Object?> get props => [fromUid, toUid, amountPaise];
}
