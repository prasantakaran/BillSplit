import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radii.dart';

abstract final class AppTheme {
  static const _fontFamily = 'Outfit';

  static ThemeData get light => _buildTheme(Brightness.light);

  static ThemeData get dark => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
    );

    const panel = RoundedRectangleBorder(borderRadius: AppRadii.panel);
    const control = RoundedRectangleBorder(borderRadius: AppRadii.control);
    const buttonStyle = ButtonStyle(shape: WidgetStatePropertyAll(control));
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: _fontFamily,
      appBarTheme: const AppBarTheme(centerTitle: true),
      cardTheme: const CardThemeData(shape: panel),
      dialogTheme: const DialogThemeData(shape: panel),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(borderRadius: AppRadii.sheet),
      ),
      popupMenuTheme: const PopupMenuThemeData(shape: panel),
      chipTheme: const ChipThemeData(shape: control),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        shape: panel,
        elevation: 2,
      ),
      outlinedButtonTheme: const OutlinedButtonThemeData(style: buttonStyle),
      elevatedButtonTheme: const ElevatedButtonThemeData(style: buttonStyle),
      textButtonTheme: const TextButtonThemeData(style: buttonStyle),
      iconButtonTheme: const IconButtonThemeData(style: buttonStyle),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: control,
          textStyle: const TextStyle(
            fontFamily: _fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: AppRadii.control),
      ),
    );
  }
}
