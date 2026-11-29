import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Shared DriveOS navy-gradient banner fallback with a subtle watermark icon,
/// used when a branch or vehicle has no uploaded cover photo.
class DriveOSNavyBannerFallback extends StatelessWidget {
  /// Watermark icon displayed in the bottom-right corner.
  final IconData watermarkIcon;

  /// Creates a [DriveOSNavyBannerFallback].
  const DriveOSNavyBannerFallback({
    super.key,
    this.watermarkIcon = Icons.store_mall_directory_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), DriveOSColors.primaryBlue],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            bottom: -18,
            child: Icon(
              watermarkIcon,
              size: 112,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }
}
