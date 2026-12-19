import 'package:bill_split/features/auth/domain/entities/app_user.dart';
import 'package:bill_split/features/friends/presentation/screens/friends_screen.dart';
import 'package:bill_split/features/payment/domain/services/sharing_service.dart';
import 'package:bill_split/features/rooms/board/presentation/screens/rooms_screen.dart';
import 'package:bill_split/features/rooms/membership/domain/models/room.dart';
import 'package:bill_split/features/rooms/membership/domain/models/room_member.dart';
import 'package:bill_split/features/rooms/membership/domain/repositories/rooms_repository.dart';
import 'package:bill_split/features/rooms/membership/domain/services/room_directory.dart';
import 'package:bill_split/features/rooms/membership/presentation/providers/room_settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// In-memory rooms store, so the screen can be driven without Firestore.
class FakeRoomsRepository implements RoomsRepository {
  FakeRoomsRepository(this._rooms, {this.members = const []});

  final List<Room> _rooms;
  final List<RoomMember> members;

  String? joinedCode;
  RoomMember? lastMember;

  @override
  Stream<List<Room>> watchMyRooms() => Stream<List<Room>>.value(_rooms);

  @override
  Stream<Room?> watchRoom(String roomId) =>
      Stream<Room?>.value(_rooms.where((r) => r.id == roomId).firstOrNull);

  @override
  Stream<List<RoomMember>> watchMembers(String roomId) =>
      Stream<List<RoomMember>>.value(members);

  @override
  Future<Room> createRoom({
    required String name,
    required RoomMember owner,
  }) async {
    lastMember = owner;
    final Room room = Room(
      id: 'room-${_rooms.length}',
      name: name,
      ownerUid: owner.uid,
      inviteCode: 'ABC234',
      memberUids: [owner.uid],
      currentCycleId: '2026-07',
      createdAt: DateTime(2026, 7, 26),
    );
    _rooms.add(room);
    return room;
  }

  @override
  Future<String> joinRoomByCode({
    required String code,
    required RoomMember member,
  }) async {
    lastMember = member;
    joinedCode = code;
    if (code != 'ABC234') {
      throw const InviteCodeException(
        'That invite code doesn\'t match '
        'any room.',
      );
    }
    return 'room-0';
  }

  @override
  Future<void> updateMember({
    required String roomId,
    required RoomMember member,
  }) async {}

  @override
  Future<void> renameRoom({
    required String roomId,
    required String name,
  }) async {}

  @override
  Future<String> regenerateInviteCode(Room room) async => 'XYZ789';

  @override
  Future<void> leaveRoom({required String roomId, required String uid}) async {}
}

const AppUser _me = AppUser(
  uid: 'uid-prasanta',
  email: 'prasanta@example.com',
  displayName: 'Prasanta',
);

/// Registers the fake against the *interface*, exactly how
/// `buildRepositoryProviders` registers the Firestore implementation.
Widget _wrapRooms(RoomsRepository repository) {
  return MultiProvider(
    providers: [
      Provider<RoomsRepository?>.value(value: repository),
      Provider<AppUser?>.value(value: _me),
    ],
    child: const MaterialApp(home: RoomsScreen()),
  );
}

Room _room(String id, String name, List<String> memberUids) {
  return Room(
    id: id,
    name: name,
    ownerUid: memberUids.first,
    inviteCode: 'ABC234',
    memberUids: memberUids,
    currentCycleId: '2026-07',
    createdAt: DateTime(2026, 7, 26),
  );
}

class _Share implements SharingService {
  String? shared;

  @override
  Future<void> share(String text) async {
    shared = text;
  }
}

void main() {
  test(
    'create and join share profile rules and use an injected clock',
    () async {
      final rooms = FakeRoomsRepository([]);
      final now = DateTime(2026, 11, 10);
      final directory = RoomDirectory(rooms, now: () => now);
      await directory.create(_me, 'Park', upiId: 'name@bank');
      expect(rooms.lastMember?.joinedAt, now);
      expect(rooms.lastMember?.displayName, 'Prasanta');
      expect(rooms.lastMember?.upiId, 'name@bank');

      await directory.join(
        const AppUser(
          uid: 'other',
          displayName: ' ',
          email: 'user@example.com',
        ),
        'ABC234',
      );
      expect(rooms.lastMember?.displayName, 'user@example.com');
      expect(rooms.lastMember?.upiId, isNull);
    },
  );

  test('settings shares the active invite with an injected service', () async {
    final rooms = FakeRoomsRepository([]);
    final room = await RoomDirectory(rooms).create(_me, 'Park');
    final sharing = _Share();
    final settings = RoomSettingsController(rooms, sharing, room.id);
    expect(await settings.room.first, room);
    await settings.shareCode(room);
    expect(sharing.shared, contains('"Park"'));
    expect(sharing.shared, contains('Invite code: ABC234'));
  });

  group('RoomsScreen with an injected repository', () {
    testWidgets('shows the empty state when the user has no rooms', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_wrapRooms(FakeRoomsRepository(<Room>[])));
      await tester.pumpAndSettle();

      expect(find.text('No rooms yet'), findsOneWidget);
      expect(find.text('Create Room'), findsOneWidget);
    });

    testWidgets('gives its FAB a hero tag distinct from the dashboard FAB', (
      WidgetTester tester,
    ) async {
      // HomeScreen keeps every tab mounted in an IndexedStack, so the Rooms
      // FAB and the dashboard's Add Friend FAB are alive in the same route
      // subtree. Two heroes sharing the default tag there throws on the next
      // navigation.
      await tester.pumpWidget(_wrapRooms(FakeRoomsRepository(<Room>[])));
      await tester.pumpAndSettle();

      final FloatingActionButton fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );

      expect(fab.heroTag, isNotNull);
      expect(fab.heroTag, isNot(addFriendFabHeroTag));
    });

    testWidgets('renders the rooms supplied by the repository', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapRooms(
          FakeRoomsRepository([
            _room('r1', 'Our Room', ['uid-prasanta', 'uid-sayak']),
            _room('r2', 'Flat 3B', ['uid-prasanta']),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Our Room'), findsOneWidget);
      expect(find.text('Flat 3B'), findsOneWidget);
      expect(find.text('No rooms yet'), findsNothing);
    });

    testWidgets('summarises member count and cycle, singularising one member', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapRooms(
          FakeRoomsRepository([
            _room('r1', 'Our Room', ['uid-prasanta', 'uid-sayak']),
            _room('r2', 'Flat 3B', ['uid-prasanta']),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 members · July 2026'), findsOneWidget);
      expect(find.text('1 member · July 2026'), findsOneWidget);
    });

    testWidgets('marks rooms the signed-in user owns', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapRooms(
          FakeRoomsRepository([
            _room('r1', 'Our Room', ['uid-prasanta', 'uid-sayak']),
            _room('r2', 'Sayak\'s Place', ['uid-sayak', 'uid-prasanta']),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      // Only the room whose ownerUid matches the signed-in user is tagged.
      expect(find.text('Owner'), findsOneWidget);
    });

    testWidgets('rejects an unknown invite code with the repository message', (
      WidgetTester tester,
    ) async {
      final FakeRoomsRepository repository = FakeRoomsRepository(<Room>[]);
      await tester.pumpWidget(_wrapRooms(repository));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Join with code'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'zzz234');
      await tester.tap(find.text('Join Room'));
      await tester.pumpAndSettle();

      // Normalised to uppercase before it reaches the repository.
      expect(repository.joinedCode, 'ZZZ234');
      expect(
        find.text('That invite code doesn\'t match any room.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'blocks a malformed invite code before calling the repository',
      (WidgetTester tester) async {
        final FakeRoomsRepository repository = FakeRoomsRepository(<Room>[]);
        await tester.pumpWidget(_wrapRooms(repository));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Join with code'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField).first, 'AB23');
        await tester.tap(find.text('Join Room'));
        await tester.pumpAndSettle();

        expect(find.text('Invite codes are 6 characters'), findsOneWidget);
        expect(repository.joinedCode, isNull);
      },
    );
  });
}
