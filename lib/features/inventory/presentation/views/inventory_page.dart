import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_kanban_tab_bar.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';
import 'package:mobile_application_driveos/features/inventory/application/inventory_application.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/controllers/inventory_view_model.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/views/product_detail_page.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/widgets/product_thumbnail.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/widgets/register_batch_sheet.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/widgets/stock_indicator_chip.dart';

/// Workshop branch inventory catalog page with search, category filter sheet,
/// Kanban stock status tabs, and product creation.
class InventoryPage extends StatefulWidget {
  /// Optional injected [InventoryViewModel] for testing.
  final InventoryViewModel? viewModel;

  /// Optional explicit branch identifier override.
  final String? branchId;

  /// Creates an [InventoryPage].
  const InventoryPage({
    super.key,
    this.viewModel,
    this.branchId,
  });

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage>
    with SingleTickerProviderStateMixin {
  static const List<String> _categories = [
    'ALL',
    'LUBRICANTES',
    'FILTROS',
    'FRENOS',
    'SUSPENSION',
    'MOTOR',
    'ILUMINACION',
  ];

  static const List<String> _productCategories = [
    'LUBRICANTES',
    'FILTROS',
    'FRENOS',
    'SUSPENSION',
    'MOTOR',
    'ILUMINACION',
  ];

  static const List<String> _units = [
    'UNIT',
    'LITRO',
    'GALON',
    'JUEGO',
    'PAR',
    'KIT',
  ];

  static const List<String?> _stockTabs = [
    null,
    'LOW_STOCK',
    'OUT_OF_STOCK',
  ];

  late final InventoryViewModel _viewModel;
  late final TabController _tabController;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<InventoryViewModel>();
    _tabController = TabController(length: _stockTabs.length, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.loadProducts(widget.branchId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showCreateProductModal() async {
    final nameController = TextEditingController();
    final skuController = TextEditingController();
    final priceController = TextEditingController();
    final minStockController = TextEditingController(text: '5');
    final mpnController = TextEditingController();
    final warehouseController = TextEditingController();
    final descriptionController = TextEditingController();
    var selectedCategory = _productCategories.first;
    var selectedUnit = _units.first;
    final formKey = GlobalKey<FormState>();
    var isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final loc = AppLocalizations.of(context);
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            loc.translate('new_product'),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(sheetContext).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: nameController,
                        decoration: authInputDecoration(
                          hintText: 'Name',
                          prefixIcon: Icons.inventory_2_outlined,
                        ).copyWith(labelText: 'Name'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: skuController,
                              textCapitalization: TextCapitalization.characters,
                              decoration: authInputDecoration(
                                hintText: 'SKU',
                                prefixIcon: Icons.qr_code_rounded,
                              ).copyWith(labelText: 'SKU'),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Required'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedCategory,
                              isExpanded: true,
                              decoration: authInputDecoration(
                                hintText: 'Category',
                                prefixIcon: Icons.category_outlined,
                              ).copyWith(labelText: 'Category'),
                              items: _productCategories
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(
                                        c,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setModalState(() => selectedCategory = value);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: priceController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: authInputDecoration(
                                hintText: 'Sale price',
                                prefixIcon: Icons.payments_outlined,
                              ).copyWith(labelText: 'Sale price'),
                              validator: (v) =>
                                  double.tryParse(v ?? '') == null
                                      ? 'Invalid'
                                      : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: minStockController,
                              keyboardType: TextInputType.number,
                              decoration: authInputDecoration(
                                hintText: 'Min stock',
                                prefixIcon: Icons.warning_amber_rounded,
                              ).copyWith(labelText: 'Min stock'),
                              validator: (v) => int.tryParse(v ?? '') == null
                                  ? 'Invalid'
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedUnit,
                              isExpanded: true,
                              decoration: authInputDecoration(
                                hintText: 'Unit',
                                prefixIcon: Icons.straighten_outlined,
                              ).copyWith(labelText: 'Unit of Measure'),
                              items: _units
                                  .map(
                                    (u) => DropdownMenuItem(
                                      value: u,
                                      child: Text(
                                        u,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setModalState(() => selectedUnit = value);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: mpnController,
                              textCapitalization: TextCapitalization.characters,
                              decoration: authInputDecoration(
                                hintText: 'MPN (Optional)',
                                prefixIcon: Icons.precision_manufacturing_outlined,
                              ).copyWith(labelText: 'MPN (Optional)'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: warehouseController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: authInputDecoration(
                          hintText: 'e.g. RACK-A2',
                          prefixIcon: Icons.location_on_outlined,
                        ).copyWith(labelText: 'Warehouse Location (Optional)'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descriptionController,
                        maxLines: 2,
                        decoration: authInputDecoration(
                          hintText: 'Specs or compatibility notes',
                          prefixIcon: Icons.notes_rounded,
                        ).copyWith(labelText: 'Description (Optional)'),
                      ),
                      const SizedBox(height: 18),
                      if (isSaving)
                        SizedBox(
                          height: 48,
                          child: Center(
                            child: DriveOSInlineProgress(
                              label: loc.translate('save'),
                            ),
                          ),
                        )
                      else
                        DriveOSLiquidButton(
                          label: loc.translate('save'),
                          expand: true,
                          height: 48,
                          borderRadius: 14,
                          onPressed: () {
                            if (isSaving) return;
                            if (!formKey.currentState!.validate()) return;
                            setModalState(() => isSaving = true);
                            () async {
                              final ok = await _viewModel.createProduct(
                                name: nameController.text,
                                sku: skuController.text,
                                category: selectedCategory,
                                salePrice: double.parse(priceController.text),
                                minimumStock: int.parse(minStockController.text),
                                description:
                                    descriptionController.text.trim().isEmpty
                                        ? null
                                        : descriptionController.text.trim(),
                                mpn: mpnController.text.trim().isEmpty
                                    ? null
                                    : mpnController.text.trim(),
                                unitOfMeasure: selectedUnit,
                                warehouseLocation:
                                    warehouseController.text.trim().isEmpty
                                        ? null
                                        : warehouseController.text.trim(),
                              );
                              if (!sheetContext.mounted) return;
                              setModalState(() => isSaving = false);
                              if (ok) {
                                Navigator.of(sheetContext).pop();
                              }
                            }();
                          },
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openCategoryFilterSheet() {
    final loc = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: DriveOSColors.borderSlate,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  loc.translate('filter_by_category'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: _categories.map((cat) {
                    final isSelected = (cat == 'ALL' &&
                            _viewModel.selectedCategory == null) ||
                        _viewModel.selectedCategory == cat;
                    return InkWell(
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _viewModel.setCategory(cat);
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? DriveOSColors.primaryBlue
                              : DriveOSColors.warmNeutral,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? DriveOSColors.primaryBlue
                                : DriveOSColors.borderSlate,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : DriveOSColors.graphiteText,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openProductDetail(InventoryProduct product) {
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (_) => ProductDetailPage(initialProduct: product),
          ),
        )
        .then((_) => _viewModel.loadProducts(widget.branchId));
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final hasCategoryFilter = vm.selectedCategory != null;
        final allItems = vm.productsForStockTab(null);

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          floatingActionButton: allItems.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 84),
                  child: DriveOSPrimaryPillButton(
                    key: const Key('fab_new_product'),
                    onPressed: _showCreateProductModal,
                    icon: Icons.add_rounded,
                    label: loc.translate('new_product'),
                  ),
                )
              : null,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('inventory_title'),
              subtitle:
                  '${loc.translate('inventory_subtitle')} · ${vm.activeBranchName}',
              actions: [
                DriveOSProfileAvatarButton(
                  tooltip: loc.translate('profile_title'),
                ),
              ],
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('inventory_search_input'),
                          controller: _searchController,
                          onChanged: vm.setSearchQuery,
                          decoration: InputDecoration(
                            hintText: loc.translate('search_inventory_hint'),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: Color(0xFF64748B),
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      vm.setSearchQuery('');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: DriveOSColors.borderSlate,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: DriveOSColors.borderSlate,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: hasCategoryFilter
                            ? const Color(0xFF0F172A)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: _openCategoryFilterSheet,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: hasCategoryFilter
                                    ? const Color(0xFF0F172A)
                                    : DriveOSColors.borderSlate,
                              ),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: hasCategoryFilter
                                  ? Colors.white
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                DriveOSKanbanTabBar(
                  controller: _tabController,
                  tabs: [
                    DriveOSKanbanTabItem(
                      label: loc.translate('all_tab'),
                      count: vm.productsForStockTab(null).length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('critical_stock_tab'),
                      count: vm.productsForStockTab('LOW_STOCK').length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('out_of_stock_tab'),
                      count: vm.productsForStockTab('OUT_OF_STOCK').length,
                    ),
                  ],
                ),
                if (vm.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: AuthErrorBanner(message: vm.errorMessage!),
                  ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: _stockTabs
                        .map((tab) => _buildStockTab(vm, tab, loc))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStockTab(
    InventoryViewModel vm,
    String? stockTab,
    AppLocalizations loc,
  ) {
    final items = vm.productsForStockTab(stockTab);

    return DriveOSPullToRefresh(
      key: ValueKey('inventory_tab_${stockTab ?? 'all'}'),
      onRefresh: () => vm.loadProducts(widget.branchId),
      child: DriveOSContentTransition(
        child: vm.isLoading && items.isEmpty
            ? const DriveOSSkeletonCardList(
                key: ValueKey('inventory_skeleton'),
              )
            : items.isEmpty
                ? LayoutBuilder(
                    key: const ValueKey('inventory_empty'),
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                32,
                                24,
                                32,
                                120,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const DriveOSEmptyStateIcon(),
                                  const SizedBox(height: 16),
                                  Text(
                                    loc.translate('no_products'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  DriveOSPrimaryPillButton(
                                    key: const Key('fab_new_product'),
                                    label: loc.translate('new_product'),
                                    icon: Icons.add_rounded,
                                    onPressed: _showCreateProductModal,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : ListView.separated(
                    key: const ValueKey('inventory_list'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final product = items[index];
                      return _ProductCard(
                        product: product,
                        onTap: () => _openProductDetail(product),
                        onAddBatch: () => _openAddBatchSheet(product),
                      );
                    },
                  ),
      ),
    );
  }

  Future<void> _openAddBatchSheet(InventoryProduct product) async {
    if (!getIt.isRegistered<ManageInventoryProducts>()) {
      _openProductDetail(product);
      return;
    }
    final added = await showRegisterBatchSheet(
      context: context,
      product: product,
      manageProducts: getIt<ManageInventoryProducts>(),
      branchId: _viewModel.activeBranchId,
    );
    if (added == true && mounted) {
      await _viewModel.loadProducts();
      if (mounted) {
        DriveOSToast.show(
          context,
          AppLocalizations.of(context).translate('add_batch'),
          type: DriveOSToastType.success,
        );
      }
    }
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onTap,
    required this.onAddBatch,
  });

  final InventoryProduct product;
  final VoidCallback onTap;
  final VoidCallback onAddBatch;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final totalValuation = product.salePrice * product.currentStock;
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');

    return Container(
      key: Key('product_card_${product.id}'),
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: DriveOSColors.primaryBlue.withAlpha(20),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        product.sku,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: DriveOSColors.primaryBlue,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: DriveOSColors.warmNeutral,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: DriveOSColors.borderSlate),
                        ),
                        child: Text(
                          product.category,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StockIndicatorChip(
                      currentStock: product.currentStock,
                      minimumStock: product.minimumStock,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProductThumbnail(
                      imageUrl: product.imageUrl,
                      size: 48,
                      borderRadius: 12,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                          if (product.description != null &&
                              product.description!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              product.description!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DriveOSColors.warmNeutral,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: DriveOSColors.borderSlate.withAlpha(140),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.translate('sale_price_label'),
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'S/ ${moneyFmt.format(product.salePrice)}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: DriveOSColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.translate('min_stock_short'),
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${product.minimumStock} pcs',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              loc.translate('valuation_label'),
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'S/ ${moneyFmt.format(totalValuation)}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: DriveOSColors.preventiveGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.layers_outlined,
                      size: 14,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${product.batches.length} ${loc.translate('batches_registered')} · Mín: ${product.minimumStock}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: onAddBatch,
                      icon: const Icon(Icons.add_rounded, size: 14),
                      label: Text(loc.translate('add_batch_btn')),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
