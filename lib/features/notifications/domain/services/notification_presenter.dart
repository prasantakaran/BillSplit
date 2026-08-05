import '../models/app_notification.dart';

/// Whatever actually puts a notification in front of the user.
///
/// An interface rather than a direct call into the plugin so the inbox's
/// "have I already shown this one?" logic can be tested without a device.
abstract class NotificationPresenter {
  Future<void> show(AppNotification notification);

  /// Android 13+ only; older versions grant notifications at install time.
  Future<bool> requestPermission();
}
