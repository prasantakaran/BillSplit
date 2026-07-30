import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../shared/data/firestore_guard.dart';
import '../../domain/cycle_id.dart';
import '../../domain/models/room_cycle.dart';
import '../../domain/models/room_payment.dart';
import '../../domain/repositories/room_cycles_repository.dart';

class RoomCyclesRepositoryImpl implements RoomCyclesRepository {
  final FirebaseFirestore _firestore;

  RoomCyclesRepositoryImpl({required FirebaseFirestore firestore})
    : _firestore = firestore;

  DocumentReference<Map<String, dynamic>> _room(String roomId) =>
      _firestore.collection('rooms').doc(roomId);

  CollectionReference<Map<String, dynamic>> _cycles(String roomId) =>
      _room(roomId).collection('cycles');

  CollectionReference<Map<String, dynamic>> _payments(String roomId) =>
      _room(roomId).collection('payments');

  @override
  Stream<RoomCycle?> watchCycle({
    required String roomId,
    required String cycleId,
  }) {
    return _cycles(roomId)
        .doc(cycleId)
        .snapshots()
        .map(
          (doc) => doc.exists ? RoomCycle.fromMap(doc.id, doc.data()!) : null,
        );
  }

  @override
  Stream<List<RoomPayment>> watchPayments({
    required String roomId,
    required String cycleId,
  }) {
    return _payments(roomId)
        .where('cycleId', isEqualTo: cycleId)
        .orderBy('paidAtMillis', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => RoomPayment.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<RoomCycle> ensureCurrentCycle({
    required String roomId,
    required String cycleId,
    Map<String, int> openingBalancesPaise = const {},
  }) {
    return guardFirestore(() async {
      final DocumentReference<Map<String, dynamic>> ref = _cycles(
        roomId,
      ).doc(cycleId);
      final DocumentSnapshot<Map<String, dynamic>> existing = await ref.get();
      if (existing.exists) {
        return RoomCycle.fromMap(existing.id, existing.data()!);
      }

      final ({DateTime start, DateTime end}) range = CycleId.range(cycleId);
      final RoomCycle cycle = RoomCycle(
        id: cycleId,
        status: RoomCycleStatus.open,
        startAt: range.start,
        endAt: range.end,
        openingBalancesPaise: openingBalancesPaise,
      );

      // The cycle id is the document id, so two devices opening the room at
      // the same moment converge on one document instead of racing.
      await ref.set(cycle.toMap());
      // Keep the room pointing at the cycle people are actually adding to.
      await _room(roomId).update({'currentCycleId': cycleId});

      return cycle;
    });
  }

  @override
  Future<void> recordPayment({
    required String roomId,
    required RoomPayment payment,
  }) {
    return guardFirestore(
      () => _payments(roomId).doc(payment.id).set(payment.toMap()),
    );
  }
}
