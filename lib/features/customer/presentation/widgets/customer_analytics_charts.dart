import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

/// Interactive donut ring chart summarizing the customer's fleet health and
/// active workshop activity.
class CustomerFleetHealthRingChart extends StatelessWidget {
  /// Number of active vehicles owned by the customer.
  final int activeVehiclesCount;

  /// Number of active DTC alerts across the customer's vehicles.
  final int activeDtcAlertsCount;

  /// Number of active work orders.
  final int activeWorkOrdersCount;

  /// Number of pending quotes.
  final int pendingQuotesCount;

  /// Optional precomputed fleet health ratio (`0.0` to `1.0`).
  final double? healthRatioOverride;

  /// Creates a [CustomerFleetHealthRingChart].
  const CustomerFleetHealthRingChart({
    super.key,
    required this.activeVehiclesCount,
    required this.activeDtcAlertsCount,
    required this.activeWorkOrdersCount,
    required this.pendingQuotesCount,
    this.healthRatioOverride,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final healthyVehicles =
        (activeVehiclesCount - activeDtcAlertsCount.clamp(0, activeVehiclesCount))
            .clamp(0, activeVehiclesCount);
    final totalSignals =
        healthyVehicles +
        activeDtcAlertsCount +
        activeWorkOrdersCount +
        pendingQuotesCount;

    final healthRatio =
        healthRatioOverride ??
        (activeVehiclesCount <= 0
            ? 1.0
            : (healthyVehicles / activeVehiclesCount).clamp(0.0, 1.0));
    final healthPercent = (healthRatio * 100).round();

    final segments = <_RingSegment>[
      if (healthyVehicles > 0)
        _RingSegment(
          label: loc.translate('healthy_vehicles_label'),
          count: healthyVehicles,
          color: DriveOSColors.secondaryTeal,
        ),
      if (activeDtcAlertsCount > 0)
        _RingSegment(
          label: loc.translate('dtc_alerts_label'),
          count: activeDtcAlertsCount,
          color: DriveOSColors.severityCrimson,
        ),
      if (activeWorkOrdersCount > 0)
        _RingSegment(
          label: loc.translate('active_orders_label'),
          count: activeWorkOrdersCount,
          color: DriveOSColors.primaryBlue,
        ),
      if (pendingQuotesCount > 0)
        _RingSegment(
          label: loc.translate('pending_quotes_label'),
          count: pendingQuotesCount,
          color: DriveOSColors.severityAmber,
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DriveOSColors.borderSlate),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            loc.translate('fleet_overview_title'),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: DriveOSColors.graphiteText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            totalSignals == 0
                ? loc.translate('no_active_signals')
                : '$totalSignals ${loc.translate('live_signals_suffix')}',
            style: TextStyle(
              fontSize: 12,
              color: DriveOSColors.graphiteText.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 112,
                height: 112,
                child: CustomPaint(
                  painter: _FleetRingPainter(segments: segments),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$healthPercent%',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        Text(
                          loc.translate('health_label'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: DriveOSColors.graphiteText.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: segments.isEmpty
                    ? Text(
                        loc.translate('register_vehicle_metrics_hint'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: DriveOSColors.graphiteText.withValues(
                            alpha: 0.65,
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: segments
                            .map(
                              (s) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: s.color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        s.label,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: DriveOSColors.graphiteText,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${s.count}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: DriveOSColors.graphiteText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingSegment {
  final String label;
  final int count;
  final Color color;

  const _RingSegment({
    required this.label,
    required this.count,
    required this.color,
  });
}

class _FleetRingPainter extends CustomPainter {
  final List<_RingSegment> segments;

  const _FleetRingPainter({required this.segments});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;
    const strokeWidth = 12.0;

    final trackPaint = Paint()
      ..color = DriveOSColors.borderSlate
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final total = segments.fold<int>(0, (sum, s) => sum + s.count);
    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    const gap = 0.05;
    final rect = Rect.fromCircle(center: center, radius: radius);

    for (final seg in segments) {
      final sweep = (seg.count / total) * (2 * math.pi);
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final adjustedSweep = segments.length > 1 ? math.max(0.05, sweep - gap) : sweep;
      canvas.drawArc(rect, startAngle, adjustedSweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _FleetRingPainter oldDelegate) =>
      oldDelegate.segments != segments;
}

/// Bar chart displaying service investment (`S/`) across recent [workOrders].
class CustomerWorkOrderSpendingChart extends StatelessWidget {
  /// Customer work orders used to compute spending bars.
  final List<WorkOrder> workOrders;

  /// Creates a [CustomerWorkOrderSpendingChart].
  const CustomerWorkOrderSpendingChart({super.key, required this.workOrders});

  @override
  Widget build(BuildContext context) {
    final valuedOrders =
        workOrders.where((o) => (o.totalAmount ?? 0) > 0).take(5).toList();
    if (valuedOrders.isEmpty) return const SizedBox.shrink();

    final maxAmount = valuedOrders.fold<double>(
      1.0,
      (maxVal, o) => math.max(maxVal, o.totalAmount ?? 0),
    );
    final totalSpent = valuedOrders.fold<double>(
      0.0,
      (sum, o) => sum + (o.totalAmount ?? 0),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DriveOSColors.borderSlate),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context).translate('service_investment_title'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              Text(
                'S/ ${totalSpent.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.primaryBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...valuedOrders.map((order) {
            final amount = order.totalAmount ?? 0;
            final ratio = (amount / maxAmount).clamp(0.08, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        order.number,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                      Text(
                        'S/ ${amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DriveOSColors.graphiteText.withValues(
                            alpha: 0.75,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 7,
                      backgroundColor: DriveOSColors.warmNeutral,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        DriveOSColors.primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
