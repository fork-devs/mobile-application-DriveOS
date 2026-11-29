import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/inventory/application/inventory_application.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/widgets/product_thumbnail.dart';
import 'package:mobile_application_driveos/features/inventory/presentation/widgets/stock_indicator_chip.dart';

/// Detail view for an [InventoryProduct] showing its photo/placeholder, KPI
/// grid, FIFO purchase batches, batch registration, and product editing.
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

  Future<void> _showEditProductSheet() async {
    final loc = AppLocalizations.of(context);
    final nameCtrl = TextEditingController(text: _product.name);
    final categoryCtrl = TextEditingController(text: _product.category);
    final descCtrl = TextEditingController(text: _product.description ?? '');
    final priceCtrl = TextEditingController(
      text: _product.salePrice.toStringAsFixed(2),
    );
    final minStockCtrl = TextEditingController(
      text: _product.minimumStock.toString(),
    );
    final formKey = GlobalKey<FormState>();
    final picker = ImagePicker();
    String? pickedImagePath;
    var isSaving = false;

    final updated = await showModalBottomSheet<InventoryProduct>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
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
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  loc.translate('edit_product'),
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'SKU: ${_product.sku}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: DriveOSColors.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: () {
                          showModalBottomSheet<void>(
                            context: context,
                            backgroundColor: Colors.white,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (sourceCtx) => SafeArea(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListTile(
                                      leading: const Icon(
                                        Icons.photo_library_outlined,
                                        color: DriveOSColors.primaryBlue,
                                      ),
                                      title: const Text('Choose from gallery'),
                                      onTap: () async {
                                        Navigator.of(sourceCtx).pop();
                                        final picked = await picker.pickImage(
                                          source: ImageSource.gallery,
                                          maxWidth: 1400,
                                          maxHeight: 1400,
                                          imageQuality: 85,
                                        );
                                        if (picked != null) {
                                          setModalState(
                                            () => pickedImagePath = picked.path,
                                          );
                                        }
                                      },
                                    ),
                                    ListTile(
                                      leading: const Icon(
                                        Icons.photo_camera_outlined,
                                        color: DriveOSColors.primaryBlue,
                                      ),
                                      title: const Text('Take a photo'),
                                      onTap: () async {
                                        Navigator.of(sourceCtx).pop();
                                        final picked = await picker.pickImage(
                                          source: ImageSource.camera,
                                          maxWidth: 1400,
                                          maxHeight: 1400,
                                          imageQuality: 85,
                                        );
                                        if (picked != null) {
                                          setModalState(
                                            () => pickedImagePath = picked.path,
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: DriveOSColors.warmNeutral,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: DriveOSColors.borderSlate,
                            ),
                          ),
                          child: Row(
                            children: [
                              ProductThumbnail(
                                imageUrl: _product.imageUrl,
                                localFilePath: pickedImagePath,
                                size: 54,
                                borderRadius: 12,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  loc.translate('tap_change_photo'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.photo_camera_outlined,
                                size: 20,
                                color: DriveOSColors.primaryBlue,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: authInputDecoration(
                          hintText: 'Name',
                          prefixIcon: Icons.inventory_2_outlined,
                        ).copyWith(labelText: 'Name'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: categoryCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: authInputDecoration(
                          hintText: 'Category',
                          prefixIcon: Icons.category_outlined,
                        ).copyWith(labelText: 'Category'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: authInputDecoration(
                          hintText: 'Description',
                          prefixIcon: Icons.notes_rounded,
                        ).copyWith(labelText: 'Description'),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: priceCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: authInputDecoration(
                                hintText: 'Sale price',
                                prefixIcon: Icons.payments_outlined,
                              ).copyWith(labelText: 'Sale price'),
                              validator: (v) {
                                final p = double.tryParse(v ?? '');
                                return p == null || p < 0 ? 'Invalid' : null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: minStockCtrl,
                              keyboardType: TextInputType.number,
                              decoration: authInputDecoration(
                                hintText: 'Min stock',
                                prefixIcon: Icons.warning_amber_rounded,
                              ).copyWith(labelText: 'Min stock'),
                              validator: (v) {
                                final m = int.tryParse(v ?? '');
                                return m == null || m < 0 ? 'Invalid' : null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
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
                            try {
                              var result = await _manageProducts.update(
                                productId: _product.id,
                                category: categoryCtrl.text,
                                name: nameCtrl.text,
                                description: descCtrl.text,
                                salePrice: double.parse(priceCtrl.text.trim()),
                                minimumStock: int.parse(
                                  minStockCtrl.text.trim(),
                                ),
                              );
                              if (pickedImagePath != null &&
                                  pickedImagePath!.isNotEmpty) {
                                result = await _manageProducts.uploadImage(
                                  productId: _product.id,
                                  filePath: pickedImagePath!,
                                );
                              }
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop(result);
                              }
                            } catch (e) {
                              if (!sheetCtx.mounted) return;
                              setModalState(() => isSaving = false);
                              DriveOSToast.show(
                                sheetCtx,
                                e.toString().replaceFirst('Exception: ', ''),
                                type: DriveOSToastType.error,
                              );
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

    if (updated != null && mounted) {
      setState(() => _product = updated);
      DriveOSToast.show(
        context,
        loc.translate('save'),
        type: DriveOSToastType.success,
      );
    }
  }

  Future<void> _showAddBatchDialog() async {
    final loc = AppLocalizations.of(context);
    final batchCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    DateTime? expirationDate;
    var isSaving = false;

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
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
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.translate('add_batch'),
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: DriveOSColors.graphiteText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_product.sku} · ${_product.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: DriveOSColors.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: batchCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: authInputDecoration(
                        hintText: 'LOT-2026-01',
                        prefixIcon: Icons.qr_code_rounded,
                      ).copyWith(labelText: 'Batch Number'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: qtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: authInputDecoration(
                              hintText: '10',
                              prefixIcon: Icons.inventory_2_outlined,
                            ).copyWith(labelText: 'Quantity'),
                            validator: (v) {
                              final q = int.tryParse(v ?? '');
                              return q == null || q <= 0
                                  ? 'Invalid quantity'
                                  : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: authInputDecoration(
                              hintText: '0.00',
                              prefixIcon: Icons.payments_outlined,
                            ).copyWith(labelText: 'Purchase Price (S/)'),
                            validator: (v) {
                              final p = double.tryParse(v ?? '');
                              return p == null || p <= 0
                                  ? 'Invalid price'
                                  : null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate:
                              DateTime.now().add(const Duration(days: 365)),
                          firstDate: DateTime.now(),
                          lastDate:
                              DateTime.now().add(const Duration(days: 365 * 5)),
                        );
                        if (picked != null) {
                          setModalState(() => expirationDate = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: DriveOSColors.warmNeutral,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: DriveOSColors.borderSlate,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.event_outlined,
                              size: 18,
                              color: DriveOSColors.primaryBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                expirationDate != null
                                    ? 'Expires: ${DateFormat('yyyy-MM-dd').format(expirationDate!)}'
                                    : 'Expiration date (optional)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: expirationDate != null
                                      ? DriveOSColors.graphiteText
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                            if (expirationDate != null)
                              GestureDetector(
                                onTap: () =>
                                    setModalState(() => expirationDate = null),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 17,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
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
                          try {
                            await _manageProducts.addBatch(
                              productId: _product.id,
                              batchNumber: batchCtrl.text,
                              quantity: int.parse(qtyCtrl.text.trim()),
                              purchasePrice: double.parse(
                                priceCtrl.text.trim(),
                              ),
                              expirationDate: expirationDate,
                            );
                            if (sheetCtx.mounted) {
                              Navigator.of(sheetCtx).pop(true);
                            }
                          } catch (e) {
                            if (!sheetCtx.mounted) return;
                            setModalState(() => isSaving = false);
                            DriveOSToast.show(
                              sheetCtx,
                              e.toString().replaceFirst('Exception: ', ''),
                              type: DriveOSToastType.error,
                            );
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
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');
    final valuation = _product.salePrice * _product.currentStock;
    final isOptimal = _product.currentStock > _product.minimumStock;

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      floatingActionButton: DriveOSPrimaryPillButton(
        onPressed: _showAddBatchDialog,
        icon: Icons.add_box_outlined,
        label: loc.translate('add_batch'),
      ),
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: _product.sku,
          subtitle:
              '${loc.translate('kardex_batches_subtitle')} · ${_product.category}',
          showBackButton: true,
          actions: [
            DriveOSLiquidIconButton(
              tooltip: loc.translate('edit_product'),
              icon: Icons.edit_outlined,
              onDarkBackground: true,
              size: 40,
              onPressed: _showEditProductSheet,
            ),
          ],
        ),
        body: DriveOSPullToRefresh(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: DriveOSColors.primaryBlue.withAlpha(20),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _product.category,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: DriveOSColors.primaryBlue,
                            ),
                          ),
                        ),
                        const Spacer(),
                        StockIndicatorChip(
                          currentStock: _product.currentStock,
                          minimumStock: _product.minimumStock,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ProductThumbnail(
                          imageUrl: _product.imageUrl,
                          size: 64,
                          borderRadius: 14,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _product.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: DriveOSColors.graphiteText,
                                ),
                              ),
                              if (_product.description != null &&
                                  _product.description!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _product.description!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricBox(
                      title: loc.translate('current_stock_title'),
                      value: '${_product.currentStock} pcs',
                      subtitle:
                          '${loc.translate('min_alert_subtitle')}: ${_product.minimumStock}',
                      icon: Icons.inventory_2_outlined,
                      color: isOptimal
                          ? DriveOSColors.preventiveGreen
                          : DriveOSColors.severityAmber,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricBox(
                      title: loc.translate('valuation_title'),
                      value: 'S/ ${moneyFmt.format(valuation)}',
                      subtitle: loc.translate('stock_cost_subtitle'),
                      icon: Icons.savings_outlined,
                      color: DriveOSColors.primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricBox(
                      title: loc.translate('sale_price_title'),
                      value: 'S/ ${moneyFmt.format(_product.salePrice)}',
                      subtitle: loc.translate('per_unit_subtitle'),
                      icon: Icons.sell_outlined,
                      color: DriveOSColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricBox(
                      title: loc.translate('batches_title'),
                      value: '${_product.batches.length}',
                      subtitle: 'FIFO',
                      icon: Icons.layers_outlined,
                      color: DriveOSColors.secondaryTeal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    '${loc.translate('batches_title')} (${_product.batches.length})',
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
                      const DriveOSEmptyStateIcon(),
                      const SizedBox(height: 12),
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
                  (batch) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: DriveOSColors.borderSlate),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withAlpha(6),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: DriveOSColors.primaryBlue.withAlpha(18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.layers_outlined,
                            size: 18,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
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
                              const SizedBox(height: 3),
                              Text(
                                'Remaining: ${batch.remainingQuantity}/${batch.quantity}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'S/ ${moneyFmt.format(batch.purchasePrice)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricBox({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DriveOSColors.borderSlate),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withAlpha(7),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}
