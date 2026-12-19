import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:bill_split/features/notifications/domain/models/app_notification.dart';
import 'package:bill_split/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:bill_split/features/notifications/presentation/providers/notification_inbox_state.dart';

class FakeNotificationsRepository implements NotificationsRepository {
  final controller = StreamController<List<AppNotification>>.broadcast();
  final List<String> marked = [];
  bool cleared = false;
  bool allRead = false;
  @override
  Stream<List<AppNotification>> watchInbox({int limit = 30}) =>
      controller.stream;
  @override
  Future<void> markRead(String id) async => marked.add(id);
  @override
  Future<void> markAllRead() async {
    allRead = true;
  }

  @override
  Future<void> clearAll() async {
    cleared = true;
  }
}

AppNotification notification(String id, {bool read = false}) => AppNotification(
  id: id,
  type: NotificationType.expenseAdded,
  roomId: 'room',
  roomName: 'Room',
  actorUid: 'sender',
  actorName: 'Sender',
  amountPaise: 100,
  createdAt: DateTime(2026),
  read: read,
);
Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeNotificationsRepository repository;
  late NotificationInboxState inbox;
  setUp(() {
    repository = FakeNotificationsRepository();
    inbox = NotificationInboxState();
    inbox.bind(uid: 'recipient', repository: repository);
  });
  tearDown(() async {
    inbox.dispose();
    await repository.controller.close();
  });

  test(
    'history and new entries update badge without calling a local plugin',
    () async {
      repository.controller.add([notification('old')]);
      await settle();
      expect(inbox.unreadCount, 1);
      repository.controller.add([
        notification('new'),
        notification('old', read: true),
      ]);
      await settle();
      expect(inbox.items.map((n) => n.id), ['new', 'old']);
      expect(inbox.unreadCount, 1);
    },
  );

  test('relaunch loads the inbox without replaying OS notifications', () async {
    inbox.bind(uid: null);
    inbox.bind(uid: 'recipient', repository: repository);
    repository.controller.add([notification('already-pushed')]);
    await settle();
    expect(inbox.items.single.id, 'already-pushed');
  });

  test('sign-out clears history and ignores the old subscription', () async {
    repository.controller.add([notification('a')]);
    await settle();
    inbox.bind(uid: null);
    repository.controller.add([notification('b')]);
    await settle();
    expect(inbox.items, isEmpty);
    expect(inbox.unreadCount, 0);
  });

  test('account switch cannot leak the previous inbox', () async {
    final other = FakeNotificationsRepository();
    inbox.bind(uid: 'other', repository: other);
    repository.controller.add([notification('old-account')]);
    other.controller.add([notification('new-account')]);
    await settle();
    expect(inbox.items.single.id, 'new-account');
    inbox.bind(uid: null);
    await other.controller.close();
  });

  test('read and clear actions use the current repository', () async {
    await inbox.markRead('a');
    await inbox.markAllRead();
    await inbox.clearAll();
    expect(repository.marked, ['a']);
    expect(repository.allRead, isTrue);
    expect(repository.cleared, isTrue);
  });
}
