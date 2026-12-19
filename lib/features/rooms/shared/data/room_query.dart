import 'package:cloud_firestore/cloud_firestore.dart';

extension RoomQuery on Query<Map<String, dynamic>> {
  Stream<List<T>> watchRows<T>(
    T Function(String, Map<String, dynamic>) decode,
  ) => snapshots().map(
    (snapshot) => [for (final doc in snapshot.docs) decode(doc.id, doc.data())],
  );
}
