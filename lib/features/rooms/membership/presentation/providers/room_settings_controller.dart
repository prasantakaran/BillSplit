import '../../../../payment/domain/services/sharing_service.dart';
import '../../domain/models/room.dart';
import '../../domain/models/room_member.dart';
import '../../domain/repositories/rooms_repository.dart';

class RoomSettingsController {
  RoomSettingsController(this._rooms, this._sharing, this._roomId);

  final RoomsRepository _rooms;
  final SharingService _sharing;
  final String _roomId;

  late final room = _rooms.watchRoom(_roomId);
  late final members = _rooms.watchMembers(_roomId);

  Future<void> rename(String name) =>
      _rooms.renameRoom(roomId: _roomId, name: name);

  Future<void> setUpi(RoomMember me, String upiId) => _rooms.updateMember(
    roomId: _roomId,
    member: me.copyWith(upiId: upiId.isEmpty ? null : upiId),
  );

  Future<String> regenerate(Room room) => _rooms.regenerateInviteCode(room);

  Future<void> leave(String uid) => _rooms.leaveRoom(roomId: _roomId, uid: uid);

  Future<void> shareCode(Room room) {
    return _sharing.share(
      'Join "${room.name}" on BillSplit to split our room expenses.\n'
      'Invite code: ${room.inviteCode}',
    );
  }
}
