import 'dart:convert';

/// Only routing information travels in the FCM data payload. The text is
/// provided by FCM, so foreground and background messages look the same.
class RoomPush {
  const RoomPush(this.id, this.uid, this.roomId, this.roomName);

  final String id;
  final String uid;
  final String roomId;
  final String roomName;

  static RoomPush? parse(Object? data) {
    if (data is! Map) return null;
    final id = data['notificationId'];
    final uid = data['recipientUid'];
    final room = data['roomId'];
    final name = data['roomName'];
    if (id is! String ||
        uid is! String ||
        room is! String ||
        name is! String ||
        [id, uid, room].any((s) => s.trim().isEmpty || s.contains('/'))) {
      return null;
    }
    return RoomPush(id, uid, room, name.isEmpty ? 'Room' : name);
  }
}

class RoomPushTaps {
  RoomPush? _pending;
  String? _uid;
  void Function(String, String)? _open;

  void attach(String uid, void Function(String, String) open) {
    _uid = uid;
    _open = open;
    final pending = _pending;
    _pending = null;
    if (pending != null) _route(pending);
  }

  void detach() {
    _open = null;
    _uid = null;
    _pending = null;
  }

  void accept(Object? data) {
    try {
      final push = RoomPush.parse(data is String ? jsonDecode(data) : data);
      if (push != null) _route(push);
    } on FormatException {
      // Ignore payloads from unsupported or older app versions.
    }
  }

  void _route(RoomPush push) {
    if (_open == null) {
      _pending = push;
    } else if (_uid == push.uid) {
      _open!(push.roomId, push.roomName);
    }
  }
}
