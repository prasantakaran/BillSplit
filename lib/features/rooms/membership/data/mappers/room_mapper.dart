import '../../domain/models/room.dart';

extension RoomMapper on Room {
  static Room fromMap(String id, Map<String, dynamic> map) {
    return Room(
      id: id,
      name: map['name'] as String? ?? '',
      ownerUid: map['ownerUid'] as String? ?? '',
      inviteCode: map['inviteCode'] as String? ?? '',
      memberUids: List<String>.from(map['memberUids'] as List? ?? const []),
      currentCycleId: map['currentCycleId'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['createdAtMillis'] as num? ?? 0).toInt(),
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'ownerUid': ownerUid,
      'inviteCode': inviteCode,
      'memberUids': memberUids,
      'currentCycleId': currentCycleId,
      'createdAtMillis': createdAt.millisecondsSinceEpoch,
    };
  }
}
