import '../models/room_cycle.dart';
import '../models/room_payment.dart';
import '../services/payment_ledger.dart';

abstract interface class RoomCyclesRepository implements PaymentWriter {
  Stream<RoomCycle?> watchCycle({
    required String roomId,
    required String cycleId,
  });

  Stream<List<RoomPayment>> watchPayments({
    required String roomId,
    required String cycleId,
  });

  /// Returns the room's open cycle, creating it if this is the first time
  /// anyone has opened the room this month.
  ///
  /// Safe to call from several devices at once: the document id is the cycle
  /// id, so a concurrent second call writes the same document rather than
  /// creating a duplicate.
  Future<RoomCycle> ensureCurrentCycle({
    required String roomId,
    required String cycleId,
    Map<String, int> openingBalancesPaise = const {},
  });

  Stream<List<RoomPayment>> watchAllPayments(String roomId);
  Stream<List<RoomCycle>> watchAllCycles(String roomId);
}

abstract interface class PaymentWriter {
  Future<PaymentOutcome> submitPayment({
    required String roomId,
    required PaymentRequest request,
  });
}
