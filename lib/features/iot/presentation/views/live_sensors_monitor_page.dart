import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/features/iot/application/iot_application.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';

/// Live OBD2 telemetry snapshot monitor displaying engine RPM, coolant
/// temperature, vehicle speed, fuel level, and battery voltage for a vehicle.
class LiveSensorsMonitorPage extends StatefulWidget {
  /// Vehicle identifier whose snapshots are monitored.
  final String vehicleId;

  /// Optional injected [ManageTelemetryAndDiagnostics] use case for testing.
  final ManageTelemetryAndDiagnostics? manageTelemetry;

  /// Creates a [LiveSensorsMonitorPage].
  const LiveSensorsMonitorPage({
    super.key,
    required this.vehicleId,
    this.manageTelemetry,
  });

  @override
  State<LiveSensorsMonitorPage> createState() => _LiveSensorsMonitorPageState();
}

class _LiveSensorsMonitorPageState extends State<LiveSensorsMonitorPage> {
  late final ManageTelemetryAndDiagnostics _manageTelemetry;

  bool _isLoading = true;
  String? _errorMessage;
  TelemetrySnapshot? _latest;

  @override
  void initState() {
    super.initState();
    _manageTelemetry =
        widget.manageTelemetry ?? getIt<ManageTelemetryAndDiagnostics>();
    _loadLatest();
  }

  Future<void> _loadLatest() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final snapshots = await _manageTelemetry.getVehicleSnapshots(
        vehicleId: widget.vehicleId,
        size: 1,
      );
      if (mounted) {
        setState(() {
          _latest = snapshots.isEmpty ? null : snapshots.first;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final snapshot = _latest;

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: loc.translate('live_sensors_title'),
          subtitle: 'Vehicle: ${widget.vehicleId}',
          showBackButton: true,
        ),
        body: _isLoading
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    DriveOSSkeletonBox(height: 80),
                    SizedBox(height: 12),
                    DriveOSSkeletonBox(height: 80),
                  ],
                ),
              )
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: DriveOSColors.severityCrimson,
                        ),
                      ),
                    ),
                  )
                : snapshot == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const DriveOSEmptyStateIcon(
                              icon: Icons.sensors_off_rounded,
                              color: DriveOSColors.primaryBlue,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              loc.translate('no_sensor_data'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                          ],
                        ),
                      )
                    : DriveOSPullToRefresh(
                        onRefresh: _loadLatest,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          children: [
                            _SensorMetricCard(
                              icon: Icons.speed_rounded,
                              label: 'Engine RPM',
                              value: '${snapshot.rpm} RPM',
                              color: DriveOSColors.primaryBlue,
                            ),
                            const SizedBox(height: 10),
                            _SensorMetricCard(
                              icon: Icons.thermostat_rounded,
                              label: 'Coolant Temp',
                              value:
                                  '${snapshot.coolantTempC.toStringAsFixed(1)} °C',
                              color: snapshot.coolantTempC > 100
                                  ? DriveOSColors.severityCrimson
                                  : DriveOSColors.preventiveGreen,
                            ),
                            const SizedBox(height: 10),
                            _SensorMetricCard(
                              icon: Icons.directions_car_outlined,
                              label: 'Speed',
                              value:
                                  '${snapshot.speedKmh.toStringAsFixed(1)} km/h',
                              color: DriveOSColors.accentSkyBlue,
                            ),
                            const SizedBox(height: 10),
                            _SensorMetricCard(
                              icon: Icons.local_gas_station_outlined,
                              label: 'Fuel Level',
                              value:
                                  '${snapshot.fuelLevelPercent.toStringAsFixed(0)} %',
                              color: const Color(0xFFF59E0B),
                            ),
                            if (snapshot.batteryVoltage != null) ...[
                              const SizedBox(height: 10),
                              _SensorMetricCard(
                                icon: Icons.battery_charging_full_rounded,
                                label: 'Battery Voltage',
                                value:
                                    '${snapshot.batteryVoltage!.toStringAsFixed(2)} V',
                                color: DriveOSColors.preventiveGreen,
                              ),
                            ],
                          ],
                        ),
                      ),
      ),
    );
  }
}

class _SensorMetricCard extends StatelessWidget {
  const _SensorMetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DriveOSTactileCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: DriveOSColors.graphiteText,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
