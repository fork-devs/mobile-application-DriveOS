import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/live_sensors_monitor_page.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_orders_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/create_work_order_page.dart';

/// Detail screen for a [DtcAlert] with quick navigation to live OBD2 sensors
/// and opening a workshop work order.
class DtcDetailPage extends StatelessWidget {
  /// The DTC fault alert to inspect.
  final DtcAlert alert;

  /// Optional human-readable vehicle label (`plate · brand model`).
  final String? vehicleLabel;

  /// Optional injected [WorkOrdersViewModel] for testing.
  final WorkOrdersViewModel? workOrdersViewModel;

  /// Creates a [DtcDetailPage].
  const DtcDetailPage({
    super.key,
    required this.alert,
    this.vehicleLabel,
    this.workOrdersViewModel,
  });

  Color get _severityColor {
    switch (alert.severity.toUpperCase()) {
      case 'CRITICAL':
      case 'HIGH':
        return DriveOSColors.severityCrimson;
      case 'WARNING':
        return const Color(0xFFF59E0B);
      default:
        return DriveOSColors.primaryBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final severityColor = _severityColor;

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: 'DTC · ${alert.dtcCode}',
          subtitle:
              '${vehicleLabel ?? 'Vehicle: ${alert.vehicleId}'} · Recorded alert',
          showBackButton: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: DriveOSColors.borderSlate),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withAlpha(9),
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: DriveOSColors.graphiteText,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          alert.dtcCode,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: severityColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          alert.severity.toUpperCase(),
                          style: TextStyle(
                            color: severityColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (alert.title != null && alert.title!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      alert.title!,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    alert.description,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.45,
                      color: DriveOSColors.graphiteText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'FREEZE FRAME DATA',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DriveOSColors.borderSlate),
              ),
              child: alert.sensorValues.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No freeze-frame sensor values attached to this alert. Open Latest Snapshot to inspect recorded readings.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  : Column(
                      children: alert.sensorValues.entries.map((entry) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: DriveOSColors.warmNeutral,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                entry.key,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              Text(
                                entry.value.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: DriveOSColors.graphiteText,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => LiveSensorsMonitorPage(
                            vehicleId: alert.vehicleId,
                            vehicleLabel: vehicleLabel,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.analytics_outlined, size: 16),
                    label: const Text('Latest Snapshot'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DriveOSColors.graphiteText,
                      side: const BorderSide(
                        color: DriveOSColors.borderSlate,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      final vm =
                          workOrdersViewModel ?? getIt<WorkOrdersViewModel>();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CreateWorkOrderPage(viewModel: vm),
                        ),
                      );
                    },
                    icon: const Icon(Icons.post_add_rounded, size: 16),
                    label: Text(loc.translate('open_work_order')),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
