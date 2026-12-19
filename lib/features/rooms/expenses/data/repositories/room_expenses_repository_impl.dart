import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../../shared/data/firestore_guard.dart';
import '../../../shared/data/room_query.dart';
import '../../domain/models/room_expense.dart';
import '../../domain/repositories/room_expenses_repository.dart';
import '../mappers/room_expense_mapper.dart';

enum _ExpenseEvent { expenseAdded, expenseEdited, expenseDeleted }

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
        .watchRows(RoomExpenseMapper.fromMap);
  }

  @override
  Stream<List<RoomExpense>> watchAllExpenses(String roomId) {
    // Single-field ordering, so Firestore serves this from the automatic
    // index — no composite index needed.
    return _expenses(roomId)
        .orderBy('spentAtMillis', descending: true)
        .watchRows(RoomExpenseMapper.fromMap);
  }

  @override
  Future<void> addExpense({
    required String roomId,
    required RoomExpense expense,
  }) => _commit(roomId, expense, _ExpenseEvent.expenseAdded);

  @override
  Future<void> updateExpense({
    required String roomId,
    required RoomExpense expense,
  }) => _commit(roomId, expense, _ExpenseEvent.expenseEdited);

  @override
  Future<void> deleteExpense({
    required String roomId,
    required RoomExpense expense,
  }) => _commit(roomId, expense, _ExpenseEvent.expenseDeleted);

  // A single commit survives offline retries and process death. Firestore rules
  // verify the actor, the expense change and the amount before accepting a job.
  Future<void> _commit(String roomId, RoomExpense expense, _ExpenseEvent type) {
    return guardFirestore(() async {
      final ref = _expenses(roomId).doc(expense.id);
      final event = _firestore.collection('roomPushEvents').doc();
      final batch = _firestore.batch();
      if (type == _ExpenseEvent.expenseDeleted) {
        batch.delete(ref);
      } else {
        batch.set(ref, {...expense.toMap(), 'activityId': event.id});
      }
      batch.set(event, {
        'roomId': roomId,
        'expenseId': expense.id,
        'actorUid': _uid,
        'type': type.name,
        'amountPaise': expense.totalPaise,
        'description': type == _ExpenseEvent.expenseDeleted
            ? ''
            : expense.description,
        'createdAt': FieldValue.serverTimestamp(),
        'availableAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    });
  }
}
