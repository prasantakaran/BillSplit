import '../../domain/models/room_member.dart';

extension RoomMemberMapper on RoomMember {
  static RoomMember fromMap(String uid, Map<String, dynamic> map) {
    final num? leftAtMillis = map['leftAtMillis'] as num?;
    return RoomMember(
      uid: uid,
      displayName: map['displayName'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      upiId: map['upiId'] as String?,
      joinedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['joinedAtMillis'] as num? ?? 0).toInt(),
      ),
      leftAt: leftAtMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(leftAtMillis.toInt()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (upiId != null) 'upiId': upiId,
      'joinedAtMillis': joinedAt.millisecondsSinceEpoch,
      if (leftAt != null) 'leftAtMillis': leftAt!.millisecondsSinceEpoch,
    };
  }
}
