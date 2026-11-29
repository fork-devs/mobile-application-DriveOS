import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Standard circular empty-state icon badge used across DriveOS sections
/// when an API query or active filter returns no records.
class DriveOSEmptyStateIcon extends StatelessWidget {
  /// Icon displayed at the center of the badge.
  final IconData icon;

  /// Optional accent color override; defaults to neutral slate on white.
  final Color? color;

  /// Outer diameter of the circular badge.
  final double size;

  /// Size of [icon] inside the badge.
  final double iconSize;

  /// Creates a [DriveOSEmptyStateIcon].
  const DriveOSEmptyStateIcon({
    super.key,
    this.icon = Icons.inventory_2_outlined,
    this.color,
    this.size = 64,
    this.iconSize = 28,
  });

  @override
  Widget build(BuildContext context) {
    final hasCustomColor = color != null;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: hasCustomColor ? Colors.white : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: hasCustomColor
              ? color!.withValues(alpha: 0.28)
              : DriveOSColors.borderSlate,
        ),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: color ?? const Color(0xFF64748B),
      ),
    );
  }
}
