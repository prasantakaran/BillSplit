import '../../domain/services/payment_ledger.dart';

extension PaymentRequestMapper on PaymentRequest {
  Map<String, dynamic> toMap(String roomId) => {
    'roomId': roomId,
    'cycleId': cycleId,
    'fromUid': fromUid,
    'toUid': toUid,
    'amountPaise': amountPaise,
    'expectedPaise': expectedPaise,
    'expectedCount': expectedCount,
    'method': method.name,
    'note': note,
    'reversalOf': reversalOf ?? '',
  };

  static PaymentOutcome outcome(String? status) => switch (status) {
    'confirmed' => PaymentOutcome.confirmed,
    'changed' => PaymentOutcome.changed,
    null => PaymentOutcome.queued,
    _ => PaymentOutcome.rejected,
  };
}
