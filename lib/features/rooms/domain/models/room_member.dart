import 'package:equatable/equatable.dart';

/// A person in a room, keyed by their Firebase Auth uid.
///
/// [upiId] is stored per member rather than per friend because in a room
/// anyone can end up owing anyone — settling up needs the *other* person's
/// payment handle, not just the current user's.
class RoomMember extends Equatable {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final String? upiId;
  final DateTime joinedAt;

  /// Set when someone moves out. They keep appearing in balances they took
  /// part in, but stop being a default participant on new expenses.
  final DateTime? leftAt;

  const RoomMember({
    required this.uid,
    required this.displayName,
    required this.joinedAt,
    this.photoUrl,
    this.upiId,
    this.leftAt,
  });

  bool get isActive => leftAt == null;

  factory RoomMember.fromMap(String uid, Map<String, dynamic> map) {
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

  @override
  List<Object?> get props => [
    uid,
    displayName,
    photoUrl,
    upiId,
    joinedAt,
    leftAt,
  ];

  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (upiId != null) 'upiId': upiId,
      'joinedAtMillis': joinedAt.millisecondsSinceEpoch,
      if (leftAt != null) 'leftAtMillis': leftAt!.millisecondsSinceEpoch,
    };
  }

  RoomMember copyWith({
    String? displayName,
    String? photoUrl,
    String? upiId,
    DateTime? leftAt,
  }) {
    return RoomMember(
      uid: uid,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      upiId: upiId ?? this.upiId,
      joinedAt: joinedAt,
      leftAt: leftAt ?? this.leftAt,
    );
  }
}
