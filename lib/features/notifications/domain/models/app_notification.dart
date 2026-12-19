import 'package:equatable/equatable.dart';

enum NotificationType {
  expenseAdded,
  expenseEdited,
  expenseDeleted,
  paymentSent,
  paymentReceived,
  paymentReversed,
  receiptReversed,
  unknown;

  static NotificationType parse(String? raw) {
    return NotificationType.values.firstWhere(
      (type) => type.name == raw,
      orElse: () => NotificationType.unknown,
    );
  }
}

class AppNotification extends Equatable {
  final String id;
  final NotificationType type;
  final String roomId;
  final String roomName;
  final String actorUid;
  final String actorName;
  final int amountPaise;

  /// The expense's item summary. Often empty — items are optional.
  final String description;

  final DateTime createdAt;
  final bool read;

  const AppNotification({
    required this.id,
    required this.type,
    required this.roomId,
    required this.roomName,
    required this.actorUid,
    required this.actorName,
    required this.amountPaise,
    required this.createdAt,
    this.description = '',
    this.read = false,
  });

  factory AppNotification.fromMap(String id, Map<String, dynamic> map) {
    return AppNotification(
      id: id,
      type: NotificationType.parse(map['type'] as String?),
      roomId: map['roomId'] as String? ?? '',
      roomName: map['roomName'] as String? ?? '',
      actorUid: map['actorUid'] as String? ?? '',
      actorName: map['actorName'] as String? ?? '',
      amountPaise: (map['amountPaise'] as num? ?? 0).toInt(),
      description: map['description'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['createdAtMillis'] as num? ?? 0).toInt(),
      ),
      read: map['read'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.name,
      'roomId': roomId,
      'roomName': roomName,
      'actorUid': actorUid,
      'actorName': actorName,
      'amountPaise': amountPaise,
      'description': description,
      'createdAtMillis': createdAt.millisecondsSinceEpoch,
      'read': read,
    };
  }

  @override
  List<Object?> get props => [
    id,
    type,
    roomId,
    roomName,
    actorUid,
    actorName,
    amountPaise,
    description,
    createdAt,
    read,
  ];
}
