import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_orders_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/create_work_order_page.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/services_catalog_page.dart';

class _FakeOperationsRepository implements OperationsRepository {
  bool createServiceCalled = false;
  bool openWorkOrderCalled = false;

  @override
  Future<List<WorkshopService>> getServicesByBranch(String branchId) async =>
      const [
        WorkshopService(
          id: 'srv-1',
          branchId: 'br-1',
          name: 'Full Synthetic Oil Change',
          price: 120,
        ),
      ];

  @override
  Future<WorkshopService> createService({
    required String branchId,
    required String name,
    required double price,
  }) async {
    createServiceCalled = true;
    return WorkshopService(
      id: 'srv-2',
      branchId: branchId,
      name: name,
      price: price,
    );
  }

  @override
  Future<WorkOrder> openWorkOrder({
    required String customerId,
    required String vehicleId,
    required String branchId,
    String? mechanicId,
    String? title,
    String? customerConcern,
    required String diagnosis,
    String? appointmentId,
    int? mileageIn,
    DateTime? promisedAt,
    List<String> entryInspectionImages = const [],
  }) async {
    openWorkOrderCalled = true;
    return WorkOrder(
      orderId: 'wo-2',
      number: 'WO-2026-0002',
      status: 'OPEN',
      title: title,
      customerConcern: customerConcern,
      diagnosis: diagnosis,
      promisedAt: promisedAt,
    );
  }

  @override
  Future<List<WorkOrder>> getWorkOrders({
    String? status,
    String? branchId,
    String? vehicleId,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSessionStorage extends SessionStorage {
  @override
  String? get activeBranchId => 'br-1';

  @override
  String? get activeBranchName => 'Miraflores HQ';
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
  late _FakeOperationsRepository repo;
  late _FakeSessionStorage storage;

  setUp(() {
    repo = _FakeOperationsRepository();
    storage = _FakeSessionStorage();
  });

  group('Operations subpages', () {
    testWidgets('ServicesCatalogPage renders services and creates a new service',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          ServicesCatalogPage(
            branchId: 'br-1',
            manageServices: ManageWorkshopServices(repo),
            sessionStorage: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Services Catalog'), findsOneWidget);
      expect(find.text('Full Synthetic Oil Change'), findsOneWidget);
      expect(find.text('S/ 120.00'), findsOneWidget);

      await tester.tap(find.text('Add service'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Brake Pad Replacement');
      await tester.enterText(fields.at(1), '180');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(repo.createServiceCalled, isTrue);
    });

    testWidgets('CreateWorkOrderPage validates and opens work order', (
      tester,
    ) async {
      final vm = WorkOrdersViewModel(
        manageWorkOrders: ManageWorkOrders(repo),
        sessionStorage: storage,
      );

      await tester.pumpWidget(
        _wrapWithApp(CreateWorkOrderPage(viewModel: vm)),
      );
      await tester.pumpAndSettle();

      expect(find.text('New Work Order'), findsOneWidget);
      expect(find.text('Mechanic ID (optional)'), findsNothing);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'cust-1');
      await tester.enterText(fields.at(1), 'veh-1');
      await tester.enterText(fields.at(2), 'Engine misfire');
      await tester.enterText(fields.at(4), 'Engine misfire diagnostic');

      await tester.scrollUntilVisible(
        find.text('Open Work Order'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Open Work Order'));
      await tester.pumpAndSettle();

      expect(repo.openWorkOrderCalled, isTrue);
    });
  });
}
