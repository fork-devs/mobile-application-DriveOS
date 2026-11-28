import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_orders_view_model.dart';

/// Dedicated form page for opening a new workshop work order.
class CreateWorkOrderPage extends StatefulWidget {
  /// ViewModel executing the open work order request.
  final WorkOrdersViewModel viewModel;

  /// Creates a [CreateWorkOrderPage].
  const CreateWorkOrderPage({
    super.key,
    required this.viewModel,
  });

  @override
  State<CreateWorkOrderPage> createState() => _CreateWorkOrderPageState();
}

class _CreateWorkOrderPageState extends State<CreateWorkOrderPage> {
  final _formKey = GlobalKey<FormState>();
  final _customerController = TextEditingController();
  final _vehicleController = TextEditingController();
  final _mechanicController = TextEditingController();
  final _diagnosisController = TextEditingController();

  @override
  void dispose() {
    _customerController.dispose();
    _vehicleController.dispose();
    _mechanicController.dispose();
    _diagnosisController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final mechanic = _mechanicController.text.trim();
    final ok = await widget.viewModel.openOrder(
      customerId: _customerController.text.trim(),
      vehicleId: _vehicleController.text.trim(),
      diagnosis: _diagnosisController.text.trim(),
      mechanicId: mechanic.isEmpty ? null : mechanic,
    );
    if (ok && mounted) {
      DriveOSToast.show(
        context,
        AppLocalizations.of(context).translate('create_work_order_cta'),
        type: DriveOSToastType.success,
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('create_work_order_title'),
              subtitle: vm.activeBranchName,
              showBackButton: true,
            ),
            body: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  TextFormField(
                    controller: _customerController,
                    decoration: const InputDecoration(labelText: 'Customer ID'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _vehicleController,
                    decoration: const InputDecoration(labelText: 'Vehicle ID'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _mechanicController,
                    decoration: const InputDecoration(
                      labelText: 'Mechanic ID (optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _diagnosisController,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Diagnosis'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  if (vm.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      vm.errorMessage!,
                      style: const TextStyle(
                        color: DriveOSColors.severityCrimson,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  DriveOSPrimaryPillButton(
                    label: loc.translate('create_work_order_cta'),
                    isLoading: vm.isLoading,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
