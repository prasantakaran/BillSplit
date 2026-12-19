import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';

/// Firestore supplies history and the badge. FCM alone delivers OS notifications,
/// so reopening the app never replays pushes already delivered by Android.
class NotificationInboxState extends ChangeNotifier {
  StreamSubscription<List<AppNotification>>? _subscription;
  NotificationsRepository? _repository;
  String? _uid;
  int _generation = 0;

  List<AppNotification> _items = const [];
  List<AppNotification> get items => _items;
  int get unreadCount => _items.where((item) => !item.read).length;

  void bind({String? uid, NotificationsRepository? repository}) {
    if (uid == _uid) return;
    final int generation = ++_generation;
    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _repository = repository;
    _items = const [];
    notifyListeners();
    if (uid == null || repository == null) return;
    _subscription = repository.watchInbox().listen(
      (items) {
        if (generation != _generation) return;
        _items = items;
        notifyListeners();
      },
      onError: (Object error) =>
          debugPrint('Notification inbox stream failed: $error'),
    );
  }

  Future<void> markRead(String notificationId) async {
    await _repository?.markRead(notificationId);
  }

  Future<void> markAllRead() async {
    await _repository?.markAllRead();
  }

  Future<void> clearAll() async {
    await _repository?.clearAll();
  }

  @override
  void dispose() {
    ++_generation;
    _subscription?.cancel();
    super.dispose();
  }
}
