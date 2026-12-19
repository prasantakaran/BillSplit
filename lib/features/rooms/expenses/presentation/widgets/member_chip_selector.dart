import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../membership/domain/models/room_member.dart';

/// Row of tappable name chips used to pick who shares a cost.
class MemberChipSelector extends StatelessWidget {
  const MemberChipSelector({
    super.key,
    required this.members,
    required this.selectedUids,
    required this.onToggle,
    this.dense = false,
  });

  final List<RoomMember> members;
  final List<String> selectedUids;
  final ValueChanged<String> onToggle;

  /// Tighter styling for the per-item rows, where several selectors stack.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final RoomMember member in members)
          _Chip(
            label: member.displayName,
            selected: selectedUids.contains(member.uid),
            dense: dense,
            onTap: () => onToggle(member.uid),
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.dense,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool dense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.brandBlue.withValues(alpha: 0.12)
          : AppColors.lightSurface,
      borderRadius: AppRadii.control,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.control,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 10 : 14,
            vertical: dense ? 6 : 9,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.control,
            border: Border.all(
              color: selected ? AppColors.brandBlue : AppColors.lightBorder,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                size: dense ? 14 : 16,
                color: selected
                    ? AppColors.brandBlue
                    : AppColors.lightTextSecondary,
              ),
              SizedBox(width: dense ? 5 : 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: dense ? 12.5 : 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected
                      ? AppColors.brandNavy
                      : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
