import 'package:equatable/equatable.dart';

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

  const RoomPayment({
    required this.id,
    required this.cycleId,
    required this.fromUid,
    required this.toUid,
    required this.amountPaise,
    required this.paidAt,
    this.note,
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
  ];

  Map<String, dynamic> toMap() {
    return {
      'cycleId': cycleId,
      'fromUid': fromUid,
      'toUid': toUid,
      'amountPaise': amountPaise,
      'paidAtMillis': paidAt.millisecondsSinceEpoch,
      if (note != null) 'note': note,
    };
  }
}
