import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/inventory/application/inventory_application.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';

/// Shows the FIFO batch & traceable supplier receipt bottom sheet for [product].
///
/// Returns `true` when a batch or goods receipt was registered successfully.
Future<bool?> showRegisterBatchSheet({
  required BuildContext context,
  required InventoryProduct product,
  required ManageInventoryProducts manageProducts,
  String? branchId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _RegisterBatchSheetContent(
      product: product,
      manageProducts: manageProducts,
      branchId: branchId,
    ),
  );
}

class _RegisterBatchSheetContent extends StatefulWidget {
  final InventoryProduct product;
  final ManageInventoryProducts manageProducts;
  final String? branchId;

  const _RegisterBatchSheetContent({
    required this.product,
    required this.manageProducts,
    this.branchId,
  });

  @override
  State<_RegisterBatchSheetContent> createState() =>
      _RegisterBatchSheetContentState();
}

class _RegisterBatchSheetContentState
    extends State<_RegisterBatchSheetContent> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _batchCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _priceCtrl;
  final TextEditingController _invoiceCtrl = TextEditingController();

  List<Supplier> _suppliers = const [];
  String? _selectedSupplierId;
  DateTime? _expirationDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final cleanSku = widget.product.sku.replaceAll('-', '').trim();
    _batchCtrl = TextEditingController(
      text: 'LOT-$cleanSku-${now.month}${now.day}',
    );
    _qtyCtrl = TextEditingController(text: '10');
    _priceCtrl = TextEditingController();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    try {
      final list = await widget.manageProducts.listSuppliers();
      if (mounted) {
        setState(() => _suppliers = list);
      }
    } catch (_) {
      // Keep optional supplier list empty quietly if unavailable.
    }
  }

  @override
  void dispose() {
    _batchCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _invoiceCtrl.dispose();
    super.dispose();
  }

  Future<void> _createQuickSupplier() async {
    final nameCtrl = TextEditingController();
    final taxCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final quickFormKey = GlobalKey<FormState>();
    var isSaving = false;

    final created = await showModalBottomSheet<Supplier>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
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
              key: quickFormKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'New Supplier',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: DriveOSColors.graphiteText,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Quick supplier registration',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: DriveOSColors.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: authInputDecoration(
                        hintText: 'e.g. Repuestos Lima S.A.C.',
                        prefixIcon: Icons.business_outlined,
                      ).copyWith(labelText: 'Supplier Name'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: taxCtrl,
                      keyboardType: TextInputType.number,
                      decoration: authInputDecoration(
                        hintText: '20123456789 (Optional)',
                        prefixIcon: Icons.badge_outlined,
                      ).copyWith(labelText: 'RUC / Tax ID (Optional)'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: authInputDecoration(
                        hintText: '+51 999 888 777 (Optional)',
                        prefixIcon: Icons.phone_outlined,
                      ).copyWith(labelText: 'Phone (Optional)'),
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
                          if (!quickFormKey.currentState!.validate()) return;
                          setModalState(() => isSaving = true);
                          () async {
                            try {
                              final s =
                                  await widget.manageProducts.createSupplier(
                                name: nameCtrl.text,
                                taxId: taxCtrl.text.trim().isEmpty
                                    ? null
                                    : taxCtrl.text,
                                phone: phoneCtrl.text.trim().isEmpty
                                    ? null
                                    : phoneCtrl.text,
                              );
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop(s);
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

    nameCtrl.dispose();
    taxCtrl.dispose();
    phoneCtrl.dispose();

    if (created != null && mounted) {
      setState(() {
        _suppliers = [created, ..._suppliers];
        _selectedSupplierId = created.id;
      });
    }
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final supplierId = _selectedSupplierId;
      final invoiceNumber = _invoiceCtrl.text.trim();
      final effectiveBranch = widget.branchId ?? widget.product.branchId;

      if (supplierId != null &&
          supplierId.isNotEmpty &&
          invoiceNumber.isNotEmpty &&
          effectiveBranch.isNotEmpty) {
        await widget.manageProducts.createDirectReceipt(
          branchId: effectiveBranch,
          supplierId: supplierId,
          invoiceNumber: invoiceNumber,
          productId: widget.product.id,
          batchNumber: _batchCtrl.text,
          quantity: int.parse(_qtyCtrl.text.trim()),
          purchasePrice: double.parse(_priceCtrl.text.trim()),
          expirationDate: _expirationDate,
        );
      } else {
        await widget.manageProducts.addBatch(
          productId: widget.product.id,
          batchNumber: _batchCtrl.text,
          quantity: int.parse(_qtyCtrl.text.trim()),
          purchasePrice: double.parse(_priceCtrl.text.trim()),
          expirationDate: _expirationDate,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      DriveOSToast.show(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        type: DriveOSToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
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
                          '${widget.product.sku} · ${widget.product.name}',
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
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Divider(height: 20, color: DriveOSColors.borderSlate),
              TextFormField(
                controller: _batchCtrl,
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
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: authInputDecoration(
                        hintText: '10',
                        prefixIcon: Icons.inventory_2_outlined,
                      ).copyWith(
                        labelText: 'Quantity (${widget.product.unitOfMeasure})',
                      ),
                      validator: (v) {
                        final q = int.tryParse(v ?? '');
                        return q == null || q <= 0 ? 'Invalid quantity' : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: authInputDecoration(
                        hintText: '0.00',
                        prefixIcon: Icons.payments_outlined,
                      ).copyWith(labelText: 'Purchase Price (S/)'),
                      validator: (v) {
                        final p = double.tryParse(v ?? '');
                        return p == null || p <= 0 ? 'Invalid price' : null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedSupplierId,
                      isExpanded: true,
                      decoration: authInputDecoration(
                        hintText: 'Supplier (optional)',
                        prefixIcon: Icons.business_outlined,
                      ).copyWith(labelText: 'Supplier (optional)'),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('No supplier (direct batch)'),
                        ),
                        ..._suppliers.map(
                          (s) => DropdownMenuItem<String>(
                            value: s.id,
                            child: Text(
                              s.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (val) =>
                          setState(() => _selectedSupplierId = val),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'New Supplier',
                    onPressed: _createQuickSupplier,
                    icon: const Icon(Icons.add_business_outlined, size: 20),
                  ),
                ],
              ),
              if (_selectedSupplierId != null) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _invoiceCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: authInputDecoration(
                    hintText: 'F001-0004521',
                    prefixIcon: Icons.receipt_long_outlined,
                  ).copyWith(labelText: 'Invoice / Guide Number'),
                  validator: (v) {
                    if (_selectedSupplierId != null &&
                        (v == null || v.trim().isEmpty)) {
                      return 'Required for supplier receipt';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate:
                        DateTime.now().add(const Duration(days: 365)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
                  );
                  if (picked != null) {
                    setState(() => _expirationDate = picked);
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
                    border: Border.all(color: DriveOSColors.borderSlate),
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
                          _expirationDate != null
                              ? 'Expires: ${DateFormat('yyyy-MM-dd').format(_expirationDate!)}'
                              : 'Expiration date (optional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _expirationDate != null
                                ? DriveOSColors.graphiteText
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                      if (_expirationDate != null)
                        GestureDetector(
                          onTap: () => setState(() => _expirationDate = null),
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
              if (_isSaving)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: DriveOSInlineProgress(
                      label: 'Registering batch...',
                    ),
                  ),
                )
              else
                DriveOSLiquidButton(
                  label: loc.translate('save'),
                  expand: true,
                  height: 48,
                  borderRadius: 14,
                  onPressed: _submit,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
