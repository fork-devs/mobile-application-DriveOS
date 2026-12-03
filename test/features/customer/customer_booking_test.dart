import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/core/application/core_application.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/customer/presentation/controllers/customer_home_view_model.dart';
import 'package:mobile_application_driveos/features/customer/presentation/views/customer_home_page.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

class _FakeOperationsRepo implements OperationsRepository {
  @override
  Future<List<WorkOrder>> getMyWorkOrders() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFleetRepo implements FleetRepository {
  bool uploaded = false;
  Appointment? createdAppointment;

  @override
  Future<List<Vehicle>> getMyVehicles() async => const [
        Vehicle(
          id: 'veh-1',
          tenantId: 't-1',
          customerId: 'cust-1',
          plate: 'ABC-123',
          brand: 'Toyota',
          model: 'Corolla',
          year: 2022,
          vin: '1HGBH41JXMN109186',
          validationStatus: 'VALIDATED',
          status: 'ACTIVE',
        ),
      ];

  @override
  Future<Vehicle> uploadVehicleImage({
    required String vehicleId,
    required String filePath,
  }) async {
    uploaded = true;
    return const Vehicle(
      id: 'veh-1',
      tenantId: 't-1',
      customerId: 'cust-1',
      plate: 'ABC-123',
      brand: 'Toyota',
      model: 'Corolla',
      year: 2022,
      vin: '1HGBH41JXMN109186',
      validationStatus: 'VALIDATED',
      status: 'ACTIVE',
      imageUrl: 'https://cdn.driveos.app/veh-1.jpg',
    );
  }

  @override
  Future<List<Appointment>> getAppointments({
    String? branchId,
    String? customerId,
    String? vehicleId,
    String? status,
  }) async =>
      const [];

  @override
  Future<Appointment> createAppointment({
    required String branchId,
    required String customerId,
    required String vehicleId,
    required DateTime scheduledStart,
    required DateTime scheduledEnd,
    String? notes,
  }) async {
    createdAppointment = Appointment(
      id: 'appt-new',
      branchId: branchId,
      customerId: customerId,
      vehicleId: vehicleId,
      scheduledStart: scheduledStart,
      scheduledEnd: scheduledEnd,
      status: 'SCHEDULED',
      notes: notes,
    );
    return createdAppointment!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCoreRepo implements CoreRepository {
  @override
  Future<EffectiveAvailability> getBranchAvailability({
    required String branchId,
    required String date,
  }) async =>
      EffectiveAvailability(
        branchId: branchId,
        date: date,
        open: true,
        openTime: '08:00:00',
        closeTime: '18:00:00',
        source: 'WORKSHOP_SCHEDULE',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSessionStorage extends SessionStorage {
  @override
  String? get userId => 'cust-1';

  @override
  String? get activeBranchId => 'br-1';
}

Widget _wrapWithApp(Widget child) {
  return MaterialApp(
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
}

void main() {
  test('CustomerHomeViewModel loads /vehicles/me and uploads photo', () async {
    final fleetRepo = _FakeFleetRepo();
    final coreRepo = _FakeCoreRepo();
    final vm = CustomerHomeViewModel(
      manageWorkOrders: ManageWorkOrders(_FakeOperationsRepo()),
      getVehicles: GetVehicles(fleetRepo),
      manageVehicle: ManageVehicle(fleetRepo),
      manageOperatingHours: ManageOperatingHours(coreRepo),
      createAppointment: CreateAppointment(fleetRepo),
      getAppointments: GetAppointments(fleetRepo),
      sessionStorage: _FakeSessionStorage(),
    );

    await vm.load();
    expect(vm.vehicles.length, 1);
    expect(vm.vehicles.first.plate, 'ABC-123');

    final ok = await vm.uploadVehiclePhoto(
      vehicleId: 'veh-1',
      filePath: '/tmp/car.jpg',
    );
    expect(ok, isTrue);
    expect(fleetRepo.uploaded, isTrue);
    expect(vm.vehicles.first.imageUrl, 'https://cdn.driveos.app/veh-1.jpg');

    final availability = await vm.checkAvailability(
      branchId: 'br-1',
      date: '2026-12-01',
    );
    expect(availability?.open, isTrue);

    final booked = await vm.bookAppointment(
      branchId: 'br-1',
      vehicleId: 'veh-1',
      scheduledStart: DateTime(2026, 12, 1, 10, 0),
      scheduledEnd: DateTime(2026, 12, 1, 11, 0),
      notes: 'Oil change',
    );
    expect(booked, isTrue);
    expect(fleetRepo.createdAppointment?.id, 'appt-new');
  });

  testWidgets('CustomerHomePage renders /vehicles/me and booking FAB',
      (tester) async {
    final fleetRepo = _FakeFleetRepo();
    final vm = CustomerHomeViewModel(
      manageWorkOrders: ManageWorkOrders(_FakeOperationsRepo()),
      getVehicles: GetVehicles(fleetRepo),
      manageVehicle: ManageVehicle(fleetRepo),
      manageOperatingHours: ManageOperatingHours(_FakeCoreRepo()),
      createAppointment: CreateAppointment(fleetRepo),
      getAppointments: GetAppointments(fleetRepo),
      sessionStorage: _FakeSessionStorage(),
    );

    await tester.pumpWidget(_wrapWithApp(CustomerHomePage(viewModel: vm)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fab_customer_book')), findsNothing);

    await tester.tap(find.byKey(const Key('customer_nav_appointments')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fab_customer_book')), findsOneWidget);

    await tester.tap(find.byKey(const Key('customer_nav_vehicles')));
    await tester.pumpAndSettle();

    expect(find.text('Toyota Corolla (2022)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('vehicle_card_veh-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('btn_upload_vehicle_photo_veh-1')), findsOneWidget);
    expect(find.byKey(const Key('btn_edit_vehicle_veh-1')), findsOneWidget);
  });
}
