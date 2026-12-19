import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../../shared/data/firestore_guard.dart';
import '../../../shared/data/room_query.dart';
import '../../../shared/domain/cycle_id.dart';
import '../../domain/models/room_cycle.dart';
import '../../domain/models/room_payment.dart';
import '../../domain/repositories/room_cycles_repository.dart';
import '../../domain/services/payment_ledger.dart';
import '../mappers/payment_request_mapper.dart';
import '../mappers/room_cycle_mapper.dart';
import '../mappers/room_payment_mapper.dart';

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
          (doc) =>
              doc.exists ? RoomCycleMapper.fromMap(doc.id, doc.data()!) : null,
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
        .watchRows(RoomPaymentMapper.fromMap);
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
        return RoomCycleMapper.fromMap(existing.id, existing.data()!);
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
  Stream<List<RoomPayment>> watchAllPayments(String roomId) => _payments(roomId)
      .orderBy('paidAtMillis', descending: true)
      .watchRows(RoomPaymentMapper.fromMap);

  @override
  Stream<List<RoomCycle>> watchAllCycles(String roomId) =>
      _cycles(roomId).watchRows(RoomCycleMapper.fromMap);

  @override
  Future<PaymentOutcome> submitPayment({
    required String roomId,
    required PaymentRequest request,
  }) {
    return guardFirestore(() async {
      final ref = _firestore.collection('roomPaymentRequests').doc();
      // An online transaction prevents a confirmation sitting in a phone's
      // offline write queue after the user has left the room.
      await _firestore.runTransaction((tx) async {
        tx.set(ref, {
          ...request.toMap(roomId),
          'queuedAt': FieldValue.serverTimestamp(),
        });
      });
      final status = await ref
          .snapshots()
          .map((doc) => doc.data()?['status'] as String?)
          .where((value) => value != null)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: (sink) => sink.close(),
          )
          .firstWhere((_) => true, orElse: () => null);
      return PaymentRequestMapper.outcome(status);
    });
  }
}
