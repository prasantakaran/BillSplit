/// One dashboard selection per signed-in account.
abstract interface class HomeRoomPreference {
  Future<String?> read(String uid);
  Future<void> write(String uid, String roomId);
  Future<void> clear(String uid);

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
