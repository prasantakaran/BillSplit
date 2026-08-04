import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../shared/data/firestore_guard.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/repositories/room_expenses_repository.dart';

class RoomExpensesRepositoryImpl implements RoomExpensesRepository {
  final FirebaseFirestore _firestore;

  RoomExpensesRepositoryImpl({required FirebaseFirestore firestore})
    : _firestore = firestore;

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
  }) {
    return guardFirestore(
      () => _expenses(roomId).doc(expense.id).set(expense.toMap()),
    );
  }

  @override
  Future<void> updateExpense({
    required String roomId,
    required RoomExpense expense,
  }) {
    return guardFirestore(
      () => _expenses(roomId).doc(expense.id).set(expense.toMap()),
    );
  }

  @override
  Future<void> deleteExpense({
    required String roomId,
    required String expenseId,
  }) {
    return guardFirestore(() => _expenses(roomId).doc(expenseId).delete());
  }
}
