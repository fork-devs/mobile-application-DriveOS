import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/features/iot/application/iot_application.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/dtc_detail_page.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/live_sensors_monitor_page.dart';

class _FakeIotRepository implements IotRepository {
  @override
  Future<List<TelemetrySnapshot>> getVehicleTelemetrySnapshots({
    required String vehicleId,
    int page = 0,
    int size = 20,
  }) async =>
      [
        TelemetrySnapshot(
          id: 'snap-1',
          vehicleId: vehicleId,
          rpm: 2450,
          coolantTempC: 89.5,
          speedKmh: 62.0,
          fuelLevelPercent: 74.0,
          batteryVoltage: 13.85,
          timestamp: DateTime(2026, 11, 28, 12),
        ),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapWithApp(Widget child) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    );

void main() {
  group('IoT subpages', () {
    testWidgets('DtcDetailPage renders alert code, severity, and actions', (
      tester,
    ) async {
      const alert = DtcAlert(
        id: 'dtc-1',
        vehicleId: 'veh-1',
        dtcCode: 'P0300',
        severity: 'CRITICAL',
        title: 'Random/Multiple Cylinder Misfire',
        description: 'Ignition coil or spark plug misfire detected.',
      );

      await tester.pumpWidget(_wrapWithApp(const DtcDetailPage(alert: alert)));
      await tester.pumpAndSettle();

      expect(find.text('P0300'), findsOneWidget);
      expect(find.text('CRITICAL'), findsOneWidget);
      expect(find.text('Random/Multiple Cylinder Misfire'), findsOneWidget);
      expect(find.text('Open Work Order'), findsOneWidget);
      expect(find.text('View live sensors'), findsOneWidget);
    });

    testWidgets('LiveSensorsMonitorPage renders latest OBD2 snapshot', (
      tester,
    ) async {
      final repo = _FakeIotRepository();

      await tester.pumpWidget(
        _wrapWithApp(
          LiveSensorsMonitorPage(
            vehicleId: 'veh-1',
            manageTelemetry: ManageTelemetryAndDiagnostics(repo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2450 RPM'), findsOneWidget);
      expect(find.text('89.5 °C'), findsOneWidget);
      expect(find.text('62.0 km/h'), findsOneWidget);
      expect(find.text('74 %'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('13.85 V'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('13.85 V'), findsOneWidget);
    });
  });
}
