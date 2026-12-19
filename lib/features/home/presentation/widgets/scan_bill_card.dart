import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';

/// Dashboard shortcut into the receipt scanner.
///
/// Laid out vertically because it now shares a row with the room tile — the
/// two quick actions sit side by side rather than stacked full width.
class ScanBillCard extends StatelessWidget {
  const ScanBillCard({super.key, required this.onTap});

  /// Keeps the two dashboard tiles the same height whatever their content.
  static const double tileHeight = 132;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: tileHeight,
      child: Material(
        borderRadius: AppRadii.panel,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.panel,
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.brandBlue, AppColors.brandTeal],
              ),
              borderRadius: AppRadii.panel,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: AppRadii.control,
                  ),
                  child: const Icon(
                    Icons.document_scanner_outlined,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const Spacer(),
                const Text(
                  'Scan a Bill',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Split a receipt in seconds',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
