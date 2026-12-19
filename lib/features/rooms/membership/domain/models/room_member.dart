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

  @override
  List<Object?> get props => [
    uid,
    displayName,
    photoUrl,
    upiId,
    joinedAt,
    leftAt,
  ];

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
