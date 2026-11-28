import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/inventory/application/inventory_application.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';

/// Detail view for an [InventoryProduct] showing stock levels, FIFO purchase
/// batches, and batch registration.
class ProductDetailPage extends StatefulWidget {
  /// Initial product summary passed from the inventory list.
  final InventoryProduct initialProduct;

  /// Optional injected [ManageInventoryProducts] use case for testing.
  final ManageInventoryProducts? manageProducts;

  /// Creates a [ProductDetailPage].
  const ProductDetailPage({
    super.key,
    required this.initialProduct,
    this.manageProducts,
  });

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late final ManageInventoryProducts _manageProducts;
  late InventoryProduct _product = widget.initialProduct;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _manageProducts =
        widget.manageProducts ?? getIt<ManageInventoryProducts>();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _isLoading = true);
    try {
      final fresh = await _manageProducts.getById(_product.id);
      if (mounted) {
        setState(() {
          _product = fresh;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showAddBatchDialog() async {
    final loc = AppLocalizations.of(context);
    final batchCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final added = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(loc.translate('add_batch')),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: batchCtrl,
                decoration: const InputDecoration(labelText: 'Batch Number'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity'),
                validator: (v) {
                  final q = int.tryParse(v ?? '');
                  return q == null || q <= 0 ? 'Invalid quantity' : null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Purchase Price (S/)',
                ),
                validator: (v) {
                  final p = double.tryParse(v ?? '');
                  return p == null || p <= 0 ? 'Invalid price' : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(loc.translate('cancel')),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await _manageProducts.addBatch(
                productId: _product.id,
                batchNumber: batchCtrl.text,
                quantity: int.parse(qtyCtrl.text.trim()),
                purchasePrice: double.parse(priceCtrl.text.trim()),
              );
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
            },
            child: Text(loc.translate('save')),
          ),
        ],
      ),
    );

    if (added == true && mounted) {
      await _refresh();
      if (mounted) {
        DriveOSToast.show(
          context,
          loc.translate('add_batch'),
          type: DriveOSToastType.success,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final stockColor = _product.lowStockAlert
        ? DriveOSColors.severityCrimson
        : DriveOSColors.preventiveGreen;

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: DriveOSColors.primaryBlue,
        foregroundColor: Colors.white,
        onPressed: _showAddBatchDialog,
        icon: const Icon(Icons.add_box_outlined),
        label: Text(loc.translate('add_batch')),
      ),
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: _product.sku,
          subtitle: _product.category,
          showBackButton: true,
        ),
        body: DriveOSPullToRefresh(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: DriveOSColors.borderSlate),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _product.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                    if (_product.description != null &&
                        _product.description!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        _product.description!,
                        style: const TextStyle(
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'S/ ${_product.salePrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: stockColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${loc.translate('current_stock_label')}: ${_product.currentStock} / ${loc.translate('minimum_stock_label')}: ${_product.minimumStock}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: stockColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    loc.translate('batches_title'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: DriveOSColors.graphiteText,
                    ),
                  ),
                  if (_isLoading) ...[
                    const SizedBox(width: 8),
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              if (_product.batches.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      const DriveOSEmptyStateIcon(
                        icon: Icons.inventory_2_outlined,
                        color: DriveOSColors.primaryBlue,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        loc.translate('no_batches'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ..._product.batches.map(
                  (batch) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DriveOSTactileCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  batch.batchNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Remaining: ${batch.remainingQuantity}/${batch.quantity}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'S/ ${batch.purchasePrice.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: DriveOSColors.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
