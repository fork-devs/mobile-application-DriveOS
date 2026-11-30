import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/fleet/presentation/views/customer_directory_page.dart';

class _FakeFleetRepository implements FleetRepository {
  bool createCustomerCalled = false;

  @override
  Future<List<Vehicle>> getVehicles() async => const [
        Vehicle(
          id: 'v-1',
          tenantId: 't-1',
          customerId: 'c-1',
          plate: 'ABC-123',
          brand: 'Toyota',
          model: 'Corolla',
          year: 2022,
          vin: '1NXBR32E85Z123456',
          validationStatus: 'VALIDATED',
          status: 'ACTIVE',
          customerName: 'Maria Gomez',
        ),
      ];

  @override
  Future<List<Customer>> getCustomers() async => const [
        Customer(
          id: 'c-1',
          tenantId: 't-1',
          fullName: 'Maria Gomez',
          email: 'maria@example.com',
          phone: '999888777',
          docType: 'DNI',
          docNumber: '76543210',
          validationStatus: 'VALIDATED',
          status: 'ACTIVE',
        ),
        Customer(
          id: 'c-2',
          tenantId: 't-1',
          fullName: 'Carlos Perez',
          email: 'carlos@example.com',
          phone: '988777666',
          docType: 'RUC',
          docNumber: '20123456789',
          validationStatus: 'PENDING',
          status: 'ACTIVE',
        ),
      ];

  @override
  Future<Customer> createCustomer({
    required String fullName,
    required String email,
    required String phone,
    required String docType,
    required String docNumber,
  }) async {
    createCustomerCalled = true;
    return Customer(
      id: 'c-3',
      tenantId: 't-1',
      fullName: fullName,
      email: email,
      phone: phone,
      docType: docType,
      docNumber: docNumber,
      validationStatus: 'PENDING',
      status: 'ACTIVE',
    );
  }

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
  testWidgets('CustomerDirectoryPage filters by query and creates customer', (
    tester,
  ) async {
    final repo = _FakeFleetRepository();

    await tester.pumpWidget(
      _wrapWithApp(
        CustomerDirectoryPage(
          getCustomers: GetCustomers(repo),
          createCustomer: CreateCustomer(repo),
          getVehicles: GetVehicles(repo),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Maria Gomez'), findsOneWidget);
    expect(find.text('maria@example.com'), findsOneWidget);
    expect(find.text('Carlos Perez'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '76543210');
    await tester.pumpAndSettle();

    expect(find.text('Maria Gomez'), findsOneWidget);
    expect(find.text('Carlos Perez'), findsNothing);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vehicles (1)'));
    await tester.pumpAndSettle();
    expect(find.text('ABC-123'), findsOneWidget);

    await tester.tap(find.text('Customers (2)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add customer'));
    await tester.pumpAndSettle();

    final formFields = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(formFields.at(0), 'Lucia Torres');
    await tester.enterText(formFields.at(1), 'lucia@example.com');
    await tester.enterText(formFields.at(2), '977666555');
    await tester.enterText(formFields.at(3), '44556677');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repo.createCustomerCalled, isTrue);
  });
}
