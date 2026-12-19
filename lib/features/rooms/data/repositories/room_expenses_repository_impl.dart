import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../shared/data/firestore_guard.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/repositories/room_expenses_repository.dart';

class RoomExpensesRepositoryImpl implements RoomExpensesRepository {
  final FirebaseFirestore _firestore;

  final String _uid;

  RoomExpensesRepositoryImpl({
    required FirebaseFirestore firestore,
    required String uid,
  }) : _firestore = firestore,
       _uid = uid;

  CollectionReference<Map<String, dynamic>> _expenses(String roomId) =>
      _firestore.collection('rooms').doc(roomId).collection('expenses');

  @override
  Stream<List<RoomExpense>> watchExpenses({
    required String roomId,
    required String cycleId,
  }) {
    return _expenses(roomId)
        .where('cycleId', isEqualTo: cycleId)
        .orderBy('spentAtMillis', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => RoomExpense.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<RoomExpense>> watchAllExpenses(String roomId) {
    // Single-field ordering, so Firestore serves this from the automatic
    // index — no composite index needed.
    return _expenses(roomId)
        .orderBy('spentAtMillis', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => RoomExpense.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<void> addExpense({
    required String roomId,
    required RoomExpense expense,
  }) => _commit(roomId, expense, 'expenseAdded');

  @override
  Future<void> updateExpense({
    required String roomId,
    required RoomExpense expense,
  }) => _commit(roomId, expense, 'expenseEdited');

  @override
  Future<void> deleteExpense({
    required String roomId,
    required RoomExpense expense,
  }) => _commit(roomId, expense, 'expenseDeleted');

  // A single commit survives offline retries and process death. Firestore rules
  // verify the actor, the expense change and the amount before accepting a job.
  Future<void> _commit(String roomId, RoomExpense expense, String type) {
    return guardFirestore(() async {
      final ref = _expenses(roomId).doc(expense.id);
      final event = _firestore.collection('roomPushEvents').doc();
      final batch = _firestore.batch();
      if (type == 'expenseDeleted') {
        batch.delete(ref);
      } else {
        batch.set(ref, {...expense.toMap(), 'activityId': event.id});
      }
      batch.set(event, {
        'roomId': roomId,
        'expenseId': expense.id,
        'actorUid': _uid,
        'type': type,
        'amountPaise': expense.totalPaise,
        'description': type == 'expenseDeleted' ? '' : expense.description,
        'createdAt': FieldValue.serverTimestamp(),
        'availableAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    });
  }
}
