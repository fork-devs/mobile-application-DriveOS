import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event_bus.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/inventory/application/inventory_application.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';

/// Presentation ViewModel managing branch inventory products, category/stock
/// filters, and catalog creation.
class InventoryViewModel extends ChangeNotifier {
  final ManageInventoryProducts _manageProducts;
  final SessionStorage _sessionStorage;
  final DomainEventBus? _eventBus;
  StreamSubscription<ActiveBranchChangedEvent>? _branchSubscription;

  /// Creates an [InventoryViewModel].
  InventoryViewModel({
    required this._manageProducts,
    required this._sessionStorage,
    this._eventBus,
  }) {
    _branchSubscription =
        _eventBus?.on<ActiveBranchChangedEvent>().listen((_) => loadProducts());
  }

  /// Whether inventory items are currently loading.
  bool isLoading = false;

  /// Latest error message, if any.
  String? errorMessage;

  /// Whether only low-stock products should be fetched.
  bool lowStockOnly = false;

  /// Active category filter (`null` means all categories).
  String? selectedCategory;

  /// Search query filtering loaded products by name or SKU.
  String searchQuery = '';

  /// Raw products loaded for the active branch.
  List<InventoryProduct> products = const [];

  /// Active suppliers in the current tenant.
  List<Supplier> suppliers = const [];

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage.activeBranchId ?? '';

  /// Active branch display name from [SessionStorage].
  String get activeBranchName =>
      _sessionStorage.activeBranchName ?? 'DriveOS Branch';

  /// Products filtered locally by [searchQuery].
  List<InventoryProduct> get filteredProducts {
    final query = searchQuery.trim().toLowerCase();
    if (query.isEmpty) return products;
    return products
        .where(
          (p) =>
              p.name.toLowerCase().contains(query) ||
              p.sku.toLowerCase().contains(query),
        )
        .toList();
  }

  /// Returns [filteredProducts] matching [stockTab] (`null`, `'LOW_STOCK'`, or
  /// `'OUT_OF_STOCK'`).
  List<InventoryProduct> productsForStockTab(String? stockTab) {
    final base = filteredProducts;
    if (stockTab == null) return base;
    if (stockTab == 'OUT_OF_STOCK') {
      return base.where((p) => p.currentStock <= 0).toList();
    }
    if (stockTab == 'LOW_STOCK') {
      return base
          .where(
            (p) =>
                p.currentStock > 0 &&
                (p.lowStockAlert || p.currentStock <= p.minimumStock),
          )
          .toList();
    }
    return base;
  }

  /// Updates [searchQuery] and notifies listeners.
  void setSearchQuery(String value) {
    searchQuery = value;
    notifyListeners();
  }

  /// Updates [lowStockOnly] and reloads products.
  Future<void> setLowStockOnly(bool value) {
    if (lowStockOnly == value) return Future.value();
    lowStockOnly = value;
    return loadProducts();
  }

  /// Updates [selectedCategory] and reloads products.
  Future<void> setCategory(String? category) {
    final normalized =
        (category == null || category == 'ALL') ? null : category;
    if (selectedCategory == normalized) return Future.value();
    selectedCategory = normalized;
    return loadProducts();
  }

  /// Fetches branch products from [ManageInventoryProducts].
  Future<void> loadProducts([String? branchId]) async {
    final targetBranch = branchId ?? activeBranchId;
    if (targetBranch.isEmpty) {
      products = const [];
      notifyListeners();
      return;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      products = await _manageProducts.listByBranch(
        branchId: targetBranch,
        category: selectedCategory,
        lowStockOnly: lowStockOnly ? true : null,
      );
      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  /// Loads active suppliers for batch reception traceability.
  Future<void> loadSuppliers() async {
    try {
      suppliers = await _manageProducts.listSuppliers();
      notifyListeners();
    } catch (_) {
      // Keep suppliers empty quietly if unavailable.
    }
  }

  /// Creates a new supplier and prepends it to [suppliers].
  Future<Supplier?> createSupplier({
    required String name,
    String? taxId,
    String? phone,
  }) async {
    try {
      final created = await _manageProducts.createSupplier(
        name: name,
        taxId: taxId,
        phone: phone,
      );
      suppliers = [created, ...suppliers];
      notifyListeners();
      return created;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  /// Creates a new catalog product in the active branch.
  Future<bool> createProduct({
    required String category,
    required String name,
    required String sku,
    required double salePrice,
    required int minimumStock,
    String? description,
    String? mpn,
    String? unitOfMeasure,
    String? warehouseLocation,
    int? maximumStock,
    String? compatibility,
  }) async {
    if (activeBranchId.isEmpty) {
      errorMessage = 'Please select an active branch first.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final created = await _manageProducts.create(
        branchId: activeBranchId,
        category: category,
        name: name,
        sku: sku,
        description: description,
        salePrice: salePrice,
        minimumStock: minimumStock,
        mpn: mpn,
        unitOfMeasure: unitOfMeasure,
        warehouseLocation: warehouseLocation,
        maximumStock: maximumStock,
        compatibility: compatibility,
      );
      products = [created, ...products];
      isLoading = false;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Registers a FIFO batch directly or via a traceable [GoodsReceipt] when
  /// [supplierId] and [invoiceNumber] are provided.
  Future<bool> registerBatch({
    required String productId,
    required String batchNumber,
    required int quantity,
    required double purchasePrice,
    DateTime? expirationDate,
    String? supplierId,
    String? invoiceNumber,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final hasSupplier = supplierId != null && supplierId.isNotEmpty;
      final hasInvoice =
          invoiceNumber != null && invoiceNumber.trim().isNotEmpty;
      if (hasSupplier && hasInvoice && activeBranchId.isNotEmpty) {
        await _manageProducts.createDirectReceipt(
          branchId: activeBranchId,
          supplierId: supplierId,
          invoiceNumber: invoiceNumber,
          productId: productId,
          batchNumber: batchNumber,
          quantity: quantity,
          purchasePrice: purchasePrice,
          expirationDate: expirationDate,
        );
      } else {
        await _manageProducts.addBatch(
          productId: productId,
          batchNumber: batchNumber,
          quantity: quantity,
          purchasePrice: purchasePrice,
          expirationDate: expirationDate,
        );
      }
      await loadProducts();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _branchSubscription?.cancel();
    super.dispose();
  }
}
