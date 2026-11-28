import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/billing/domain/billing_domain.dart';
import 'package:mobile_application_driveos/features/billing/presentation/controllers/billing_view_model.dart';

/// Direct checkout screen issuing a SUNAT `BOLETA` or `FACTURA` for an
/// approved [Quote].
class CheckoutVoucherPage extends StatefulWidget {
  /// The approved quote being checked out.
  final Quote quote;

  /// ViewModel executing the checkout request.
  final BillingViewModel viewModel;

  /// Creates a [CheckoutVoucherPage].
  const CheckoutVoucherPage({
    super.key,
    required this.quote,
    required this.viewModel,
  });

  @override
  State<CheckoutVoucherPage> createState() => _CheckoutVoucherPageState();
}

class _CheckoutVoucherPageState extends State<CheckoutVoucherPage> {
  final _formKey = GlobalKey<FormState>();
  final _docNumberController = TextEditingController();
  final _customerNameController = TextEditingController();

  String _voucherType = 'BOLETA';
  String _docType = 'DNI';
  String _method = 'CASH';

  @override
  void dispose() {
    _docNumberController.dispose();
    _customerNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final result = await widget.viewModel.executeDirectCheckout(
      quoteId: widget.quote.id,
      type: _voucherType,
      customerDocumentType: _docType,
      customerDocumentNumber: _docNumberController.text,
      customerName: _customerNameController.text,
      method: _method,
    );
    if (result != null && mounted) {
      DriveOSToast.show(
        context,
        AppLocalizations.of(context).translate('issue_voucher'),
        type: DriveOSToastType.success,
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: loc.translate('checkout_title'),
          subtitle: 'S/ ${widget.quote.totalAmount.toStringAsFixed(2)}',
          showBackButton: true,
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(value: 'BOLETA', label: Text('BOLETA')),
                  ButtonSegment<String>(
                    value: 'FACTURA',
                    label: Text('FACTURA'),
                  ),
                ],
                selected: {_voucherType},
                onSelectionChanged: (sel) => setState(() {
                  _voucherType = sel.first;
                  _docType = _voucherType == 'FACTURA' ? 'RUC' : 'DNI';
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('checkout_doc_number_input'),
                controller: _docNumberController,
                keyboardType: TextInputType.number,
                decoration: authInputDecoration(
                  hintText: '$_docType Number',
                  prefixIcon: Icons.badge_outlined,
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('checkout_customer_name_input'),
                controller: _customerNameController,
                decoration: authInputDecoration(
                  hintText: loc.translate('full_name'),
                  prefixIcon: Icons.person_outline_rounded,
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _method,
                items: const [
                  DropdownMenuItem(value: 'CASH', child: Text('CASH')),
                  DropdownMenuItem(value: 'CARD', child: Text('CARD')),
                  DropdownMenuItem(value: 'YAPE', child: Text('YAPE')),
                  DropdownMenuItem(value: 'PLIN', child: Text('PLIN')),
                  DropdownMenuItem(value: 'TRANSFER', child: Text('TRANSFER')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _method = v);
                },
                decoration: const InputDecoration(labelText: 'Payment method'),
              ),
              const SizedBox(height: 24),
              DriveOSPrimaryPillButton(
                key: const Key('btn_confirm_checkout'),
                label: loc.translate('issue_voucher'),
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
