import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// OBD2 live sensor gauge card displaying a metric icon badge, formatted value,
/// normalized progress bar, and min/max range thresholds.
class SensorGaugeCard extends StatelessWidget {
  /// Sensor display title.
  final String sensorName;

  /// Formatted sensor reading (e.g. `2450 RPM`).
  final String formattedValue;

  /// Raw numeric reading for progress bar calculation.
  final double value;

  /// Minimum expected reading.
  final double normalMin;

  /// Maximum expected reading.
  final double normalMax;

  /// Unit suffix shown in range bounds.
  final String unit;

  /// Leading sensor icon.
  final IconData icon;

  /// Status accent color.
  final Color statusColor;

  /// Whether the reading is currently outside normal thresholds.
  final bool isWarning;

  /// Creates a [SensorGaugeCard].
  const SensorGaugeCard({
    super.key,
    required this.sensorName,
    required this.formattedValue,
    required this.value,
    required this.normalMin,
    required this.normalMax,
    required this.unit,
    required this.icon,
    required this.statusColor,
    this.isWarning = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isWarning
              ? statusColor.withAlpha(120)
              : DriveOSColors.borderSlate,
          width: isWarning ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: statusColor.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: statusColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  sensorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            formattedValue,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: statusColor,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: normalMax > 0
                  ? (value / normalMax).clamp(0.0, 1.0)
                  : 0.5,
              backgroundColor: DriveOSColors.warmNeutral,
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Min: ${normalMin.toInt()} $unit',
                style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
              ),
              Text(
                'Max: ${normalMax.toInt()} $unit',
                style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
