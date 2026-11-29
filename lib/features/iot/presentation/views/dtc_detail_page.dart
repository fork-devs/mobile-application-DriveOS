import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/live_sensors_monitor_page.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_orders_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/create_work_order_page.dart';

/// Detail screen for a [DtcAlert] with quick navigation to live OBD2 sensors
/// and opening a workshop work order.
class DtcDetailPage extends StatelessWidget {
  /// The DTC fault alert to inspect.
  final DtcAlert alert;

  /// Optional injected [WorkOrdersViewModel] for testing.
  final WorkOrdersViewModel? workOrdersViewModel;

  /// Creates a [DtcDetailPage].
  const DtcDetailPage({
    super.key,
    required this.alert,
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
          title: '${loc.translate('dtc_detail_title')} · ${alert.dtcCode}',
          subtitle: 'Vehicle: ${alert.vehicleId}',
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
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LiveSensorsMonitorPage(
                      vehicleId: alert.vehicleId,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.speed_rounded),
              label: Text(loc.translate('view_live_sensors')),
            ),
            const SizedBox(height: 14),
            DriveOSPrimaryPillButton(
              label: loc.translate('open_work_order'),
              icon: Icons.build_outlined,
              onPressed: () {
                final vm =
                    workOrdersViewModel ?? getIt<WorkOrdersViewModel>();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CreateWorkOrderPage(viewModel: vm),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
