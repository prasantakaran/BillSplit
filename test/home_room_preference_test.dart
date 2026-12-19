import 'package:bill_split/features/rooms/membership/domain/services/home_room_preference.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeRoomPreference.resolve', () {
    test('shows the only room when there is just one', () {
      expect(
        HomeRoomPreference.resolve(
          availableRoomIds: const ['r1'],
          storedRoomId: null,
        ),
        'r1',
      );
    });

    test('honours the pinned room when the user has several', () {
      expect(
        HomeRoomPreference.resolve(
          availableRoomIds: const ['r1', 'r2', 'r3'],
          storedRoomId: 'r2',
        ),
        'r2',
      );
    });

    test('falls back to the newest room when nothing is pinned', () {
      // watchMyRooms orders newest first.
      expect(
        HomeRoomPreference.resolve(
          availableRoomIds: const ['r-new', 'r-old'],
          storedRoomId: null,
        ),
        'r-new',
      );
    });

    test('recovers when the pinned room is gone', () {
      // Left or deleted since it was pinned — the tile must not point at
      // a room the user can no longer read.
      expect(
        HomeRoomPreference.resolve(
          availableRoomIds: const ['r1', 'r2'],
          storedRoomId: 'r-deleted',
        ),
        'r1',
      );
    });

    test('shows nothing when the user has no rooms', () {
      expect(
        HomeRoomPreference.resolve(
          availableRoomIds: const [],
          storedRoomId: 'r1',
        ),
        isNull,
      );
    });
  });
}
