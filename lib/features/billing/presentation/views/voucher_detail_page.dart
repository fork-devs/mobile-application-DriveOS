import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/features/billing/domain/billing_domain.dart';
import 'package:mobile_application_driveos/features/billing/presentation/controllers/billing_view_model.dart';

/// Detail view for an issued [Voucher] showing fiscal metadata, recorded
/// payments, and remaining balance payment registration.
class VoucherDetailPage extends StatefulWidget {
  /// The voucher to display.
  final Voucher voucher;

  /// ViewModel used to record additional payments.
  final BillingViewModel viewModel;

  /// Creates a [VoucherDetailPage].
  const VoucherDetailPage({
    super.key,
    required this.voucher,
    required this.viewModel,
  });

  @override
  State<VoucherDetailPage> createState() => _VoucherDetailPageState();
}

class _VoucherDetailPageState extends State<VoucherDetailPage> {
  late Voucher _voucher = widget.voucher;

  Future<void> _showAddPaymentDialog() async {
    final amountController = TextEditingController(
      text: _voucher.balance > 0 ? _voucher.balance.toStringAsFixed(2) : '',
    );
    var method = 'CASH';
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(AppLocalizations.of(context).translate('record_payment')),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (S/)'),
                validator: (v) {
                  final parsed = double.tryParse(v ?? '');
                  return parsed == null || parsed <= 0 ? 'Invalid amount' : null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: method,
                items: const [
                  DropdownMenuItem(value: 'CASH', child: Text('CASH')),
                  DropdownMenuItem(value: 'CARD', child: Text('CARD')),
                  DropdownMenuItem(value: 'YAPE', child: Text('YAPE')),
                ],
                onChanged: (v) {
                  if (v != null) method = v;
                },
                decoration: const InputDecoration(labelText: 'Method'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(AppLocalizations.of(context).translate('cancel')),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final updated = await widget.viewModel.addVoucherPayment(
                voucherId: _voucher.id,
                amount: double.parse(amountController.text),
                method: method,
              );
              if (updated != null && mounted) {
                setState(() => _voucher = updated);
              }
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
            },
            child: Text(AppLocalizations.of(context).translate('save')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: _voucher.fiscalNumber ?? loc.translate('voucher_detail_title'),
          subtitle: '${_voucher.type} · ${_voucher.status}',
          showBackButton: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DriveOSColors.borderSlate),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _voucher.customerName,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: DriveOSColors.graphiteText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_voucher.customerDocumentType}: '
                    '${_voucher.customerDocumentNumber}',
                    style: TextStyle(
                      color: DriveOSColors.graphiteText.withValues(alpha: 0.68),
                    ),
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total'),
                      Text(
                        'S/ ${_voucher.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc.translate('balance_remaining')),
                      Text(
                        'S/ ${_voucher.balance.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: DriveOSColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_voucher.balance > 0) ...[
              const SizedBox(height: 18),
              DriveOSPrimaryPillButton(
                label: loc.translate('record_payment'),
                onPressed: _showAddPaymentDialog,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
