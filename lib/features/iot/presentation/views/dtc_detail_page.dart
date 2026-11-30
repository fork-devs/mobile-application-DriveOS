import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/iot/application/iot_application.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/live_sensors_monitor_page.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_orders_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/create_work_order_page.dart';

/// Detail screen for a [DtcAlert] displaying OBD2 system classification,
/// vehicle & owner info, vehicle diagnostics, freeze-frame sensor readings,
/// GPS location, and quick actions to inspect snapshots or open a work order.
class DtcDetailPage extends StatefulWidget {
  /// The DTC fault alert to inspect.
  final DtcAlert alert;

  /// Optional human-readable vehicle label (`plate · brand model`).
  final String? vehicleLabel;

  /// Optional full [Vehicle] entity for owner and model metadata.
  final Vehicle? vehicle;

  /// Optional injected [ManageTelemetryAndDiagnostics] use case for testing.
  final ManageTelemetryAndDiagnostics? manageTelemetry;

  /// Optional injected [WorkOrdersViewModel] for testing.
  final WorkOrdersViewModel? workOrdersViewModel;

  /// Creates a [DtcDetailPage].
  const DtcDetailPage({
    super.key,
    required this.alert,
    this.vehicleLabel,
    this.vehicle,
    this.manageTelemetry,
    this.workOrdersViewModel,
  });

  @override
  State<DtcDetailPage> createState() => _DtcDetailPageState();
}

class _DtcDetailPageState extends State<DtcDetailPage> {
  VehicleDiagnostics? _diagnostics;
  TelemetrySnapshot? _latestSnapshot;
  bool _isLoadingExtras = false;

  @override
  void initState() {
    super.initState();
    _loadDiagnosticsAndSnapshot();
  }

  Future<void> _loadDiagnosticsAndSnapshot() async {
    final telemetry = widget.manageTelemetry ??
        (getIt.isRegistered<ManageTelemetryAndDiagnostics>()
            ? getIt<ManageTelemetryAndDiagnostics>()
            : null);
    if (telemetry == null) return;

    setState(() => _isLoadingExtras = true);
    VehicleDiagnostics? diag;
    TelemetrySnapshot? snap;

    try {
      diag = await telemetry.getDiagnostics(widget.alert.vehicleId);
    } catch (_) {}

    if (widget.alert.sensorValues.isEmpty && diag == null) {
      try {
        final snaps = await telemetry.getVehicleSnapshots(
          vehicleId: widget.alert.vehicleId,
          size: 1,
        );
        if (snaps.isNotEmpty) snap = snaps.first;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _diagnostics = diag;
      _latestSnapshot = snap;
      _isLoadingExtras = false;
    });
  }

  Color get _severityColor {
    switch (widget.alert.severity.toUpperCase()) {
      case 'CRITICAL':
      case 'HIGH':
        return DriveOSColors.severityCrimson;
      case 'WARNING':
        return const Color(0xFFF59E0B);
      default:
        return DriveOSColors.primaryBlue;
    }
  }

  String get _obdSystemCategory {
    final code = widget.alert.dtcCode.trim().toUpperCase();
    if (code.isEmpty) return 'OBD2 Diagnostics';
    return switch (code[0]) {
      'P' => 'Powertrain (Engine / Transmission)',
      'C' => 'Chassis (ABS / Steering / Suspension)',
      'B' => 'Body (Airbag / Climate / Comfort)',
      'U' => 'Network (CAN Bus / Communications)',
      _ => 'OBD2 Diagnostics',
    };
  }

  List<MapEntry<String, String>> _buildFreezeFrameRows() {
    final alert = widget.alert;
    if (alert.sensorValues.isNotEmpty) {
      return alert.sensorValues.entries
          .map((e) => MapEntry(e.key, e.value.toStringAsFixed(1)))
          .toList();
    }
    final diag = _diagnostics;
    if (diag != null) {
      final rows = <MapEntry<String, String>>[];
      if (diag.lastEngineRpm != null) {
        rows.add(MapEntry('Engine RPM', '${diag.lastEngineRpm} RPM'));
      }
      if (diag.lastCoolantTempC != null) {
        rows.add(
          MapEntry(
            'Coolant Temp',
            '${diag.lastCoolantTempC!.toStringAsFixed(1)} °C',
          ),
        );
      }
      if (diag.lastSpeedKmh != null) {
        rows.add(
          MapEntry('Speed', '${diag.lastSpeedKmh!.toStringAsFixed(1)} km/h'),
        );
      }
      if (diag.lastBatteryVoltage != null) {
        rows.add(
          MapEntry(
            'Battery Voltage',
            '${diag.lastBatteryVoltage!.toStringAsFixed(2)} V',
          ),
        );
      }
      if (diag.lastFuelLevelPercent != null) {
        rows.add(
          MapEntry(
            'Fuel Level',
            '${diag.lastFuelLevelPercent!.toStringAsFixed(0)} %',
          ),
        );
      }
      if (rows.isNotEmpty) return rows;
    }
    final snap = _latestSnapshot;
    if (snap != null) {
      return [
        MapEntry('Engine RPM', '${snap.rpm} RPM'),
        MapEntry('Coolant Temp', '${snap.coolantTempC.toStringAsFixed(1)} °C'),
        MapEntry('Speed', '${snap.speedKmh.toStringAsFixed(1)} km/h'),
        if (snap.batteryVoltage != null)
          MapEntry(
            'Battery Voltage',
            '${snap.batteryVoltage!.toStringAsFixed(2)} V',
          ),
        MapEntry('Fuel Level', '${snap.fuelLevelPercent.toStringAsFixed(0)} %'),
      ];
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final alert = widget.alert;
    final vehicle = widget.vehicle;
    final severityColor = _severityColor;
    final freezeRows = _buildFreezeFrameRows();
    final location = _diagnostics?.lastLocation;
    final subtitleLabel = widget.vehicleLabel ??
        (vehicle != null
            ? '${vehicle.plate} · ${vehicle.brand} ${vehicle.model}'
            : 'Vehicle: ${alert.vehicleId}');

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: 'DTC · ${alert.dtcCode}',
          subtitle: '$subtitleLabel · Recorded alert',
          showBackButton: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            // Code & Classification Card
            _DetailCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
                      const Spacer(),
                      if (alert.createdAt != null)
                        Text(
                          DateFormat('dd/MM/yy HH:mm')
                              .format(alert.createdAt!.toLocal()),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.settings_input_component_outlined,
                        size: 14,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'System: $_obdSystemCategory',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Vehicle & Owner Card
            if (vehicle != null) ...[
              const SizedBox(height: 14),
              _DetailCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'VEHICLE & OWNER',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.directions_car_outlined,
                          size: 16,
                          color: DriveOSColors.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${vehicle.plate} · ${vehicle.brand} ${vehicle.model} (${vehicle.year})',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (vehicle.customerName != null &&
                        vehicle.customerName!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.person_outline_rounded,
                            size: 16,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              vehicle.customerPhone != null &&
                                      vehicle.customerPhone!.isNotEmpty
                                  ? '${vehicle.customerName!} · ${vehicle.customerPhone!}'
                                  : vehicle.customerName!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Overall Vehicle Health Card
            if (_diagnostics != null) ...[
              const SizedBox(height: 14),
              _DetailCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'VEHICLE DIAGNOSTICS',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _diagnostics!.overallStatus.toUpperCase() ==
                                    'HEALTHY'
                                ? DriveOSColors.preventiveGreen.withAlpha(24)
                                : DriveOSColors.severityAmber.withAlpha(28),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _diagnostics!.overallStatus.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color:
                                  _diagnostics!.overallStatus.toUpperCase() ==
                                          'HEALTHY'
                                      ? DriveOSColors.preventiveGreen
                                      : DriveOSColors.severityAmber,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_diagnostics!.activeDtcs.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _diagnostics!.activeDtcs
                            .map(
                              (code) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: DriveOSColors.warmNeutral,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: DriveOSColors.borderSlate,
                                  ),
                                ),
                                child: Text(
                                  code,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),
            Row(
              children: [
                const Text(
                  'FREEZE FRAME DATA',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: Color(0xFF64748B),
                  ),
                ),
                if (_isLoadingExtras) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DriveOSColors.borderSlate),
              ),
              child: freezeRows.isEmpty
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
                      children: freezeRows.map((entry) {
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
                                entry.value,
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

            if (location != null) ...[
              const SizedBox(height: 20),
              const Text(
                'LAST GPS LOCATION',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 10),
              _DetailCard(
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: DriveOSColors.primaryBlue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Lat ${location.latitude.toStringAsFixed(5)}, Lng ${location.longitude.toStringAsFixed(5)}'
                        '${location.altitude != null ? ' · ${location.altitude!.toStringAsFixed(0)} m' : ''}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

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
                            vehicleLabel: subtitleLabel,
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
                      final vm = widget.workOrdersViewModel ??
                          getIt<WorkOrdersViewModel>();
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

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: child,
    );
  }
}
