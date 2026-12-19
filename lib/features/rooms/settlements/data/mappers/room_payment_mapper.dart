import '../../domain/models/room_payment.dart';

extension RoomPaymentMapper on RoomPayment {
  static RoomPayment fromMap(String id, Map<String, dynamic> map) {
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
