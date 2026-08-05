import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bill_split/features/notifications/domain/models/app_notification.dart';
import 'package:bill_split/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:bill_split/features/notifications/domain/services/notification_presenter.dart';
import 'package:bill_split/features/notifications/presentation/providers/notification_inbox_state.dart';

class FakePresenter implements NotificationPresenter {
  final List<AppNotification> shown = [];
  int permissionRequests = 0;

  @override
  Future<void> show(AppNotification notification) async =>
      shown.add(notification);

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }
}

class FakeNotificationsRepository implements NotificationsRepository {
  final StreamController<List<AppNotification>> _controller =
      StreamController<List<AppNotification>>.broadcast();

  void emit(List<AppNotification> items) => _controller.add(items);

  Future<void> close() => _controller.close();

  @override
  Stream<List<AppNotification>> watchInbox({int limit = 30}) =>
      _controller.stream;

  @override
  Future<void> markRead(String notificationId) async {}

  @override
  Future<void> markAllRead() async {}

  @override
  Future<void> clearAll() async {}

  @override
  Future<void> notifyRoomEvent({
    required NotificationType type,
    required String roomId,
    required String roomName,
    required String actorName,
    required List<String> recipientUids,
    required int amountPaise,
    String description = '',
  }) async {}
}

AppNotification _notification(String id, {int millis = 1753500000000}) {
  return AppNotification(
    id: id,
    type: NotificationType.expenseAdded,
    roomId: 'room-1',
    roomName: 'Our Room',
    actorUid: 'uid-sayak',
    actorName: 'Sayak',
    amountPaise: 45000,
    createdAt: DateTime.fromMillisecondsSinceEpoch(millis),
  );
}

/// The state does its work off the stream, so tests have to let those
/// microtasks drain before asserting.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakePresenter presenter;
  late FakeNotificationsRepository repository;
  late NotificationInboxState inbox;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    presenter = FakePresenter();
    repository = FakeNotificationsRepository();
    inbox = NotificationInboxState(presenter: presenter);
  });

  tearDown(() async {
    inbox.dispose();
    await repository.close();
  });

  Future<void> bindAndSettle() async {
    inbox.bind(uid: 'uid-prasanta', repository: repository);
    await _settle();
  }

  test('does not replay the backlog the first time an account binds', () async {
    await bindAndSettle();

    repository.emit([_notification('a'), _notification('b')]);
    await _settle();

    expect(presenter.shown, isEmpty);
    expect(inbox.items, hasLength(2));
  });

  test('shows a notification that arrives after the first snapshot', () async {
    await bindAndSettle();
    repository.emit([_notification('a')]);
    await _settle();

    repository.emit([_notification('b'), _notification('a')]);
    await _settle();

    expect(presenter.shown.map((n) => n.id), ['b']);
  });

  test('never shows the same notification twice', () async {
    await bindAndSettle();
    repository.emit([_notification('a')]);
    await _settle();

    repository.emit([_notification('b'), _notification('a')]);
    await _settle();
    // A later snapshot carrying the same documents — a read receipt changing,
    // for instance — must not re-post anything.
    repository.emit([_notification('b'), _notification('a')]);
    await _settle();

    expect(presenter.shown.map((n) => n.id), ['b']);
  });

  test('shows a notification stamped older than ones already seen', () async {
    // Guards the clock-skew case: the sender's device is a minute behind, so
    // its notification is stamped *before* one already in the inbox. It still
    // has to be shown.
    await bindAndSettle();
    repository.emit([_notification('a', millis: 1753500060000)]);
    await _settle();

    repository.emit([
      _notification('a', millis: 1753500060000),
      _notification('late', millis: 1753500000000),
    ]);
    await _settle();

    expect(presenter.shown.map((n) => n.id), ['late']);
  });

  test('caps a large catch-up but still marks all of it seen', () async {
    await bindAndSettle();
    repository.emit(const []);
    await _settle();

    repository.emit([for (int i = 0; i < 8; i++) _notification('n$i')]);
    await _settle();

    // Newest five only, oldest of those posted first.
    expect(presenter.shown, hasLength(5));
    expect(presenter.shown.map((n) => n.id), ['n4', 'n3', 'n2', 'n1', 'n0']);

    // The three that were skipped are recorded, not re-queued.
    repository.emit([for (int i = 0; i < 8; i++) _notification('n$i')]);
    await _settle();
    expect(presenter.shown, hasLength(5));
  });

  test('catches up on the next run using what it remembered', () async {
    await bindAndSettle();
    repository.emit([_notification('a')]);
    await _settle();

    // A fresh app launch: same account, same device, new state object. The
    // first one has to let go of the stream, or both would report the same
    // notification.
    inbox.bind(uid: null, repository: null);
    final NotificationInboxState relaunched = NotificationInboxState(
      presenter: presenter,
    );
    relaunched.bind(uid: 'uid-prasanta', repository: repository);
    await _settle();

    repository.emit([_notification('b'), _notification('a')]);
    await _settle();

    expect(presenter.shown.map((n) => n.id), ['b']);
    relaunched.dispose();
  });

  test('tracks unread separately from what has been shown', () async {
    await bindAndSettle();
    repository.emit([_notification('a'), _notification('b')]);
    await _settle();

    expect(inbox.unreadCount, 2);
  });

  test('drops the listener and clears items on sign out', () async {
    await bindAndSettle();
    repository.emit([_notification('a')]);
    await _settle();

    inbox.bind(uid: null, repository: null);
    await _settle();

    expect(inbox.items, isEmpty);

    repository.emit([_notification('c')]);
    await _settle();
    expect(presenter.shown, isEmpty);
    expect(inbox.items, isEmpty);
  });

  test('asks for notification permission once', () async {
    await bindAndSettle();
    expect(presenter.permissionRequests, 1);

    inbox.bind(uid: null, repository: null);
    inbox.bind(uid: 'uid-prasanta', repository: repository);
    await _settle();

    expect(presenter.permissionRequests, 1);
  });
}
