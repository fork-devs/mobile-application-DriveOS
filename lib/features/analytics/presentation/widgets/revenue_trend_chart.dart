import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/features/analytics/domain/analytics_domain.dart';

/// Minimalist, animated area-line chart displaying branch revenue trends with
/// interactive touch scrubbing, haptic feedback, and optional day-range pills.
class RevenueTrendChart extends StatefulWidget {
  /// Daily financial snapshots to plot (preferred for the dashboard).
  final List<BranchFinancialSnapshot> snapshots;

  /// Selected day range (`7`, `14`, or `30`) when plotting [snapshots].
  final int selectedRangeDays;

  /// Callback invoked when the user switches the day range pill.
  final ValueChanged<int>? onRangeChanged;

  /// Legacy monthly/weekly revenue trend points (fallback when [snapshots] is empty).
  final List<RevenueTrendPoint> points;

  /// Creates a [RevenueTrendChart].
  const RevenueTrendChart({
    super.key,
    this.snapshots = const [],
    this.selectedRangeDays = 14,
    this.onRangeChanged,
    this.points = const [],
  });

  @override
  State<RevenueTrendChart> createState() => _RevenueTrendChartState();
}

class _RevenueTrendChartState extends State<RevenueTrendChart> {
  int? _activeIndex;
  int _animationSeed = 0;

  bool get _useSnapshots =>
      widget.snapshots.isNotEmpty || widget.onRangeChanged != null;

  int get _itemCount =>
      _useSnapshots ? widget.snapshots.length : widget.points.length;

  @override
  void didUpdateWidget(covariant RevenueTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshots != widget.snapshots ||
        oldWidget.points != widget.points ||
        oldWidget.selectedRangeDays != widget.selectedRangeDays) {
      _activeIndex = null;
      _animationSeed++;
    }
  }

  void _updateTouchIndex(Offset localPosition, double width) {
    final count = _itemCount;
    if (count == 0 || width <= 0) return;
    if (count == 1) {
      if (_activeIndex != 0) {
        HapticFeedback.selectionClick();
        setState(() => _activeIndex = 0);
      }
      return;
    }
    final ratio = (localPosition.dx / width).clamp(0.0, 1.0);
    final idx = (ratio * (count - 1)).round();
    if (idx != _activeIndex) {
      HapticFeedback.selectionClick();
      setState(() => _activeIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final useSnapshots = _useSnapshots;
    final values = useSnapshots
        ? widget.snapshots.map((s) => s.totalRevenue).toList()
        : widget.points.map((p) => p.grossRevenue).toList();
    final hasData = values.isNotEmpty;

    final activeIdx =
        hasData && _activeIndex != null && _activeIndex! < values.length
            ? _activeIndex!
            : null;
    final totalRevenue = values.fold<double>(0.0, (sum, v) => sum + v);
    final displayedAmount =
        activeIdx != null ? values[activeIdx] : totalRevenue;

    final localeCode = Localizations.localeOf(context).languageCode;
    final dateFmt = DateFormat('d MMM', localeCode);
    var subtitleText = '${widget.selectedRangeDays}d';
    if (activeIdx != null) {
      if (useSnapshots) {
        final rawDate = widget.snapshots[activeIdx].snapshotDate;
        final parsed = DateTime.tryParse(rawDate);
        subtitleText = parsed != null ? dateFmt.format(parsed) : rawDate;
      } else {
        subtitleText = widget.points[activeIdx].period;
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      useSnapshots
                          ? loc.translate('revenue_title')
                          : loc.translate('revenue_trend'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.blueGrey.shade500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: displayedAmount),
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedAmount, _) {
                        final formatted = useSnapshots
                            ? NumberFormat('#,##0.00', 'en_US')
                                .format(animatedAmount)
                            : animatedAmount.toStringAsFixed(2);
                        return Text(
                          'S/ $formatted',
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.6,
                            color: DriveOSColors.graphiteText,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Text(
                        subtitleText,
                        key: ValueKey<String>(subtitleText),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: activeIdx != null
                              ? DriveOSColors.primaryBlue
                              : Colors.blueGrey.shade400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onRangeChanged != null)
                _RangePillSelector(
                  selectedDays: widget.selectedRangeDays,
                  onSelected: (days) {
                    HapticFeedback.selectionClick();
                    widget.onRangeChanged!(days);
                  },
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (!hasData)
            SizedBox(
              height: 132,
              child: Center(
                child: Text(
                  loc.translate('no_revenue_movements'),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.blueGrey.shade400,
                  ),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 132,
              width: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) =>
                        _updateTouchIndex(d.localPosition, constraints.maxWidth),
                    onHorizontalDragStart: (d) =>
                        _updateTouchIndex(d.localPosition, constraints.maxWidth),
                    onHorizontalDragUpdate: (d) =>
                        _updateTouchIndex(d.localPosition, constraints.maxWidth),
                    onHorizontalDragEnd: (_) =>
                        setState(() => _activeIndex = null),
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey<int>(_animationSeed),
                      tween: Tween<double>(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 680),
                      curve: Curves.easeOutCubic,
                      builder: (context, progress, _) {
                        return CustomPaint(
                          painter: _RevenueChartPainter(
                            values: values,
                            progress: progress,
                            activeIndex: _activeIndex,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
            if (!useSnapshots && widget.points.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: widget.points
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
        ],
      ),
    );
  }
}

class _RangePillSelector extends StatelessWidget {
  final int selectedDays;
  final ValueChanged<int> onSelected;

  const _RangePillSelector({
    required this.selectedDays,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    const options = [7, 14, 30];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((days) {
          final isSelected = days == selectedDays;
          return GestureDetector(
            onTap: () => onSelected(days),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                '${days}d',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? DriveOSColors.primaryBlue
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _RevenueChartPainter extends CustomPainter {
  final List<double> values;
  final double progress;
  final int? activeIndex;

  _RevenueChartPainter({
    required this.values,
    required this.progress,
    required this.activeIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final maxVal = math.max(1.0, values.reduce(math.max));
    final coords = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : (i / (values.length - 1)) * size.width;
      final normalized = (values[i] / maxVal).clamp(0.0, 1.0);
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
      oldDelegate.values != values ||
      oldDelegate.progress != progress ||
      oldDelegate.activeIndex != activeIndex;
}
