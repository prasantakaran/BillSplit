import 'package:equatable/equatable.dart';

/// A shared household ledger. Unlike bills, a room lives outside
/// `users/{uid}` so every member reads and writes the same documents.
class Room extends Equatable {
  final String id;
  final String name;
  final String ownerUid;
  final String inviteCode;

  /// Mirrors the `members` subcollection so `watchMyRooms` can query rooms
  /// with a single `arrayContains` instead of a collection group scan.
  final List<String> memberUids;

  final String currentCycleId;
  final DateTime createdAt;

  const Room({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.inviteCode,
    required this.currentCycleId,
    required this.createdAt,
    this.memberUids = const [],
  });

  @override
  List<Object?> get props => [
    id,
    name,
    ownerUid,
    inviteCode,
    memberUids,
    currentCycleId,
    createdAt,
  ];

  Room copyWith({
    String? name,
    String? inviteCode,
    List<String>? memberUids,
    String? currentCycleId,
  }) {
    return Room(
      id: id,
      name: name ?? this.name,
      ownerUid: ownerUid,
      inviteCode: inviteCode ?? this.inviteCode,
      memberUids: memberUids ?? this.memberUids,
      currentCycleId: currentCycleId ?? this.currentCycleId,
      createdAt: createdAt,
    );
  }
}
