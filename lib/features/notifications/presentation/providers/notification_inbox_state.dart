import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../../domain/services/notification_presenter.dart';
import '../services/local_notification_service.dart';

/// Watches the signed-in user's inbox and turns anything new into an OS
/// notification.
///
/// This is the delivery half of the Spark-plan design: the other member's
/// device wrote the document, this one notices it and posts the notification.
/// It lives app-wide rather than on a screen so activity in *any* room is
/// picked up, not just the room currently open.
class NotificationInboxState extends ChangeNotifier {
  /// Per-uid so two accounts on one device don't inherit each other's
  /// position, matching [HomeRoomPreference]'s convention.
  static const String _shownPrefix = 'notif_shown_ids_';
  static const String _permissionAskedKey = 'notif_permission_asked';

  /// A long absence shouldn't dump twenty notifications at once on reopen.
  /// The rest are still there in the inbox screen.
  static const int _maxCatchUp = 5;

  /// How many ids to remember. The inbox query itself is capped at 30, so
  /// this is comfortably more than can ever come back into view.
  static const int _shownMemory = 100;

  final NotificationPresenter _presenter;

  NotificationInboxState({NotificationPresenter? presenter})
    : _presenter = presenter ?? LocalNotificationService.instance;

  StreamSubscription<List<AppNotification>>? _subscription;
  NotificationsRepository? _repository;
  String? _uid;

  List<AppNotification> _items = const [];
  List<AppNotification> get items => _items;

  int get unreadCount => _items.where((item) => !item.read).length;

  /// Ids already shown on this device for this account.
  ///
  /// Deliberately ids and not a "last seen" timestamp. Timestamps come off the
  /// *sender's* clock, so a receiver whose clock runs even slightly ahead
  /// would silently swallow the notification it was supposed to show. Ids
  /// can't drift.
  ///
  /// Null means the account has never been set up on this device.
  List<String>? _shownIds;

  /// Guards against a second snapshot landing mid-flush and showing the same
  /// notification twice.
  bool _flushing = false;

  /// Called from the provider whenever the signed-in user changes. Passing a
  /// null [uid] (signed out) tears the listener down.
  void bind({String? uid, NotificationsRepository? repository}) {
    if (uid == _uid) {
      return;
    }

    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _repository = repository;
    _shownIds = null;
    _items = const [];
    notifyListeners();

    if (uid == null || repository == null) {
      return;
    }
    unawaited(_start(uid, repository));
  }

  Future<void> _start(String uid, NotificationsRepository repository) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _shownIds = prefs.getStringList('$_shownPrefix$uid');

    if (!(prefs.getBool(_permissionAskedKey) ?? false)) {
      await prefs.setBool(_permissionAskedKey, true);
      await _presenter.requestPermission();
    }

    // Signed out again while we were waiting on preferences.
    if (_uid != uid) {
      return;
    }

    _subscription = repository
        .watchInbox()
        .listen(
          _onSnapshot,
          onError: (Object error) =>
              debugPrint('Notification inbox stream failed: $error'),
        );
  }

  void _onSnapshot(List<AppNotification> items) {
    _items = items;
    notifyListeners();
    unawaited(_showNew(items));
  }

  Future<void> _showNew(List<AppNotification> items) async {
    final String uid = _uid ?? '';
    if (uid.isEmpty || _flushing) {
      return;
    }

    _flushing = true;
    try {
      final List<String>? shown = _shownIds;
      if (shown == null) {
        // First run for this account on this device: whatever is already in
        // the inbox counts as seen. Otherwise signing in would replay the
        // whole backlog as notifications.
        await _remember(uid, const [], items);
        return;
      }

      final Set<String> seen = shown.toSet();
      // The stream is newest first.
      final List<AppNotification> fresh = items
          .where((item) => !seen.contains(item.id))
          .toList();
      if (fresh.isEmpty) {
        return;
      }

      // Every fresh one is recorded, but only the newest few are displayed —
      // the rest would otherwise be shown again on the next snapshot.
      await _remember(uid, shown, items);

      // Oldest first, so the most recent ends up on top of the tray.
      for (final AppNotification item
          in fresh.take(_maxCatchUp).toList().reversed) {
        await _presenter.show(item);
      }
    } catch (e) {
      // A failure to display must never take the inbox down with it.
      debugPrint('Could not post room notification: $e');
    } finally {
      _flushing = false;
    }
  }

  Future<void> _remember(
    String uid,
    List<String> previous,
    List<AppNotification> items,
  ) async {
    // Insertion order puts the ids seen longest ago first, so trimming from
    // the front drops the ones least likely to reappear.
    final List<String> merged = <String>{
      ...previous,
      ...items.map((item) => item.id),
    }.toList();
    final List<String> capped = merged.length > _shownMemory
        ? merged.sublist(merged.length - _shownMemory)
        : merged;

    _shownIds = capped;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('$_shownPrefix$uid', capped);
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
    _subscription?.cancel();
    super.dispose();
  }
}
