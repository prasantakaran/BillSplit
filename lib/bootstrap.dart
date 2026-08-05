import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/flavor/app_flavor.dart';
import 'core/utils/app_showcase_display_service.dart';
import 'features/notifications/presentation/services/local_notification_service.dart';
import 'firebase_options.dart';

/// Shared startup path for every flavor entrypoint.
Future<void> bootstrap(AppFlavor flavor) async {
  AppFlavorConfig.set(flavor);
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  AppShowcaseService.registerShowcaseView();
  // Before runApp so a cold start from tapping a notification can pick the
  // payload up rather than losing it. Guarded because anything thrown here
  // happens before runApp, so it takes the whole app down to a blank screen —
  // which is exactly what a missing notification icon did in release builds.
  // Losing notifications is bad; losing the app is worse.
  try {
    await LocalNotificationService.instance.init();
  } catch (e, stack) {
    debugPrint('Notification setup failed, continuing without it: $e\n$stack');
  }
  runApp(const BillSplitApp());
}
