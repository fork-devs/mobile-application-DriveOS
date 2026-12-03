import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/minimalist_map_config.dart';

/// Interactive MapLibre + OpenFreeMap Positron vector map displaying animated,
/// reactive branch pins with inline summary badges and a compact floating
/// preview card.
class BranchMapView extends StatefulWidget {
  /// All branches available for display.
  final List<Branch> branches;

  /// Currently selected branch, if any.
  final Branch? selectedBranch;

  /// Callback invoked when the user enters a branch from the preview card.
  final ValueChanged<Branch> onEnterBranch;

  /// Optional callback invoked when creating a new branch.
  final VoidCallback? onCreateBranch;

  /// Creates a [BranchMapView].
  const BranchMapView({
    super.key,
    required this.branches,
    this.selectedBranch,
    required this.onEnterBranch,
    this.onCreateBranch,
  });

  @override
  State<BranchMapView> createState() => _BranchMapViewState();
}

class _BranchMapViewState extends State<BranchMapView>
    with SingleTickerProviderStateMixin {
  MapLibreMapController? _mapController;
  late final AnimationController _pulseController;
  Branch? _focusedBranch;
  bool _showCard = true;
  bool _styleLoaded = false;
  bool _updatingPositions = false;
  Size _mapViewportSize = Size.zero;
  Map<String, math.Point<double>> _pinScreenPoints = {};

  List<Branch> get _geolocatedBranches => widget.branches
      .where((b) => b.latitude != null && b.longitude != null)
      .toList();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    final geolocated = _geolocatedBranches;
    if (geolocated.isNotEmpty) {
      _focusedBranch = widget.selectedBranch != null &&
              widget.selectedBranch!.latitude != null &&
              widget.selectedBranch!.longitude != null
          ? widget.selectedBranch
          : geolocated.first;
    }
  }

  @override
  void didUpdateWidget(covariant BranchMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.branches != widget.branches) {
      final geolocated = _geolocatedBranches;
      if (_focusedBranch == null && geolocated.isNotEmpty) {
        _focusedBranch = geolocated.first;
      }
      _updatePinScreenPositions();
    }
  }

  @override
  void dispose() {
    _mapController?.removeListener(_onCameraChanged);
    _pulseController.dispose();
    super.dispose();
  }

  void _onCameraChanged() {
    final controller = _mapController;
    final cam = controller?.cameraPosition;
    if (cam == null ||
        _mapViewportSize.isEmpty ||
        cam.tilt.abs() > 0.01 ||
        cam.bearing.abs() > 0.01) {
      _updatePinScreenPositions();
      return;
    }

    final geolocated = _geolocatedBranches;
    if (geolocated.isEmpty) return;

    final next = <String, math.Point<double>>{};
    for (final branch in geolocated) {
      next[branch.id] = _projectWebMercator(
        LatLng(branch.latitude!, branch.longitude!),
        cam,
        _mapViewportSize,
      );
    }
    if (mounted) {
      setState(() => _pinScreenPoints = next);
    }
  }

  math.Point<double> _projectWebMercator(
    LatLng point,
    CameraPosition camera,
    Size viewport,
  ) {
    final scale = 512.0 * math.pow(2.0, camera.zoom);

    double projectX(double lng) => (lng + 180.0) / 360.0 * scale;

    double projectY(double lat) {
      final sinLat = math.sin(lat.clamp(-85.05112878, 85.05112878) * math.pi / 180.0);
      final y = 0.5 - math.log((1.0 + sinLat) / (1.0 - sinLat)) / (4.0 * math.pi);
      return y * scale;
    }

    final centerX = projectX(camera.target.longitude);
    final centerY = projectY(camera.target.latitude);
    final px = projectX(point.longitude);
    final py = projectY(point.latitude);

    return math.Point<double>(
      (viewport.width / 2.0) + (px - centerX),
      (viewport.height / 2.0) + (py - centerY),
    );
  }

  Future<void> _updatePinScreenPositions() async {
    final controller = _mapController;
    final geolocated = _geolocatedBranches;
    if (controller == null || !_styleLoaded || geolocated.isEmpty) return;
    if (_updatingPositions) return;

    _updatingPositions = true;
    try {
      final points = await controller.toScreenLocationBatch(
        geolocated.map((b) => LatLng(b.latitude!, b.longitude!)),
      );
      if (!mounted) return;

      final next = <String, math.Point<double>>{};
      for (var i = 0; i < geolocated.length && i < points.length; i++) {
        next[geolocated[i].id] = math.Point<double>(
          points[i].x.toDouble(),
          points[i].y.toDouble(),
        );
      }
      setState(() => _pinScreenPoints = next);
    } catch (_) {
      // Ignore transient projection calls before layout settles.
    } finally {
      _updatingPositions = false;
    }
  }

  Future<void> _focusBranch(Branch branch) async {
    setState(() {
      _focusedBranch = branch;
      _showCard = true;
    });
    if (branch.latitude != null && branch.longitude != null) {
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(branch.latitude!, branch.longitude!),
          14.5,
        ),
      );
      _updatePinScreenPositions();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final geolocated = _geolocatedBranches;

    if (geolocated.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DriveOSEmptyStateIcon(
                icon: Icons.location_off_outlined,
                color: DriveOSColors.primaryBlue,
              ),
              const SizedBox(height: 16),
              Text(
                loc.translate('no_geolocated_branches'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: DriveOSColors.graphiteText,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                loc.translate('no_geolocated_branches_subtitle'),
                style: TextStyle(
                  fontSize: 13.5,
                  color: DriveOSColors.graphiteText.withValues(alpha: 0.65),
                ),
                textAlign: TextAlign.center,
              ),
              if (widget.onCreateBranch != null) ...[
                const SizedBox(height: 18),
                DriveOSPrimaryPillButton(
                  icon: Icons.add_rounded,
                  label: loc.translate('new_branch'),
                  onPressed: widget.onCreateBranch,
                ),
              ],
            ],
          ),
        ),
      );
    }

    final initialTarget = LatLng(
      (_focusedBranch ?? geolocated.first).latitude!,
      (_focusedBranch ?? geolocated.first).longitude!,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        _mapViewportSize = constraints.biggest;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            MapLibreMap(
              styleString: MinimalistMapConfig.styleUrl,
              initialCameraPosition: CameraPosition(
                target: initialTarget,
                zoom: 13.2,
              ),
              trackCameraPosition: true,
              compassEnabled: false,
              myLocationEnabled: false,
              onMapCreated: (controller) {
                _mapController?.removeListener(_onCameraChanged);
                _mapController = controller;
                controller.addListener(_onCameraChanged);
              },
              onStyleLoadedCallback: () {
                _styleLoaded = true;
                _updatePinScreenPositions();
              },
              onCameraMove: (_) => _onCameraChanged(),
              onCameraIdle: _updatePinScreenPositions,
              onMapClick: (_, _) {
                if (_showCard) setState(() => _showCard = false);
              },
            ),
        ...geolocated.map((branch) {
          final point = _pinScreenPoints[branch.id];
          if (point == null) return const SizedBox.shrink();

          final isFocused = _focusedBranch?.id == branch.id;
          const pinWidth = 152.0;
          const pinHeight = 76.0;

          return Positioned(
            left: point.x - (pinWidth / 2),
            top: point.y - pinHeight + 8,
            width: pinWidth,
            height: pinHeight,
            child: _AnimatedBranchPin(
              branch: branch,
              isFocused: isFocused,
              pulseAnimation: _pulseController,
              onTap: () => _focusBranch(branch),
            ),
          );
        }),
        Positioned(
          top: 12,
          right: 12,
          child: Column(
            children: [
              _MapControlButton(
                icon: Icons.center_focus_strong_rounded,
                tooltip: 'Center map',
                onPressed: () {
                  final target = _focusedBranch ?? geolocated.first;
                  _focusBranch(target);
                },
              ),
              if (widget.onCreateBranch != null) ...[
                const SizedBox(height: 8),
                _MapControlButton(
                  key: const Key('btn_add_branch'),
                  icon: Icons.add_rounded,
                  tooltip: loc.translate('new_branch'),
                  isPrimary: true,
                  onPressed: widget.onCreateBranch!,
                ),
              ],
            ],
          ),
        ),
        if (_showCard && _focusedBranch != null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              child: _CompactBranchSummaryCard(
                key: ValueKey<String>(_focusedBranch!.id),
                branch: _focusedBranch!,
                onEnter: () => widget.onEnterBranch(_focusedBranch!),
              ),
            ),
          ),
          ],
        );
      },
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isPrimary;
  final VoidCallback onPressed;

  const _MapControlButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.isPrimary = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isPrimary ? DriveOSColors.primaryBlue : Colors.white,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: const Color(0xFF0F172A).withValues(alpha: 0.2),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(
          icon,
          color: isPrimary ? Colors.white : const Color(0xFF0F172A),
          size: 20,
        ),
      ),
    );
  }
}

class _AnimatedBranchPin extends StatelessWidget {
  final Branch branch;
  final bool isFocused;
  final Animation<double> pulseAnimation;
  final VoidCallback onTap;

  const _AnimatedBranchPin({
    required this.branch,
    required this.isFocused,
    required this.pulseAnimation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeLabel = branch.code.isNotEmpty ? branch.code : branch.name;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: AnimatedScale(
        scale: isFocused ? 1.08 : 0.96,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 146),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                gradient: isFocused
                    ? const LinearGradient(
                        colors: [Color(0xFF0F172A), DriveOSColors.primaryBlue],
                      )
                    : null,
                color: isFocused ? null : Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isFocused
                      ? DriveOSColors.accentSkyBlue
                      : const Color(0xFFCBD5E1),
                  width: isFocused ? 1.4 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.16),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: DriveOSColors.preventiveGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      badgeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isFocused
                            ? Colors.white
                            : DriveOSColors.graphiteText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              width: 38,
              height: 38,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (isFocused)
                    AnimatedBuilder(
                      animation: pulseAnimation,
                      builder: (context, _) {
                        final t = pulseAnimation.value;
                        return Transform.scale(
                          scale: 0.75 + (t * 0.85),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: DriveOSColors.secondaryTeal.withValues(
                                alpha: (1 - t) * 0.45,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isFocused
                          ? DriveOSColors.primaryBlue
                          : const Color(0xFF0F172A),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.2),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF0F172A).withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: Colors.white,
                      size: 16,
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

class _CompactBranchSummaryCard extends StatelessWidget {
  final Branch branch;
  final VoidCallback onEnter;

  const _CompactBranchSummaryCard({
    super.key,
    required this.branch,
    required this.onEnter,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage =
        branch.bannerImageUrl != null && branch.bannerImageUrl!.isNotEmpty;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 6,
      shadowColor: const Color(0xFF0F172A).withValues(alpha: 0.16),
      child: InkWell(
        onTap: onEnter,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              if (hasImage)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    branch.bannerImageUrl!,
                    width: 54,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _BranchBadgeThumb(),
                  ),
                )
              else
                const _BranchBadgeThumb(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            branch.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: DriveOSColors.preventiveGreen.withAlpha(24),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'ACTIVE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: DriveOSColors.preventiveGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      branch.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              DriveOSLiquidButton(
                key: Key('btn_enter_branch_${branch.code}'),
                icon: Icons.arrow_forward_rounded,
                height: 40,
                borderRadius: 12,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                onPressed: onEnter,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BranchBadgeThumb extends StatelessWidget {
  const _BranchBadgeThumb();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), DriveOSColors.primaryBlue],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.store_mall_directory_rounded,
        color: Colors.white,
        size: 24,
      ),
    );
  }
}
