import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../domain/models/app_notification.dart';
import '../../domain/services/notification_message.dart';
import '../../domain/services/notification_presenter.dart';

/// Raises the OS notification on *this* device.
///
/// Nothing here talks to FCM. Sending a push to another user's phone needs the
/// FCM v1 API, which needs a service-account key that cannot safely live in an
/// APK — so the trusted sender would have to be a Cloud Function, and those
/// need the Blaze plan. Instead each device watches its own Firestore inbox
/// and posts the notification itself. The consequence, which is real: while
/// the app is force-stopped there is no listener, so nothing arrives until it
/// is opened again.
class LocalNotificationService implements NotificationPresenter {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'room_activity',
    'Room activity',
    description: 'Expenses added or removed in rooms you belong to.',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialised = false;

  /// Set by the app layer once a Navigator exists.
  void Function(String roomId, String roomName)? _onRoomSelected;

  /// Held when a tap arrives before the handler is attached — which is exactly
  /// what happens when a cold start comes from tapping a notification.
  String? _pendingPayload;

  Future<void> init() async {
    if (_initialised) {
      return;
    }
    _initialised = true;

    // The launcher icon is a stand-in. Android renders the small icon as a
    // silhouette, so a dedicated white-on-transparent drawable would look
    // better than the full-colour logo.
    const InitializationSettings settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) =>
          _handlePayload(response.payload),
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    // Cold start from a tray tap: the response callback never fires, the
    // payload only shows up here.
    final NotificationAppLaunchDetails? launch = await _plugin
        .getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _pendingPayload = launch?.notificationResponse?.payload;
    }
  }

  /// Wires up navigation. Replays a tap that arrived before this was called.
  void setRoomSelectedHandler(
    void Function(String roomId, String roomName) handler,
  ) {
    _onRoomSelected = handler;
    final String? pending = _pendingPayload;
    if (pending != null) {
      _pendingPayload = null;
      _handlePayload(pending);
    }
  }

  @override
  Future<bool> requestPermission() async {
    final bool? granted = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    return granted ?? true;
  }

  @override
  Future<void> show(AppNotification notification) {
    return _plugin.show(
      // Firestore ids are unique per event, so distinct notifications never
      // collide and a re-delivery of the same one replaces it in place.
      notification.id.hashCode,
      NotificationMessage.title(notification),
      NotificationMessage.body(notification),
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          // Several members can shop on the same day; stacking them under the
          // room keeps the tray from filling up with near-identical lines.
          groupKey: 'room_${notification.roomId}',
        ),
      ),
      payload: jsonEncode({
        'roomId': notification.roomId,
        'roomName': notification.roomName,
      }),
    );
  }

  void _handlePayload(String? payload) {
    final void Function(String, String)? handler = _onRoomSelected;
    if (payload == null || payload.isEmpty) {
      return;
    }
    if (handler == null) {
      _pendingPayload = payload;
      return;
    }

    try {
      final Map<String, dynamic> data =
          jsonDecode(payload) as Map<String, dynamic>;
      final String roomId = data['roomId'] as String? ?? '';
      if (roomId.isEmpty) {
        return;
      }
      handler(roomId, data['roomName'] as String? ?? 'Room');
    } on FormatException catch (e) {
      debugPrint('Ignoring malformed notification payload: $e');
    }
  }
}
