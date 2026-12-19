import '../../../../core/utils/currency_formatter.dart';
import '../../../rooms/shared/domain/money.dart';
import '../models/app_notification.dart';

/// Turns an [AppNotification] into the two lines Android shows.
///
/// Kept free of Flutter and Firestore so the wording can be tested directly.
abstract final class NotificationMessage {
  /// The room is the title — it is what tells someone in three rooms which one
  /// this is about.
  static String title(AppNotification notification) =>
      notification.roomName.isEmpty ? 'Room activity' : notification.roomName;

  static String body(AppNotification notification) {
    final String who = notification.actorName.trim().isEmpty
        ? 'Someone'
        : notification.actorName.trim();
    final String amount = CurrencyFormatter.format(
      Money.toRupees(notification.amountPaise),
    );

    switch (notification.type) {
      case NotificationType.expenseAdded:
        final String what = notification.description.trim();
        // Items are optional on an expense, so the description is often empty.
        return what.isEmpty
            ? '$who added $amount'
            : '$who added $amount · $what';
      case NotificationType.expenseEdited:
        final String what = notification.description.trim();
        // The amount is the corrected one, which is usually the reason the
        // entry was touched at all.
        return what.isEmpty
            ? '$who corrected an expense to $amount'
            : '$who corrected an expense to $amount · $what';
      case NotificationType.expenseDeleted:
        return '$who deleted an expense of $amount';
      case NotificationType.paymentSent:
        return '$who confirmed your payment of $amount';
      case NotificationType.paymentReceived:
        return '$who paid you $amount';
      case NotificationType.paymentReversed:
        return '$who reversed your payment of $amount';
      case NotificationType.receiptReversed:
        return 'You reversed a payment of $amount from $who';
      case NotificationType.unknown:
        return '$who updated this room';
    }
  }
}
