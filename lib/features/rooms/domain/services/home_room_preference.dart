import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which room a user pinned to their dashboard.
///
/// Keyed by uid so two accounts on one device don't inherit each other's
/// choice. Only meaningful when someone belongs to more than one room — with
/// a single room the dashboard just shows it.
abstract final class HomeRoomPreference {
  static const String _prefix = 'home_room_';

  static Future<String?> read(String uid) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_prefix$uid');
  }

  static Future<void> write(String uid, String roomId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$uid', roomId);
  }

  static Future<void> clear(String uid) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefix$uid');
  }

  /// Which room the dashboard should show.
  ///
  /// Falls back to the newest room when the stored choice has been left or
  /// deleted, so the tile never ends up pointing at nothing.
  static String? resolve({
    required List<String> availableRoomIds,
    required String? storedRoomId,
  }) {
    if (availableRoomIds.isEmpty) {
      return null;
    }
    if (storedRoomId != null && availableRoomIds.contains(storedRoomId)) {
      return storedRoomId;
    }
    return availableRoomIds.first;
  }
}
