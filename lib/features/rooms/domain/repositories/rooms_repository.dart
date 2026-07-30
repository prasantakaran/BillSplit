import '../models/room.dart';
import '../models/room_member.dart';

/// Thrown when an invite code doesn't resolve to a room the caller can join.
class InviteCodeException implements Exception {
  const InviteCodeException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Rooms are shared between accounts, so unlike [FriendsRepository] these
/// methods take a `roomId` rather than being bound to one at construction —
/// the selected room changes as the user navigates.
abstract class RoomsRepository {
  /// Rooms the signed-in user belongs to, newest first.
  Stream<List<Room>> watchMyRooms();

  /// Emits null if the room is deleted or the user loses access.
  Stream<Room?> watchRoom(String roomId);

  Stream<List<RoomMember>> watchMembers(String roomId);

  /// Creates the room, its invite-code index entry, and the owner's member
  /// document. Returns the created room.
  Future<Room> createRoom({required String name, required RoomMember owner});

  /// Adds [member] to the room behind [code].
  ///
  /// Throws [InviteCodeException] when the code is unknown, and returns the
  /// room id on success (including when the user was already a member).
  Future<String> joinRoomByCode({
    required String code,
    required RoomMember member,
  });

  Future<void> updateMember({
    required String roomId,
    required RoomMember member,
  });

  Future<void> renameRoom({required String roomId, required String name});

  /// Issues a fresh invite code and retires the old one.
  Future<String> regenerateInviteCode(Room room);

  Future<void> leaveRoom({required String roomId, required String uid});
}
