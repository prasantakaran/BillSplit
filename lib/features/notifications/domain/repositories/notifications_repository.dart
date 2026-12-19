import '../models/app_notification.dart';

abstract class NotificationsRepository {
  Stream<List<AppNotification>> watchInbox({int limit = 30});

  Future<void> markRead(String notificationId);

  Future<void> markAllRead();

  Future<void> clearAll();
}
