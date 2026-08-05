import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../../shared/data/firestore_guard.dart';
import '../../domain/models/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  final FirebaseFirestore _firestore;
  final String _uid;

  NotificationsRepositoryImpl({
    required FirebaseFirestore firestore,
    required String uid,
  }) : _firestore = firestore,
       _uid = uid;

  CollectionReference<Map<String, dynamic>> _inbox(String uid) =>
      _firestore.collection('users').doc(uid).collection('notifications');

  @override
  Stream<List<AppNotification>> watchInbox({int limit = 30}) {
    // Ordering on a single field only, so Firestore serves this from the
    // automatic index — no composite index to deploy.
    return _inbox(_uid)
        .orderBy('createdAtMillis', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AppNotification.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<void> markRead(String notificationId) {
    return guardFirestore(
      () => _inbox(_uid).doc(notificationId).update({'read': true}),
    );
  }

  @override
  Future<void> markAllRead() {
    return guardFirestore(() async {
      final QuerySnapshot<Map<String, dynamic>> unread = await _inbox(
        _uid,
      ).where('read', isEqualTo: false).get();
      if (unread.docs.isEmpty) {
        return;
      }
      final WriteBatch batch = _firestore.batch();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in unread.docs) {
        batch.update(doc.reference, {'read': true});
      }
      await batch.commit();
    });
  }

  @override
  Future<void> clearAll() {
    return guardFirestore(() async {
      final QuerySnapshot<Map<String, dynamic>> all = await _inbox(_uid).get();
      if (all.docs.isEmpty) {
        return;
      }
      final WriteBatch batch = _firestore.batch();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in all.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    });
  }

  @override
  Future<void> notifyRoomEvent({
    required NotificationType type,
    required String roomId,
    required String roomName,
    required String actorName,
    required List<String> recipientUids,
    required int amountPaise,
    String description = '',
  }) {
    final List<String> recipients = recipientUids
        .where((uid) => uid.isNotEmpty && uid != _uid)
        .toSet()
        .toList();
    if (recipients.isEmpty) {
      return Future<void>.value();
    }

    // One timestamp for the whole fan-out, so every copy of the same event
    // sorts identically in each inbox.
    final DateTime now = DateTime.now();

    // Written one at a time rather than in a batch on purpose. A batch is
    // atomic, so a single recipient the rules reject — someone who left the
    // room a moment ago and is still in this device's stale member list —
    // would take everyone else's notification down with them.
    return Future.wait(
      recipients.map((String recipientUid) async {
        final DocumentReference<Map<String, dynamic>> ref = _inbox(
          recipientUid,
        ).doc();
        try {
          await ref.set(
            AppNotification(
              id: ref.id,
              type: type,
              roomId: roomId,
              roomName: roomName,
              actorUid: _uid,
              actorName: actorName,
              amountPaise: amountPaise,
              description: description,
              createdAt: now,
            ).toMap(),
          );
        } on FirebaseException catch (e) {
          debugPrint('Could not notify $recipientUid: ${e.code}');
        }
      }),
    );
  }
}
