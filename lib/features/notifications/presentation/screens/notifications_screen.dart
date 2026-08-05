import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../rooms/presentation/screens/room_detail_screen.dart';
import '../../domain/models/app_notification.dart';
import '../../domain/services/notification_message.dart';
import '../providers/notification_inbox_state.dart';

/// The inbox of recent room activity.
///
/// This is what makes the design's weak spot survivable: while the app is
/// force-stopped no notification can be posted, so the list is where those
/// events are picked up on the next open.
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
        context.read<NotificationInboxState>().markRead(notification.id).
            catchError((Object _) {}),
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
    final NotificationInboxState inbox = context.watch<NotificationInboxState>();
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

    return ListTile(
      onTap: onTap,
      tileColor: unread ? AppColors.lightSurface : AppColors.lightBackground,
      leading: CircleAvatar(
        backgroundColor: notification.type == NotificationType.expenseDeleted
            ? AppColors.negativeAmount.withValues(alpha: 0.12)
            : AppColors.brandTeal.withValues(alpha: 0.18),
        child: Icon(
          notification.type == NotificationType.expenseDeleted
              ? Icons.remove_circle_outline
              : Icons.receipt_long_outlined,
          size: 20,
          color: notification.type == NotificationType.expenseDeleted
              ? AppColors.negativeAmount
              : AppColors.brandNavy,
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
