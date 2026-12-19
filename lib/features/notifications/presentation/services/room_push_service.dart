import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../../firebase_options.dart';
import '../../domain/services/room_push.dart';

@pragma('vm:entry-point')
Future<void> onBackgroundPush(RemoteMessage message) async {
  // Android posts the notification payload even while Dart is suspended.
  // Calling show() here would display the same event twice.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class RoomPushService with WidgetsBindingObserver {
  RoomPushService._();
  static final instance = RoomPushService._();
  static const _channel = AndroidNotificationChannel(
    'room_activity',
    'Room activity',
    description: 'Expense additions, edits and deletions in your rooms.',
    importance: Importance.high,
  );

  final taps = RoomPushTaps();
  final _local = FlutterLocalNotificationsPlugin();
  final _seen = <String>{};
  String? _installation;
  bool _prompted = false;
  bool _signingOut = false;
  bool _localReady = false;
  Future<void> _work = Future.value();
  Timer? _retry;
  String? _registeredUid;
  String? _registeredToken;
  DateTime? _lastWrite;

  Future<void> start() async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        _installation != null) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    const key = 'push_installation_id';
    _installation = prefs.getString(key) ?? const Uuid().v4();
    await prefs.setString(key, _installation!);
    try {
      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
        onDidReceiveNotificationResponse: (tap) => taps.accept(tap.payload),
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
      _localReady = true;
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        taps.accept(launch?.notificationResponse?.payload);
      }
    } catch (error) {
      debugPrint('Foreground notifications unavailable: $error');
    }

    WidgetsBinding.instance.addObserver(this);
    FirebaseMessaging.onMessage.listen(_foreground);
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => taps.accept(message.data),
    );
    FirebaseAuth.instance.authStateChanges().listen((user) {
      _seen.clear();
      if (user == null) {
        _retry?.cancel();
        _registeredUid = null;
        _registeredToken = null;
        return;
      }
      _signingOut = false;
      _scheduleRegistration();
    });
    FirebaseMessaging.instance.onTokenRefresh.listen(
      (_) => _scheduleRegistration(),
      onError: (Object _) => _retryLater(),
    );
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) taps.accept(initial.data);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleRegistration();
  }

  DocumentReference<Map<String, dynamic>> _device(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(_installation!);

  void _retryLater() {
    _retry?.cancel();
    if (!_signingOut) {
      _retry = Timer(const Duration(minutes: 1), _scheduleRegistration);
    }
  }

  void _scheduleRegistration() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _signingOut) return;
    _work = _work.then((_) => _register(uid)).catchError((Object error) {
      // Log error codes only. A messaging error may include a registration token.
      debugPrint(
        'Push registration failed: ${error is FirebaseException ? error.code : error.runtimeType}',
      );
      _retryLater();
    });
  }

  Future<void> _register(String uid) async {
    bool current() =>
        !_signingOut && FirebaseAuth.instance.currentUser?.uid == uid;
    if (!current()) return;
    final messaging = FirebaseMessaging.instance;
    final settings = _prompted
        ? await messaging.getNotificationSettings()
        : await messaging.requestPermission();
    _prompted = true;
    if (!current()) return;
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      _registeredUid = null;
      await _device(uid).delete().timeout(const Duration(seconds: 12));
      return;
    }
    final token = await messaging.getToken().timeout(
      const Duration(seconds: 20),
    );
    if (!current()) return;
    if (token == null || token.isEmpty) {
      _retryLater();
      return;
    }
    if (_registeredUid == uid &&
        _registeredToken == token &&
        _lastWrite != null &&
        DateTime.now().difference(_lastWrite!) < const Duration(hours: 12)) {
      return;
    }
    await _device(uid)
        .set({
          'token': token,
          'platform': 'android',
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .timeout(const Duration(seconds: 12));
    _retry?.cancel();
    _registeredUid = uid;
    _registeredToken = token;
    _lastWrite = DateTime.now();
    debugPrint('Room push registration saved');
  }

  Future<void> _foreground(RemoteMessage message) async {
    final push = RoomPush.parse(message.data);
    final alert = message.notification;
    if (!_localReady ||
        _signingOut ||
        push == null ||
        alert == null ||
        push.uid != FirebaseAuth.instance.currentUser?.uid ||
        !_seen.add(push.id)) {
      return;
    }
    if (_seen.length > 128) _seen.remove(_seen.first);
    try {
      await _local.show(
        0,
        alert.title,
        alert.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            tag: push.id,
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_notification',
          ),
        ),
        payload: jsonEncode(message.data),
      );
    } catch (error) {
      _seen.remove(push.id);
      debugPrint('Could not show room push: ${error.runtimeType}');
    }
  }

  // Remove the registration while Firestore still knows the account owner.
  Future<void> signOut() async {
    if (_installation == null) return;
    _signingOut = true;
    _retry?.cancel();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _work;
    var removed = false;
    try {
      await _device(uid).delete().timeout(const Duration(seconds: 10));
      removed = true;
    } catch (_) {
      // Invalidating the FCM token also revokes access if Firestore is offline.
    }
    try {
      await FirebaseMessaging.instance.deleteToken().timeout(
        const Duration(seconds: 10),
      );
    } catch (_) {
      if (!removed) {
        _signingOut = false;
        _retryLater();
        rethrow;
      }
    }
    taps.detach();
    _registeredUid = null;
    _registeredToken = null;
    if (_localReady) {
      try {
        await _local.cancelAll();
      } catch (_) {
        debugPrint('Could not clear notification tray');
      }
    }
  }
}
