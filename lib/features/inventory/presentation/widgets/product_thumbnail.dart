import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Rounded thumbnail for an inventory product, displaying its network or local
/// image when available and falling back to the DriveOS navy-gradient badge.
class ProductThumbnail extends StatelessWidget {
  /// Remote image URL, if available.
  final String? imageUrl;

  /// Optional local picked file path previewed before upload.
  final String? localFilePath;

  /// Outer square dimension in logical pixels.
  final double size;

  /// Corner radius in logical pixels.
  final double borderRadius;

  /// Creates a [ProductThumbnail].
  const ProductThumbnail({
    super.key,
    this.imageUrl,
    this.localFilePath,
    this.size = 48,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final local = localFilePath?.trim();
    final url = imageUrl?.trim();
    final hasLocal = local != null && local.isNotEmpty;
    final hasImage = url != null && url.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: DriveOSColors.primaryBlue.withAlpha(14),
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: DriveOSColors.borderSlate.withAlpha(140),
          ),
        ),
        child: hasLocal
            ? Image.file(
                File(local),
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _fallbackIcon(),
              )
            : hasImage
                ? Image.network(
                    url,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _fallbackIcon(),
                  )
                : _fallbackIcon(),
      ),
    );
  }

  Widget _fallbackIcon() {
    return Container(
      width: size,
      height: size,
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
            right: -size * 0.14,
            bottom: -size * 0.16,
            child: Icon(
              Icons.inventory_2_rounded,
              size: size * 0.92,
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
        ],
      ),
    );
  }
}
