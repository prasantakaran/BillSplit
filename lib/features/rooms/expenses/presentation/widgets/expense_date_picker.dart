import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../providers/room_expense_draft.dart';

Future<void> pickExpenseDate(
  BuildContext context,
  RoomExpenseDraft draft,
) async {
  final DateTime? picked = await showDatePicker(
    context: context,
    initialDate: draft.spentAt,
    firstDate: DateTime(2020),
    lastDate: DateTime.now().add(const Duration(days: 1)),
    builder: (context, child) {
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0),
        child: Transform.scale(
          scale: 0.85,
          child: Theme(
            data: Theme.of(context).copyWith(
              datePickerTheme: DatePickerThemeData(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: AppRadii.badge),
                headerBackgroundColor: AppColors.brandNavy,
                headerForegroundColor: Colors.white,
                headerHeadlineStyle: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                headerHelpStyle: const TextStyle(
                  fontSize: 13,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
                weekdayStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.lightTextSecondary,
                ),
                dayStyle: const TextStyle(fontSize: 14),
                dayForegroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return Colors.white;
                  }
                  if (states.contains(WidgetState.disabled)) {
                    return AppColors.lightTextSecondary;
                  }
                  return AppColors.lightTextPrimary;
                }),
                dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return AppColors.brandNavy;
                  }
                  return Colors.transparent;
                }),
                dayOverlayColor: WidgetStateProperty.all(
                  AppColors.brandTeal.withValues(alpha: 0.08),
                ),
                todayForegroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return Colors.white;
                  }
                  return AppColors.brandNavy;
                }),
                todayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return AppColors.brandNavy;
                  }
                  return Colors.transparent;
                }),
                todayBorder: const BorderSide(
                  color: AppColors.brandNavy,
                  width: 1.5,
                ),
                yearForegroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return Colors.white;
                  }
                  return AppColors.brandNavy;
                }),
                yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return AppColors.brandNavy;
                  }
                  return Colors.transparent;
                }),
                yearOverlayColor: WidgetStateProperty.all(
                  AppColors.brandTeal.withValues(alpha: 0.08),
                ),
                surfaceTintColor: Colors.transparent,
                elevation: 8,
                shadowColor: AppColors.brandTeal.withValues(alpha: 0.2),
                confirmButtonStyle: TextButton.styleFrom(
                  foregroundColor: AppColors.brandNavy,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                cancelButtonStyle: TextButton.styleFrom(
                  foregroundColor: AppColors.brandBlue,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                dividerColor: Colors.transparent,
              ),
            ),
            child: child!,
          ),
        ),
      );
    },
  );
  if (picked != null) {
    // Keep the time of day so several entries on one date stay in the
    // order they were added.
    draft.setDate(
      DateTime(
        picked.year,
        picked.month,
        picked.day,
        draft.spentAt.hour,
        draft.spentAt.minute,
      ),
    );
  }
}
