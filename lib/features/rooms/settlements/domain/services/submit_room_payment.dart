import '../models/room_payment.dart';
import '../models/settlement_transfer.dart';
import '../repositories/room_cycles_repository.dart';
import 'payment_ledger.dart';

/// Posts a request against the exact ledger the user reviewed. Only the
/// confirmed payment stream is allowed to change the balance.
class SubmitRoomPayment {
  const SubmitRoomPayment(
    this._writer, {
    required this.roomId,
    required this.ledger,
    required this.myUid,
  });

  final PaymentWriter _writer;
  final String roomId;
  final PaymentLedger ledger;
  final String myUid;

  Future<PaymentOutcome> confirm(
    SettlementTransfer transfer,
    int amountPaise,
    PaymentMethod method,
    String note,
  ) => _writer.submitPayment(
    roomId: roomId,
    request: ledger.confirm(
      uid: myUid,
      transfer: transfer,
      amountPaise: amountPaise,
      method: method,
      note: note,
    ),
  );

  Future<PaymentOutcome> reverse(RoomPayment receipt, String reason) =>
      _writer.submitPayment(
        roomId: roomId,
        request: ledger.reverse(myUid, receipt, reason),
      );
}
