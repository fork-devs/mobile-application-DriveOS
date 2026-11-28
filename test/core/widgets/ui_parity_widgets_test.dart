import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_photo_gallery_viewer.dart';
import 'package:mobile_application_driveos/features/analytics/domain/analytics_domain.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/kpi_metric_card.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/revenue_trend_chart.dart';
import 'package:mobile_application_driveos/features/fleet/presentation/widgets/date_strip_selector.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/widgets/stock_indicator_chip.dart';
import 'package:mobile_application_driveos/features/iot/presentation/widgets/sensor_gauge_card.dart';

Widget _wrapWithApp(Widget child) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('KpiMetricCard and RevenueTrendChart animate and render data', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapWithApp(
        SingleChildScrollView(
          child: Column(
            children: [
              KpiMetricCard(
                title: 'Revenue',
                value: 'S/ 500',
                numericValue: 500,
                valueFormatter: (v) => 'S/ ${v.toStringAsFixed(0)}',
                icon: Icons.payments_outlined,
                accentColor: Colors.blue,
              ),
              const RevenueTrendChart(
                points: [
                  RevenueTrendPoint(
                    period: '2026-10',
                    grossRevenue: 1200,
                    partsCost: 400,
                    laborCost: 300,
                    grossMarginPercentage: 41.6,
                  ),
                  RevenueTrendPoint(
                    period: '2026-11',
                    grossRevenue: 1850,
                    partsCost: 500,
                    laborCost: 400,
                    grossMarginPercentage: 51.3,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('S/ 500'), findsOneWidget);
    expect(find.text('S/ 3050.00'), findsOneWidget);
    expect(find.text('2026-10'), findsOneWidget);
    expect(find.text('2026-11'), findsOneWidget);
  });

  testWidgets('DateStripSelector, StockIndicatorChip, SensorGaugeCard, Gallery',
      (tester) async {
    var selected = DateTime.now();
    await tester.pumpWidget(
      _wrapWithApp(
        Column(
          children: [
            DateStripSelector(
              selectedDate: selected,
              onDateSelected: (d) => selected = d,
            ),
            const StockIndicatorChip(currentStock: 3, minimumStock: 5),
            const SensorGaugeCard(
              sensorName: 'RPM',
              formattedValue: '2100 RPM',
              value: 2100,
              normalMin: 600,
              normalMax: 6500,
              unit: 'RPM',
              icon: Icons.speed_rounded,
              statusColor: Colors.blue,
            ),
            const SizedBox(
              height: 120,
              child: DriveOSPhotoGalleryViewer(
                imageUrls: ['https://example.com/a.jpg'],
                title: 'RECEPTION',
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 pcs · Low stock'), findsOneWidget);
    expect(find.text('2100 RPM'), findsOneWidget);
    expect(find.text('RECEPTION'), findsOneWidget);
  });
}
