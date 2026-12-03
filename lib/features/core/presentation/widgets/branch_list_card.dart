import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_navy_banner_fallback.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';

/// Image-first DriveOS branch card supporting cover photos with a navy-gradient
/// fallback.
class BranchListCard extends StatelessWidget {
  /// The branch represented by this card.
  final Branch branch;

  /// Whether this branch is currently focused.
  final bool isFocused;

  /// Whether this branch matches the active session branch.
  final bool isCurrentSession;

  /// Callback invoked when the card is tapped.
  final VoidCallback onTap;

  /// Callback invoked when the user clicks the primary Enter button.
  final VoidCallback onEnter;

  /// Optional callback invoked when the user taps Edit.
  final VoidCallback? onEdit;

  /// Creates a [BranchListCard].
  const BranchListCard({
    super.key,
    required this.branch,
    required this.isFocused,
    required this.isCurrentSession,
    required this.onTap,
    required this.onEnter,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final borderColor = isCurrentSession
        ? DriveOSColors.primaryBlue
        : const Color(0xFFE2E8F0);

    return Material(
      key: Key('branch_card_${branch.code}'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: isCurrentSession ? 3 : 1,
      shadowColor: const Color(0xFF0F172A).withValues(alpha: 0.10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: borderColor,
              width: isCurrentSession ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BranchCoverBanner(
                branch: branch,
                isCurrentSession: isCurrentSession,
                onEdit: onEdit,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      branch.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: DriveOSColors.graphiteText,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _MetadataRow(
                      icon: Icons.place_outlined,
                      text: branch.address,
                      maxLines: 2,
                    ),
                    if (branch.phone.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      _MetadataRow(
                        icon: Icons.phone_outlined,
                        text: branch.phone,
                      ),
                    ],
                    const SizedBox(height: 14),
                    DriveOSLiquidButton(
                      key: Key('btn_enter_branch_${branch.code}'),
                      icon: Icons.arrow_forward_rounded,
                      label: loc.translate('enter_branch'),
                      expand: true,
                      height: 44,
                      borderRadius: 12,
                      onPressed: onEnter,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BranchCoverBanner extends StatelessWidget {
  const _BranchCoverBanner({
    required this.branch,
    required this.isCurrentSession,
    this.onEdit,
  });

  final Branch branch;
  final bool isCurrentSession;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final hasImage =
        branch.bannerImageUrl != null && branch.bannerImageUrl!.isNotEmpty;
    final hasCoords = branch.latitude != null && branch.longitude != null;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
      child: SizedBox(
        height: 124,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              Image.network(
                branch.bannerImageUrl!,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const DriveOSNavyBannerFallback();
                },
                errorBuilder: (_, _, _) => const DriveOSNavyBannerFallback(),
              )
            else
              const DriveOSNavyBannerFallback(),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF0F172A).withValues(alpha: 0.28),
                    const Color(0xFF0F172A).withValues(alpha: 0.65),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  if (branch.code.isNotEmpty)
                    _BannerPill(
                      label: branch.code,
                      background:
                          const Color(0xFF0F172A).withValues(alpha: 0.72),
                      foreground: Colors.white,
                      borderColor: Colors.white.withValues(alpha: 0.25),
                    ),
                  const Spacer(),
                  const _BranchStatusPill(),
                ],
              ),
            ),
            if (isCurrentSession || hasCoords || onEdit != null)
              Positioned(
                bottom: 10,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    if (isCurrentSession) ...[
                      const _BannerPill(
                        label: 'CURRENT',
                        icon: Icons.check_circle_rounded,
                        background: DriveOSColors.secondaryTeal,
                        foreground: Colors.white,
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (hasCoords)
                      _BannerPill(
                        label: 'On Map',
                        icon: Icons.location_on_rounded,
                        background: Colors.white.withValues(alpha: 0.92),
                        foreground: DriveOSColors.primaryBlue,
                      ),
                    const Spacer(),
                    if (onEdit != null)
                      Material(
                        key: Key('btn_edit_branch_${branch.code}'),
                        color: Colors.white.withAlpha(32),
                        shape: const CircleBorder(),
                        child: IconButton(
                          onPressed: onEdit,
                          icon: const Icon(
                            Icons.photo_camera_outlined,
                            size: 16,
                            color: Colors.white,
                          ),
                          constraints: const BoxConstraints.tightFor(
                            width: 34,
                            height: 34,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BannerPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;
  final Color? borderColor;

  const _BannerPill({
    required this.label,
    this.icon,
    required this.background,
    required this.foreground,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: foreground,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({
    required this.icon,
    required this.text,
    this.maxLines = 1,
  });

  final IconData icon;
  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: const Color(0xFF64748B)),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF475569),
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _BranchStatusPill extends StatelessWidget {
  const _BranchStatusPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.5,
            height: 6.5,
            decoration: const BoxDecoration(
              color: DriveOSColors.preventiveGreen,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          const Text(
            'ACTIVE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: DriveOSColors.preventiveGreen,
            ),
          ),
        ],
      ),
    );
  }
}
