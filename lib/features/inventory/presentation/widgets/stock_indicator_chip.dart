import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Semantic stock availability indicator chip for inventory products.
class StockIndicatorChip extends StatelessWidget {
  /// Current available quantity.
  final int currentStock;

  /// Minimum threshold below which stock is considered low.
  final int minimumStock;

  /// Unit suffix displayed next to the quantity.
  final String unit;

  /// Creates a [StockIndicatorChip].
  const StockIndicatorChip({
    super.key,
    required this.currentStock,
    required this.minimumStock,
    this.unit = 'pcs',
  });

  @override
  Widget build(BuildContext context) {
    final Color fg;
    final Color bg;
    final IconData icon;
    final String label;

    if (currentStock <= 0) {
      fg = DriveOSColors.severityCrimson;
      bg = fg.withAlpha(25);
      icon = Icons.error_outline;
      label = 'Out of stock';
    } else if (currentStock <= minimumStock) {
      fg = const Color(0xFFB45309);
      bg = const Color(0xFFF59E0B).withAlpha(30);
      icon = Icons.warning_amber_rounded;
      label = 'Low stock';
    } else {
      fg = DriveOSColors.preventiveGreen;
      bg = fg.withAlpha(25);
      icon = Icons.check_circle_outline;
      label = 'In stock';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withAlpha(80)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            '$currentStock $unit · $label',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
