import 'package:flutter_test/flutter_test.dart';

import 'package:bill_split/features/notifications/domain/models/app_notification.dart';
import 'package:bill_split/features/notifications/domain/services/notification_message.dart';

AppNotification _notification({
  NotificationType type = NotificationType.expenseAdded,
  String roomName = 'Our Room',
  String actorName = 'Prasanta',
  int amountPaise = 45000,
  String description = 'Groceries',
}) {
  return AppNotification(
    id: 'notif-1',
    type: type,
    roomId: 'room-1',
    roomName: roomName,
    actorUid: 'uid-prasanta',
    actorName: actorName,
    amountPaise: amountPaise,
    description: description,
    createdAt: DateTime.fromMillisecondsSinceEpoch(1753500000000),
  );
}

void main() {
  group('NotificationMessage.title', () {
    test('is the room name', () {
      expect(NotificationMessage.title(_notification()), 'Our Room');
    });

    test('falls back when the room name is missing', () {
      expect(
        NotificationMessage.title(_notification(roomName: '')),
        'Room activity',
      );
    });
  });

  group('NotificationMessage.body', () {
    test('names the person, the amount and what was bought', () {
      expect(
        NotificationMessage.body(_notification()),
        'Prasanta added ₹450.00 · Groceries',
      );
    });

    test('drops the separator when the expense has no items', () {
      // Items are optional, so an expense often has no description at all.
      expect(
        NotificationMessage.body(_notification(description: '')),
        'Prasanta added ₹450.00',
      );
    });

    test('drops a description that is only whitespace', () {
      expect(
        NotificationMessage.body(_notification(description: '   ')),
        'Prasanta added ₹450.00',
      );
    });

    test('reads as a correction for an edit, with the new amount', () {
      expect(
        NotificationMessage.body(
          _notification(type: NotificationType.expenseEdited),
        ),
        'Prasanta corrected an expense to ₹450.00 · Groceries',
      );
    });

    test('reads as a removal for a delete', () {
      expect(
        NotificationMessage.body(
          _notification(type: NotificationType.expenseDeleted),
        ),
        'Prasanta deleted an expense of ₹450.00',
      );
    });

    test('falls back when the member has no display name', () {
      expect(
        NotificationMessage.body(
          _notification(actorName: '', description: ''),
        ),
        'Someone added ₹450.00',
      );
    });

    test('formats amounts in the Indian grouping', () {
      expect(
        NotificationMessage.body(
          _notification(amountPaise: 1250075, description: ''),
        ),
        'Prasanta added ₹12,500.75',
      );
    });
  });
}
