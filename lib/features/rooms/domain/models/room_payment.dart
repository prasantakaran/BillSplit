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

  factory RoomPayment.fromMap(String id, Map<String, dynamic> map) {
    return RoomPayment(
      id: id,
      cycleId: map['cycleId'] as String? ?? '',
      fromUid: map['fromUid'] as String? ?? '',
      toUid: map['toUid'] as String? ?? '',
      amountPaise: (map['amountPaise'] as num? ?? 0).toInt(),
      paidAt: DateTime.fromMillisecondsSinceEpoch(
        (map['paidAtMillis'] as num? ?? 0).toInt(),
      ),
      note: map['note'] as String?,
      method: PaymentMethod.values.firstWhere(
        (value) => value.name == map['method'],
        orElse: () => PaymentMethod.other,
      ),
      reversalOf: map['reversalOf'] as String?,
    );
  }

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

  Map<String, dynamic> toMap() {
    return {
      'cycleId': cycleId,
      'fromUid': fromUid,
      'toUid': toUid,
      'amountPaise': amountPaise,
      'paidAtMillis': paidAt.millisecondsSinceEpoch,
      if (note != null) 'note': note,
      'method': method.name,
      if (reversalOf != null) 'reversalOf': reversalOf,
    };
  }
}
