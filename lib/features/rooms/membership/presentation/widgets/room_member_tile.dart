import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../domain/models/room_member.dart';
import 'member_avatar.dart';

class RoomMemberTile extends StatelessWidget {
  const RoomMemberTile({
    super.key,
    required this.member,
    required this.isOwner,
    required this.isMe,
    this.onEditUpi,
  });

  final RoomMember member;
  final bool isOwner;
  final bool isMe;
  final VoidCallback? onEditUpi;

  @override
  Widget build(BuildContext context) {
    final String subtitle = member.isActive
        ? (member.upiId ?? (isMe ? 'Add your UPI ID' : 'No UPI ID'))
        : 'Left the room';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightSurface,
        borderRadius: AppRadii.panel,
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        children: [
          MemberAvatar(member: member),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '${member.displayName} (you)' : member.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: member.isActive
                        ? AppColors.lightTextPrimary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (isOwner)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.workspace_premium_outlined,
                size: 18,
                color: AppColors.brandTeal,
              ),
            ),
          if (onEditUpi != null)
            IconButton(
              tooltip: 'Edit your UPI ID',
              onPressed: onEditUpi,
              icon: const Icon(
                Icons.edit_outlined,
                size: 18,
                color: AppColors.brandBlue,
              ),
            ),
        ],
      ),
    );
  }
}
