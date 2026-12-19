import 'dart:convert';

import 'package:bill_split/features/notifications/domain/services/room_push.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const data = {
    'notificationId': 'event',
    'recipientUid': 'user',
    'roomId': 'room',
    'roomName': 'Flat',
  };
  test(
    'a cold start waits until authentication and splash navigation finish',
    () {
      final taps = RoomPushTaps();
      final opened = <String>[];
      taps.accept(data);
      expect(opened, isEmpty);
      taps.attach('user', (id, name) => opened.add('$id/$name'));
      taps.detach();
      taps.attach('user', (id, _) => opened.add(id));
      expect(opened, ['room/Flat']);
    },
  );

  test(
    'foreground notification taps use the same route as background taps',
    () {
      final taps = RoomPushTaps();
      final opened = <String>[];
      taps.attach('user', (id, _) => opened.add(id));
      taps.accept(jsonEncode(data));
      expect(opened, ['room']);
    },
  );

  test('discards malformed and cross-account payloads', () {
    final taps = RoomPushTaps();
    final opened = <String>[];
    taps.accept(data);
    taps.attach('other', (id, _) => opened.add(id));
    taps.accept(jsonEncode(data));
    for (final bad in [
      '{',
      null,
      [],
      {},
      {...data, 'roomId': 'a/b'},
      {...data, 'notificationId': ''},
      {...data, 'recipientUid': null},
    ]) {
      expect(RoomPush.parse(bad), isNull);
      taps.accept(bad);
    }
    expect(opened, isEmpty);
  });
}
