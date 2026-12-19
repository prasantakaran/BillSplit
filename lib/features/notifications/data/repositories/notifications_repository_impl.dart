import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../shared/data/firestore_guard.dart';
import '../../domain/models/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl({
    required FirebaseFirestore firestore,
    required String uid,
  }) : _inbox = firestore
           .collection('users')
           .doc(uid)
           .collection('notifications');

  final CollectionReference<Map<String, dynamic>> _inbox;

  @override
  Stream<List<AppNotification>> watchInbox({int limit = 30}) => _inbox
      .orderBy('createdAtMillis', descending: true)
      .limit(limit)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            AppNotification.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Future<void> markRead(String notificationId) =>
      guardFirestore(() => _inbox.doc(notificationId).update({'read': true}));

  @override
  Future<void> markAllRead() => _changeAll(clear: false);

  @override
  Future<void> clearAll() => _changeAll(clear: true);

  Future<void> _changeAll({required bool clear}) => guardFirestore(() async {
    final query = clear ? _inbox : _inbox.where('read', isEqualTo: false);
    const pageSize = 400;
    while (true) {
      final page = await query.limit(pageSize).get();
      if (page.docs.isEmpty) return;
      final batch = _inbox.firestore.batch();
      for (final doc in page.docs) {
        if (clear) {
          batch.delete(doc.reference);
        } else {
          batch.update(doc.reference, {'read': true});
        }
      }
      await batch.commit();
      if (page.docs.length < pageSize) return;
    }
  });
}
