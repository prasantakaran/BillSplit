import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../domain/models/room_member.dart';

/// Circular initial for a room member, tinted deterministically from their
/// uid so the same person keeps the same colour everywhere in the app.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({super.key, required this.member, this.size = 36});

  final RoomMember member;
  final double size;

  static const List<Color> _palette = [
    AppColors.brandBlue,
    AppColors.brandTeal,
    AppColors.brandNavy,
    AppColors.warning,
    AppColors.positiveAmount,
  ];

  static Color colorFor(String uid) {
    if (uid.isEmpty) {
      return AppColors.brandBlue;
    }
    final int hash = uid.codeUnits.fold(0, (sum, unit) => sum + unit);
    return _palette[hash % _palette.length];
  }

  String get _initial {
    final String name = member.displayName.trim();
    return name.isEmpty ? '?' : name[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final Color color = colorFor(member.uid);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: member.isActive ? 0.14 : 0.07),
        border: Border.all(
          color: color.withValues(alpha: member.isActive ? 0.35 : 0.18),
        ),
      ),
      child: Text(
        _initial,
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          color: color.withValues(alpha: member.isActive ? 1 : 0.5),
        ),
      ),
    );
  }
}
