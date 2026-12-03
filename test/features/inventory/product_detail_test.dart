import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/features/inventory/application/inventory_application.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/views/product_detail_page.dart';

class _FakeInventoryRepository implements InventoryRepository {
  bool addBatchCalled = false;

  static const _initial = InventoryProduct(
    id: 'prod-1',
    branchId: 'br-1',
    category: 'LUBRICANTES',
    name: 'Syntium 5W-30',
    sku: 'LUB-5W30',
    description: 'Full synthetic engine oil',
    salePrice: 48.0,
    minimumStock: 5,
    currentStock: 12,
    lowStockAlert: false,
    batches: [
      ProductBatch(
        id: 'b-1',
        batchNumber: 'LOT-2026-01',
        quantity: 20,
        remainingQuantity: 12,
        purchasePrice: 30.0,
      ),
    ],
  );

  @override
  Future<InventoryProduct> getProductById(String productId) async => _initial;

  @override
  Future<ProductBatch> addProductBatch({
    required String productId,
    required String batchNumber,
    required int quantity,
    required double purchasePrice,
    DateTime? expirationDate,
  }) async {
    addBatchCalled = true;
    return ProductBatch(
      id: 'b-2',
      batchNumber: batchNumber,
      quantity: quantity,
      remainingQuantity: quantity,
      purchasePrice: purchasePrice,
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
  testWidgets('ProductDetailPage renders batches and registers new batch', (
    tester,
  ) async {
    final repo = _FakeInventoryRepository();

    await tester.pumpWidget(
      _wrapWithApp(
        ProductDetailPage(
          initialProduct: _FakeInventoryRepository._initial,
          manageProducts: ManageInventoryProducts(repo),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LUB-5W30'), findsOneWidget);
    expect(find.text('Syntium 5W-30'), findsOneWidget);
    expect(find.text('LOT-2026-01'), findsOneWidget);

    await tester.tap(find.text('Register batch'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'LOT-2026-02');
    await tester.enterText(fields.at(1), '10');
    await tester.enterText(fields.at(2), '29.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repo.addBatchCalled, isTrue);
  });
}
