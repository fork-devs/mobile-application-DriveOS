import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/iot/application/iot_application.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/iot/presentation/widgets/sensor_gauge_card.dart';

/// Live OBD2 telemetry snapshot monitor displaying engine RPM, coolant
/// temperature, vehicle speed, fuel level, and battery voltage for a vehicle.
class LiveSensorsMonitorPage extends StatefulWidget {
  /// Vehicle identifier whose snapshots are monitored.
  final String vehicleId;

  /// Optional human-readable vehicle label (`plate · brand model`).
  final String? vehicleLabel;

  /// Optional injected [ManageTelemetryAndDiagnostics] use case for testing.
  final ManageTelemetryAndDiagnostics? manageTelemetry;

  /// Creates a [LiveSensorsMonitorPage].
  const LiveSensorsMonitorPage({
    super.key,
    required this.vehicleId,
    this.vehicleLabel,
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
          title: 'Latest Snapshot',
          subtitle:
              '${widget.vehicleLabel ?? 'Vehicle: ${widget.vehicleId}'} · Recorded reading',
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
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: DriveOSColors.borderSlate,
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.history_toggle_off_rounded,
                                      size: 16,
                                      color: DriveOSColors.primaryBlue,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Latest OBD2 Snapshot',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: DriveOSColors.graphiteText,
                                      ),
                                    ),
                                    Spacer(),
                                    Text(
                                      'Pull to refresh',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'SNAPSHOT READINGS',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 12),
                              GridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 1.25,
                                children: [
                            SensorGaugeCard(
                              sensorName: 'Engine RPM',
                              formattedValue: '${snapshot.rpm} RPM',
                              value: snapshot.rpm.toDouble(),
                              normalMin: 600,
                              normalMax: 6500,
                              unit: 'RPM',
                              icon: Icons.speed_rounded,
                              statusColor: snapshot.rpm > 5500
                                  ? DriveOSColors.severityCrimson
                                  : DriveOSColors.primaryBlue,
                              isWarning: snapshot.rpm > 5500,
                            ),
                            SensorGaugeCard(
                              sensorName: 'Coolant Temp',
                              formattedValue:
                                  '${snapshot.coolantTempC.toStringAsFixed(1)} °C',
                              value: snapshot.coolantTempC,
                              normalMin: 70,
                              normalMax: 105,
                              unit: '°C',
                              icon: Icons.thermostat_rounded,
                              statusColor: snapshot.coolantTempC > 100
                                  ? DriveOSColors.severityCrimson
                                  : DriveOSColors.preventiveGreen,
                              isWarning: snapshot.coolantTempC > 100,
                            ),
                            SensorGaugeCard(
                              sensorName: 'Speed',
                              formattedValue:
                                  '${snapshot.speedKmh.toStringAsFixed(1)} km/h',
                              value: snapshot.speedKmh,
                              normalMin: 0,
                              normalMax: 180,
                              unit: 'km/h',
                              icon: Icons.directions_car_outlined,
                              statusColor: DriveOSColors.accentSkyBlue,
                            ),
                            SensorGaugeCard(
                              sensorName: 'Fuel Level',
                              formattedValue:
                                  '${snapshot.fuelLevelPercent.toStringAsFixed(0)} %',
                              value: snapshot.fuelLevelPercent,
                              normalMin: 15,
                              normalMax: 100,
                              unit: '%',
                              icon: Icons.local_gas_station_outlined,
                              statusColor: snapshot.fuelLevelPercent < 15
                                  ? DriveOSColors.severityCrimson
                                  : const Color(0xFFF59E0B),
                              isWarning: snapshot.fuelLevelPercent < 15,
                            ),
                            if (snapshot.batteryVoltage != null)
                              SensorGaugeCard(
                                sensorName: 'Battery Voltage',
                                formattedValue:
                                    '${snapshot.batteryVoltage!.toStringAsFixed(2)} V',
                                value: snapshot.batteryVoltage!,
                                normalMin: 12,
                                normalMax: 15,
                                unit: 'V',
                                icon: Icons.battery_charging_full_rounded,
                                statusColor: snapshot.batteryVoltage! < 12.0
                                    ? DriveOSColors.severityCrimson
                                    : DriveOSColors.preventiveGreen,
                                isWarning: snapshot.batteryVoltage! < 12.0,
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
