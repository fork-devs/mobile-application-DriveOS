import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';

/// Modal bottom sheet allowing workshop staff to select an inventory spare part
/// from the active branch and dispatch a stock-bounded quantity.
class SparePartPickerSheet extends StatefulWidget {
  /// Loader returning available branch inventory products.
  final Future<List<InventoryProduct>> Function() loadProducts;

  /// Callback invoked when dispatching [quantity] of [product].
  ///
  /// Returns an error message on failure, or `null` when successful.
  final Future<String?> Function(InventoryProduct product, int quantity)
  onDispatch;

  /// Product identifiers already attached to the target task.
  final Set<String> attachedProductIds;

  /// Creates a [SparePartPickerSheet].
  const SparePartPickerSheet({
    super.key,
    required this.loadProducts,
    required this.onDispatch,
    this.attachedProductIds = const {},
  });

  @override
  State<SparePartPickerSheet> createState() => _SparePartPickerSheetState();
}

class _SparePartPickerSheetState extends State<SparePartPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _loadError;
  String? _submitError;
  List<InventoryProduct> _products = const [];
  InventoryProduct? _selectedProduct;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchProducts() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final items = await widget.loadProducts();
      if (!mounted) return;
      setState(() {
        _products = items;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  List<InventoryProduct> get _filteredProducts {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _products;
    return _products.where((p) {
      return p.name.toLowerCase().contains(query) ||
          p.sku.toLowerCase().contains(query) ||
          p.category.toLowerCase().contains(query);
    }).toList();
  }

  bool _isSelectable(InventoryProduct product) {
    return product.currentStock > 0 &&
        !widget.attachedProductIds.contains(product.id);
  }

  void _selectProduct(InventoryProduct product) {
    if (!_isSelectable(product)) return;
    setState(() {
      _selectedProduct = product;
      _quantity = 1;
      _submitError = null;
    });
  }

  Future<void> _handleDispatch() async {
    final selected = _selectedProduct;
    if (selected == null || _isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    final error = await widget.onDispatch(selected, _quantity);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _isSubmitting = false;
      _submitError = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final filtered = _filteredProducts;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: DriveOSColors.primaryBlue.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        color: DriveOSColors.primaryBlue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Add Spare Part',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                          Text(
                            'Active branch inventory catalog',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                      color: const Color(0xFF64748B),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by name, SKU, or category...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.clear_rounded, size: 18),
                          )
                        : null,
                    filled: true,
                    fillColor: DriveOSColors.warmNeutral,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DriveOSColors.borderSlate,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DriveOSColors.borderSlate,
                      ),
                    ),
                  ),
                ),
              ),
              const Divider(height: 1, color: DriveOSColors.borderSlate),
              Expanded(child: _buildBody(filtered)),
              if (_selectedProduct != null) _buildDispatchBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(List<InventoryProduct> filtered) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: DriveOSSkeletonCardList(itemCount: 4),
      );
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: DriveOSColors.severityCrimson,
              ),
              const SizedBox(height: 12),
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _fetchProducts,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DriveOSEmptyStateIcon(
                icon: Icons.inventory_2_outlined,
                color: DriveOSColors.primaryBlue,
              ),
              const SizedBox(height: 14),
              Text(
                _products.isEmpty
                    ? 'No spare parts registered in this branch.'
                    : 'No spare parts match your search.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: DriveOSColors.graphiteText,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final moneyFmt = NumberFormat('#,##0.00', 'en_US');
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final product = filtered[index];
        final alreadyAttached =
            widget.attachedProductIds.contains(product.id);
        final outOfStock = product.currentStock <= 0;
        final selectable = _isSelectable(product);
        final isSelected = _selectedProduct?.id == product.id;

        return InkWell(
          onTap: selectable ? () => _selectProduct(product) : null,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSelected
                  ? DriveOSColors.primaryBlue.withAlpha(14)
                  : selectable
                      ? Colors.white
                      : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? DriveOSColors.primaryBlue
                    : DriveOSColors.borderSlate,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                _PickerThumb(imageUrl: product.imageUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: selectable
                              ? DriveOSColors.graphiteText
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${product.sku} · ${product.category}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildStockBadge(
                        product: product,
                        alreadyAttached: alreadyAttached,
                        outOfStock: outOfStock,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'S/ ${moneyFmt.format(product.salePrice)}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: selectable
                            ? DriveOSColors.primaryBlue
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: isSelected
                          ? DriveOSColors.primaryBlue
                          : const Color(0xFFCBD5E1),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStockBadge({
    required InventoryProduct product,
    required bool alreadyAttached,
    required bool outOfStock,
  }) {
    late final Color bg;
    late final Color fg;
    late final String label;

    if (alreadyAttached) {
      bg = const Color(0xFFE2E8F0);
      fg = const Color(0xFF475569);
      label = 'Already on task';
    } else if (outOfStock) {
      bg = DriveOSColors.severityCrimson.withAlpha(24);
      fg = DriveOSColors.severityCrimson;
      label = 'Out of stock';
    } else if (product.lowStockAlert) {
      bg = DriveOSColors.severityAmber.withAlpha(28);
      fg = const Color(0xFFB45309);
      label = 'Low stock: ${product.currentStock}';
    } else {
      bg = DriveOSColors.preventiveGreen.withAlpha(24);
      fg = DriveOSColors.preventiveGreen;
      label = 'Stock: ${product.currentStock}';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildDispatchBar() {
    final selected = _selectedProduct!;
    final total = selected.salePrice * _quantity;
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: DriveOSColors.borderSlate)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_submitError != null) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: DriveOSColors.severityCrimson.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _submitError!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: DriveOSColors.severityCrimson,
                ),
              ),
            ),
          ],
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                    Text(
                      'Total: S/ ${moneyFmt.format(total)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: DriveOSColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _isSubmitting || _quantity <= 1
                    ? null
                    : () => setState(() => _quantity--),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                '$_quantity',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                onPressed: _isSubmitting || _quantity >= selected.currentStock
                    ? null
                    : () => setState(() => _quantity++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DriveOSLiquidButton(
            expand: true,
            height: 46,
            borderRadius: 14,
            icon: Icons.add_shopping_cart_rounded,
            label: _isSubmitting ? 'Adding...' : 'Add Spare Part',
            onPressed: _handleDispatch,
          ),
        ],
      ),
    );
  }
}

class _PickerThumb extends StatelessWidget {
  const _PickerThumb({this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          url,
          width: 46,
          height: 46,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(
      color: DriveOSColors.primaryBlue.withAlpha(14),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Icon(
      Icons.inventory_2_outlined,
      size: 22,
      color: DriveOSColors.primaryBlue,
    ),
  );
}
