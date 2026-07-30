import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../../../shared/data/firestore_guard.dart';
import '../../domain/cycle_id.dart';
import '../../domain/invite_code_generator.dart';
import '../../domain/models/room.dart';
import '../../domain/models/room_member.dart';
import '../../domain/repositories/rooms_repository.dart';

class RoomsRepositoryImpl implements RoomsRepository {
  static const Uuid _uuid = Uuid();

  /// How many times to look for an unused invite code before giving up. The
  /// alphabet gives 31^6 combinations, so a collision is already unlikely;
  /// the security rules reject a genuine race as a backstop.
  static const int _codeAttempts = 5;

  final FirebaseFirestore _firestore;
  final String _uid;

  RoomsRepositoryImpl({required FirebaseFirestore firestore, required String uid})
    : _firestore = firestore,
      _uid = uid;

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _firestore.collection('rooms');

  CollectionReference<Map<String, dynamic>> get _roomCodes =>
      _firestore.collection('roomCodes');

  CollectionReference<Map<String, dynamic>> _members(String roomId) =>
      _rooms.doc(roomId).collection('members');

  @override
  Stream<List<Room>> watchMyRooms() {
    return _rooms
        .where('memberUids', arrayContains: _uid)
        .orderBy('createdAtMillis', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Room.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<Room?> watchRoom(String roomId) {
    return _rooms
        .doc(roomId)
        .snapshots()
        .map(
          (doc) => doc.exists ? Room.fromMap(doc.id, doc.data()!) : null,
        );
  }

  @override
  Stream<List<RoomMember>> watchMembers(String roomId) {
    return _members(roomId)
        .orderBy('joinedAtMillis')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => RoomMember.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<Room> createRoom({
    required String name,
    required RoomMember owner,
  }) {
    return guardFirestore(() async {
      final String code = await _reserveInviteCode();
      final String roomId = _uuid.v4();
      final DateTime now = DateTime.now();

      final Room room = Room(
        id: roomId,
        name: name,
        ownerUid: owner.uid,
        inviteCode: code,
        memberUids: [owner.uid],
        currentCycleId: CycleId.forDate(now),
        createdAt: now,
      );

      final WriteBatch batch = _firestore.batch();
      batch.set(_rooms.doc(roomId), room.toMap());
      batch.set(_members(roomId).doc(owner.uid), owner.toMap());
      batch.set(_roomCodes.doc(code), {
        'roomId': roomId,
        'createdAtMillis': now.millisecondsSinceEpoch,
      });
      await batch.commit();

      return room;
    });
  }

  @override
  Future<String> joinRoomByCode({
    required String code,
    required RoomMember member,
  }) {
    return guardFirestore(() async {
      final String normalized = InviteCodeGenerator.normalize(code);
      final DocumentSnapshot<Map<String, dynamic>> codeDoc = await _roomCodes
          .doc(normalized)
          .get();

      final String? roomId = codeDoc.data()?['roomId'] as String?;
      if (!codeDoc.exists || roomId == null || roomId.isEmpty) {
        throw const InviteCodeException(
          'That invite code doesn\'t match any room.',
        );
      }

      // The member document must land before memberUids is updated: until it
      // exists the security rules do not consider this user a member, and the
      // room update is only permitted through the narrower self-join clause.
      final WriteBatch batch = _firestore.batch();
      batch.set(_members(roomId).doc(member.uid), member.toMap());
      batch.update(_rooms.doc(roomId), {
        'memberUids': FieldValue.arrayUnion([member.uid]),
      });
      await batch.commit();

      return roomId;
    });
  }

  @override
  Future<void> updateMember({
    required String roomId,
    required RoomMember member,
  }) {
    return guardFirestore(
      () => _members(roomId).doc(member.uid).set(member.toMap()),
    );
  }

  @override
  Future<void> renameRoom({required String roomId, required String name}) {
    return guardFirestore(() => _rooms.doc(roomId).update({'name': name}));
  }

  @override
  Future<String> regenerateInviteCode(Room room) {
    return guardFirestore(() async {
      final String code = await _reserveInviteCode();

      final WriteBatch batch = _firestore.batch();
      batch.set(_roomCodes.doc(code), {
        'roomId': room.id,
        'createdAtMillis': DateTime.now().millisecondsSinceEpoch,
      });
      if (room.inviteCode.isNotEmpty) {
        batch.delete(_roomCodes.doc(room.inviteCode));
      }
      batch.update(_rooms.doc(room.id), {'inviteCode': code});
      await batch.commit();

      return code;
    });
  }

  @override
  Future<void> leaveRoom({required String roomId, required String uid}) {
    // The member document is kept (flagged with leftAt) so past cycles can
    // still resolve the person's name; dropping out of memberUids is what
    // takes the room off their list.
    return guardFirestore(() async {
      final WriteBatch batch = _firestore.batch();
      batch.update(_members(roomId).doc(uid), {
        'leftAtMillis': DateTime.now().millisecondsSinceEpoch,
      });
      batch.update(_rooms.doc(roomId), {
        'memberUids': FieldValue.arrayRemove([uid]),
      });
      await batch.commit();
    });
  }

  /// Finds an invite code that isn't already taken.
  Future<String> _reserveInviteCode() async {
    for (int attempt = 0; attempt < _codeAttempts; attempt++) {
      final String code = InviteCodeGenerator.generate();
      final DocumentSnapshot<Map<String, dynamic>> existing = await _roomCodes
          .doc(code)
          .get();
      if (!existing.exists) {
        return code;
      }
    }
    throw const InviteCodeException(
      'Could not generate an invite code. Please try again.',
    );
  }
}
