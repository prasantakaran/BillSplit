import '../models/app_notification.dart';

abstract class NotificationsRepository {
  Stream<List<AppNotification>> watchInbox({int limit = 30});

  Future<void> markRead(String notificationId);

  Future<void> markAllRead();

  Future<void> clearAll();

  Future<void> notifyRoomEvent({
    required NotificationType type,
    required String roomId,
    required String roomName,
    required String actorName,
    required List<String> recipientUids,
    required int amountPaise,
    String description = '',
  });
}
