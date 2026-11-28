import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/features/analytics/domain/analytics_domain.dart';

/// Minimalist, animated area-line chart displaying branch revenue trends with
/// interactive touch scrubbing and haptic feedback.
class RevenueTrendChart extends StatefulWidget {
  /// Ordered revenue trend points to plot.
  final List<RevenueTrendPoint> points;

  /// Creates a [RevenueTrendChart].
  const RevenueTrendChart({
    super.key,
    required this.points,
  });

  @override
  State<RevenueTrendChart> createState() => _RevenueTrendChartState();
}

class _RevenueTrendChartState extends State<RevenueTrendChart> {
  int? _activeIndex;
  int _animationSeed = 0;

  @override
  void didUpdateWidget(covariant RevenueTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points) {
      _activeIndex = null;
      _animationSeed++;
    }
  }

  void _updateTouchIndex(Offset localPosition, double width) {
    if (widget.points.isEmpty || width <= 0) return;
    if (widget.points.length == 1) {
      if (_activeIndex != 0) {
        HapticFeedback.selectionClick();
        setState(() => _activeIndex = 0);
      }
      return;
    }
    final ratio = (localPosition.dx / width).clamp(0.0, 1.0);
    final idx = (ratio * (widget.points.length - 1)).round();
    if (idx != _activeIndex) {
      HapticFeedback.selectionClick();
      setState(() => _activeIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final points = widget.points;
    final activePoint =
        points.isNotEmpty && _activeIndex != null && _activeIndex! < points.length
            ? points[_activeIndex!]
            : null;
    final totalRevenue = points.fold<double>(
      0.0,
      (sum, item) => sum + item.grossRevenue,
    );
    final displayedAmount = activePoint?.grossRevenue ?? totalRevenue;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EDF4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.translate('revenue_trend'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'S/ ${displayedAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: DriveOSColors.graphiteText,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (activePoint != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: DriveOSColors.primaryBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    activePoint.period,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DriveOSColors.primaryBlue,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                onTapDown: (d) =>
                    _updateTouchIndex(d.localPosition, constraints.maxWidth),
                onHorizontalDragUpdate: (d) =>
                    _updateTouchIndex(d.localPosition, constraints.maxWidth),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_animationSeed),
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, _) {
                    return SizedBox(
                      height: 120,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _RevenueChartPainter(
                          points: points,
                          progress: progress,
                          activeIndex: _activeIndex,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          if (points.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: points
                  .take(6)
                  .map(
                    (p) => Text(
                      p.period,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _RevenueChartPainter extends CustomPainter {
  final List<RevenueTrendPoint> points;
  final double progress;
  final int? activeIndex;

  _RevenueChartPainter({
    required this.points,
    required this.progress,
    required this.activeIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final maxVal = math.max(
      1.0,
      points.map((p) => p.grossRevenue).reduce(math.max),
    );
    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? size.width / 2
          : (i / (points.length - 1)) * size.width;
      final normalized = (points[i].grossRevenue / maxVal).clamp(0.0, 1.0);
      final y = size.height - 12 - (normalized * (size.height - 24) * progress);
      coords.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 1; i < coords.length; i++) {
      final prev = coords[i - 1];
      final curr = coords[i];
      final ctrlX = (prev.dx + curr.dx) / 2;
      linePath.cubicTo(ctrlX, prev.dy, ctrlX, curr.dy, curr.dx, curr.dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(coords.last.dx, size.height)
      ..lineTo(coords.first.dx, size.height)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          DriveOSColors.primaryBlue.withValues(alpha: 0.24),
          DriveOSColors.primaryBlue.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..color = DriveOSColors.primaryBlue
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, linePaint);

    if (activeIndex != null && activeIndex! < coords.length) {
      final pt = coords[activeIndex!];
      canvas.drawCircle(
        pt,
        6,
        Paint()..color = DriveOSColors.primaryBlue.withValues(alpha: 0.22),
      );
      canvas.drawCircle(pt, 3.5, Paint()..color = DriveOSColors.primaryBlue);
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.progress != progress ||
      oldDelegate.activeIndex != activeIndex;
}
