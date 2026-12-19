import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../rooms/board/presentation/screens/room_detail_screen.dart';
import '../../domain/models/app_notification.dart';
import '../../domain/services/notification_message.dart';
import '../providers/notification_inbox_state.dart';

/// Room activity remains available even when system alerts are turned off.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static final DateFormat _sameDay = DateFormat('h:mm a');
  static final DateFormat _older = DateFormat('d MMM, h:mm a');

  static String _timestamp(DateTime when) {
    final DateTime now = DateTime.now();
    final bool isToday =
        when.year == now.year && when.month == now.month && when.day == now.day;
    return isToday ? _sameDay.format(when) : _older.format(when);
  }

  void _open(BuildContext context, AppNotification notification) {
    if (!notification.read) {
      // Incidental to opening the room: a failure here must not block
      // navigation or throw an error at the user.
      unawaited(
        context
            .read<NotificationInboxState>()
            .markRead(notification.id)
            .catchError((Object _) {}),
      );
    }
    if (notification.roomId.isEmpty) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoomDetailScreen(
          roomId: notification.roomId,
          roomName: notification.roomName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NotificationInboxState inbox = context
        .watch<NotificationInboxState>();
    final List<AppNotification> items = inbox.items;

    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppTopBar(
        title: 'Activity',
        actions: [
          if (inbox.unreadCount > 0)
            TextButton(
              onPressed: () => inbox.markAllRead(),
              child: const Text(
                'Mark all read',
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: items.isEmpty
          ? const _EmptyInbox()
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppColors.lightBorder),
              itemBuilder: (context, index) {
                final AppNotification item = items[index];
                return _NotificationTile(
                  notification: item,
                  timestamp: _timestamp(item.createdAt),
                  onTap: () => _open(context, item),
                );
              },
            ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.timestamp,
    required this.onTap,
  });

  final AppNotification notification;
  final String timestamp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool unread = !notification.read;
    // A delete is the one event that took money off someone's balance
    // without asking, so it is the only one coloured as a warning.
    final bool removed = notification.type == NotificationType.expenseDeleted;
    final IconData icon = switch (notification.type) {
      NotificationType.expenseDeleted => Icons.remove_circle_outline,
      NotificationType.expenseEdited => Icons.edit_outlined,
      NotificationType.paymentSent ||
      NotificationType.paymentReceived => Icons.check_circle_outline,
      NotificationType.paymentReversed ||
      NotificationType.receiptReversed => Icons.undo_rounded,
      _ => Icons.receipt_long_outlined,
    };

    return ListTile(
      onTap: onTap,
      tileColor: unread ? AppColors.lightSurface : AppColors.lightBackground,
      leading: CircleAvatar(
        backgroundColor: removed
            ? AppColors.negativeAmount.withValues(alpha: 0.12)
            : AppColors.brandTeal.withValues(alpha: 0.18),
        child: Icon(
          icon,
          size: 20,
          color: removed ? AppColors.negativeAmount : AppColors.brandNavy,
        ),
      ),
      title: Text(
        NotificationMessage.body(notification),
        style: TextStyle(
          fontSize: 14,
          color: AppColors.lightTextPrimary,
          fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      subtitle: Text(
        '${NotificationMessage.title(notification)} · $timestamp',
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.lightTextSecondary,
        ),
      ),
      trailing: unread
          ? const Icon(Icons.circle, size: 9, color: AppColors.brandBlue)
          : null,
    );
  }
}

class _EmptyInbox extends StatelessWidget {
  const _EmptyInbox();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none,
              size: 44,
              color: AppColors.lightTextSecondary,
            ),
            SizedBox(height: 12),
            Text(
              'Nothing yet',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.lightTextPrimary,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'When someone in your rooms adds or removes an expense, '
              'it shows up here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
