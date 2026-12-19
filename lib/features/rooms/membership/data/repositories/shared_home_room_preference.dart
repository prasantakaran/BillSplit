import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/services/home_room_preference.dart';

class SharedHomeRoomPreference implements HomeRoomPreference {
  const SharedHomeRoomPreference();
  static const String _prefix = 'home_room_';

  @override
  Future<String?> read(String uid) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_prefix$uid');
  }

  @override
  Future<void> write(String uid, String roomId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$uid', roomId);
  }

  @override
  Future<void> clear(String uid) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefix$uid');
  }
}
