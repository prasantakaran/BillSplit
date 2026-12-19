import 'package:equatable/equatable.dart';

enum PaymentMethod {
  cash('Cash'),
  upi('UPI'),
  other('Other');

  const PaymentMethod(this.label);
  final String label;
}

/// Money actually handed from one member to another to settle up.
///
/// [cycleId] is stamped from the room's open cycle when the payment is
/// recorded rather than derived from [paidAt], so a payment made after a
/// cycle closes reduces the carried-forward balance instead of trying to
/// change a closed cycle.
class RoomPayment extends Equatable {
  final String id;
  final String cycleId;
  final String fromUid;
  final String toUid;
  final int amountPaise;
  final DateTime paidAt;
  final String? note;
  final PaymentMethod method;
  final String? reversalOf;
  bool get isReversal => reversalOf != null;
  int get signedPaise => isReversal ? -amountPaise : amountPaise;

  const RoomPayment({
    required this.id,
    required this.cycleId,
    required this.fromUid,
    required this.toUid,
    required this.amountPaise,
    required this.paidAt,
    this.note,
    this.method = PaymentMethod.other,
    this.reversalOf,
  });

  @override
  List<Object?> get props => [
    id,
    cycleId,
    fromUid,
    toUid,
    amountPaise,
    paidAt,
    note,
    method,
    reversalOf,
  ];
}
