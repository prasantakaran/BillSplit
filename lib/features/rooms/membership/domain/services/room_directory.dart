import '../../../../auth/domain/entities/app_user.dart';
import '../models/room.dart';
import '../models/room_member.dart';
import '../repositories/rooms_repository.dart';

class RoomDirectory {
  RoomDirectory(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final RoomsRepository _repository;
  final DateTime Function() _now;

  Stream<List<Room>> watchRooms() => _repository.watchMyRooms();

  Future<Room> create(AppUser user, String name, {String? upiId}) =>
      _repository.createRoom(
        name: name,
        owner: _member(user, upiId: upiId),
      );

  Future<String> join(AppUser user, String code, {String? upiId}) =>
      _repository.joinRoomByCode(
        code: code,
        member: _member(user, upiId: upiId),
      );

  RoomMember _member(AppUser user, {String? upiId}) {
    final displayName = user.displayName?.trim();
    return RoomMember(
      uid: user.uid,
      displayName: displayName != null && displayName.isNotEmpty
          ? displayName
          : (user.email ?? 'Me'),
      photoUrl: user.photoUrl,
      upiId: upiId,
      joinedAt: _now(),
    );
  }
}
