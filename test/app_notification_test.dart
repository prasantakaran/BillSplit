import 'package:flutter_test/flutter_test.dart';

import 'package:bill_split/features/notifications/domain/models/app_notification.dart';

void main() {
  group('AppNotification', () {
    final AppNotification notification = AppNotification(
      id: 'notif-1',
      type: NotificationType.expenseAdded,
      roomId: 'room-1',
      roomName: 'Our Room',
      actorUid: 'uid-prasanta',
      actorName: 'Prasanta',
      amountPaise: 45000,
      description: 'Groceries, Milk',
      createdAt: DateTime.fromMillisecondsSinceEpoch(1753500000000),
    );

    test('round-trips through toMap/fromMap', () {
      expect(
        AppNotification.fromMap(notification.id, notification.toMap()),
        notification,
      );
    });

    test('stores createdAt as epoch millis', () {
      expect(notification.toMap()['createdAtMillis'], 1753500000000);
    });

    test('writes the type as its enum name', () {
      expect(notification.toMap()['type'], 'expenseAdded');
    });

    test('starts unread', () {
      expect(notification.read, isFalse);
      expect(notification.toMap()['read'], isFalse);
    });

    test('fills defaults for a document missing fields', () {
      final AppNotification empty = AppNotification.fromMap(
        'notif-2',
        const <String, dynamic>{},
      );

      expect(empty.roomId, '');
      expect(empty.actorName, '');
      expect(empty.amountPaise, 0);
      expect(empty.description, '');
      expect(empty.read, isFalse);
      expect(empty.createdAt.millisecondsSinceEpoch, 0);
    });

    test('falls back to unknown for a type it does not recognise', () {
      // A notification kind added by a newer build must not break this one.
      final AppNotification future = AppNotification.fromMap('notif-3', const {
        'type': 'memberJoined',
      });

      expect(future.type, NotificationType.unknown);
    });
  });
}
