import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';

/// Card displaying a [DtcAlert] with its monospace fault code, severity badge,
/// vehicle reference, and quick actions for live sensors or work order creation.
class DtcAlertCard extends StatelessWidget {
  /// The DTC fault alert to display.
  final DtcAlert alert;

  /// Optional human-readable vehicle label (`plate · brand model`).
  final String? vehicleLabel;

  /// Optional vehicle owner customer name.
  final String? customerName;

  /// Callback invoked when tapping the card or the freeze-frame/sensors button.
  final VoidCallback onTap;

  /// Callback invoked when tapping the live sensors button.
  final VoidCallback onViewSensors;

  /// Callback invoked when tapping the open work order button.
  final VoidCallback onOpenWorkOrder;

  /// Creates a [DtcAlertCard].
  const DtcAlertCard({
    super.key,
    required this.alert,
    this.vehicleLabel,
    this.customerName,
    required this.onTap,
    required this.onViewSensors,
    required this.onOpenWorkOrder,
  });

  bool get _isCritical {
    final upper = alert.severity.toUpperCase();
    return upper == 'CRITICAL' || upper == 'HIGH';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isCritical = _isCritical;
    final severityColor = isCritical
        ? DriveOSColors.severityCrimson
        : DriveOSColors.severityAmber;
    final severityBg = isCritical
        ? DriveOSColors.severityCrimson.withAlpha(20)
        : DriveOSColors.severityAmber.withAlpha(25);

    return Container(
      key: Key('dtc_alert_card_${alert.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCritical
              ? DriveOSColors.severityCrimson.withAlpha(110)
              : DriveOSColors.borderSlate,
          width: isCritical ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withAlpha(9),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: DriveOSColors.graphiteText,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                alert.dtcCode,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: severityBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isCritical
                                      ? Icons.warning_rounded
                                      : Icons.info_outline_rounded,
                                  size: 13,
                                  color: severityColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  alert.severity.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: severityColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (alert.createdAt != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        DateFormat('dd/MM HH:mm').format(
                          alert.createdAt!.toLocal(),
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
                if (alert.title != null && alert.title!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    alert.title!,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: DriveOSColors.graphiteText,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  alert.description,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: DriveOSColors.graphiteText.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: DriveOSColors.warmNeutral,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.directions_car_outlined,
                        size: 14,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          vehicleLabel ?? 'Vehicle: ${alert.vehicleId}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                      ),
                      if (customerName != null && customerName!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            customerName!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onTap,
                      icon: const Icon(Icons.analytics_outlined, size: 14),
                      label: const Text('Freeze Frame'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DriveOSColors.graphiteText,
                        side: const BorderSide(
                          color: DriveOSColors.borderSlate,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: onOpenWorkOrder,
                      icon: const Icon(Icons.post_add_outlined, size: 14),
                      label: Text(loc.translate('open_work_order')),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
