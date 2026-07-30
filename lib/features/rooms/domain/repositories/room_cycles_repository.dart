import '../models/room_cycle.dart';
import '../models/room_payment.dart';

abstract class RoomCyclesRepository {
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

  Future<void> recordPayment({
    required String roomId,
    required RoomPayment payment,
  });
}
