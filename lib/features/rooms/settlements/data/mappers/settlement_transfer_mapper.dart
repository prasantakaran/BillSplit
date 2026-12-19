import '../../domain/models/settlement_transfer.dart';

extension SettlementTransferMapper on SettlementTransfer {
  static SettlementTransfer fromMap(Map<String, dynamic> map) {
    return SettlementTransfer(
      fromUid: map['fromUid'] as String? ?? '',
      toUid: map['toUid'] as String? ?? '',
      amountPaise: (map['amountPaise'] as num? ?? 0).toInt(),
    );
  }

  Map<String, dynamic> toMap() {
    return {'fromUid': fromUid, 'toUid': toUid, 'amountPaise': amountPaise};
  }
}
