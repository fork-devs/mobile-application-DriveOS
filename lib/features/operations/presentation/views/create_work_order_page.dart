import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/network/api_client.dart';
import 'package:mobile_application_driveos/core/network/api_constants.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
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
  final _titleController = TextEditingController();
  final _concernController = TextEditingController();
  final _diagnosisController = TextEditingController();
  final _mileageController = TextEditingController();

  List<Customer> _customers = const [];
  List<Vehicle> _vehicles = const [];
  List<EmployeeRegistration> _mechanics = const [];
  Map<String, String> _mechanicNames = const {};
  String? _selectedCustomerId;
  String? _selectedVehicleId;
  String? _selectedMechanicId;
  bool _isCatalogLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCatalogs();
  }

  Future<void> _loadCatalogs() async {
    final hasCustomers = getIt.isRegistered<GetCustomers>();
    final hasVehicles = getIt.isRegistered<GetVehicles>();
    final hasEmployees = getIt.isRegistered<ManageEmployeeRegistrations>();
    if (!hasCustomers && !hasVehicles && !hasEmployees) return;

    setState(() => _isCatalogLoading = true);
    try {
      final branchId = widget.viewModel.activeBranchId;
      final customersFuture = hasCustomers
          ? getIt<GetCustomers>()().catchError((_) => <Customer>[])
          : Future.value(<Customer>[]);
      final vehiclesFuture = hasVehicles
          ? getIt<GetVehicles>()().catchError((_) => <Vehicle>[])
          : Future.value(<Vehicle>[]);
      final mechanicsFuture = hasEmployees
          ? getIt<ManageEmployeeRegistrations>()
              .list(
                branchId: branchId.isNotEmpty ? branchId : null,
                status: 'APPROVED',
              )
              .catchError((_) => <EmployeeRegistration>[])
          : Future.value(<EmployeeRegistration>[]);

      final results = await Future.wait([
        customersFuture,
        vehiclesFuture,
        mechanicsFuture,
      ]);
      if (!mounted) return;
      final customers = results[0] as List<Customer>;
      final vehicles = results[1] as List<Vehicle>;
      final allMechanics = results[2] as List<EmployeeRegistration>;
      final techs = allMechanics.where((m) {
        final role = m.role.toUpperCase();
        return role == 'TECHNICIAN' || role == 'MECANICO';
      }).toList();
      final mechanics = techs.isNotEmpty ? techs : allMechanics;
      final mechanicNames = await _resolveTechnicianNames(mechanics);
      if (!mounted) return;

      final firstCustomerId =
          customers.isNotEmpty ? customers.first.id : null;
      final matchingVehicles = firstCustomerId == null
          ? vehicles
          : vehicles.where((v) => v.customerId == firstCustomerId).toList();

      setState(() {
        _customers = customers;
        _vehicles = vehicles;
        _mechanics = mechanics;
        _mechanicNames = mechanicNames;
        _selectedCustomerId = firstCustomerId;
        _selectedVehicleId = matchingVehicles.isNotEmpty
            ? matchingVehicles.first.id
            : (vehicles.isNotEmpty ? vehicles.first.id : null);
        _isCatalogLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isCatalogLoading = false);
      }
    }
  }

  Future<Map<String, String>> _resolveTechnicianNames(
    List<EmployeeRegistration> mechanics,
  ) async {
    if (mechanics.isEmpty || !getIt.isRegistered<ApiClient>()) {
      return const {};
    }
    final client = getIt<ApiClient>();
    final resolved = <String, String>{};
    await Future.wait(
      mechanics.map((m) async {
        if (m.employeeId.isEmpty) return;
        try {
          final raw = await client.get(ApiConstants.employeeById(m.employeeId));
          if (raw is Map<String, dynamic>) {
            final first = raw['firstName']?.toString().trim() ?? '';
            final last = raw['lastName']?.toString().trim() ?? '';
            final full = '$first $last'.trim();
            if (full.isNotEmpty) {
              resolved[m.employeeId] = full;
            }
          }
        } catch (_) {
          // Keep speciality fallback if individual employee lookup fails.
        }
      }),
    );
    return resolved;
  }

  String _technicianLabel(EmployeeRegistration m) {
    final name = _mechanicNames[m.employeeId];
    if (name != null && name.isNotEmpty) {
      return m.specialityName.isNotEmpty
          ? '$name · ${m.specialityName}'
          : name;
    }
    return m.specialityName.isNotEmpty
        ? '${m.specialityName} (${m.role})'
        : m.role;
  }

  List<Vehicle> get _vehiclesForSelectedCustomer {
    if (_selectedCustomerId == null || _customers.isEmpty) return _vehicles;
    final filtered =
        _vehicles.where((v) => v.customerId == _selectedCustomerId).toList();
    return filtered.isNotEmpty ? filtered : _vehicles;
  }

  @override
  void dispose() {
    _customerController.dispose();
    _vehicleController.dispose();
    _titleController.dispose();
    _concernController.dispose();
    _diagnosisController.dispose();
    _mileageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final customerId = _customers.isNotEmpty
        ? (_selectedCustomerId ?? '')
        : _customerController.text.trim();
    final vehicleId = _vehicles.isNotEmpty
        ? (_selectedVehicleId ?? '')
        : _vehicleController.text.trim();
    final mechanic = _selectedMechanicId;
    final mileageRaw = _mileageController.text.trim();
    final mileageIn = mileageRaw.isEmpty ? null : int.tryParse(mileageRaw);

    final ok = await widget.viewModel.openOrder(
      customerId: customerId,
      vehicleId: vehicleId,
      title: _titleController.text.trim().isEmpty
          ? null
          : _titleController.text.trim(),
      customerConcern: _concernController.text.trim().isEmpty
          ? null
          : _concernController.text.trim(),
      diagnosis: _diagnosisController.text.trim(),
      mechanicId: mechanic,
      mileageIn: mileageIn,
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
        final scopedVehicles = _vehiclesForSelectedCustomer;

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
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                children: [
                  if (_isCatalogLoading)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  if (_customers.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCustomerId,
                      isExpanded: true,
                      decoration: authInputDecoration(
                        hintText: 'Select customer',
                        prefixIcon: Icons.person_outline_rounded,
                      ).copyWith(labelText: 'Customer'),
                      items: _customers
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                '${c.fullName} · ${c.docNumber}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedCustomerId = value;
                          final nextVehicles = _vehiclesForSelectedCustomer;
                          _selectedVehicleId = nextVehicles.isNotEmpty
                              ? nextVehicles.first.id
                              : null;
                        });
                      },
                    )
                  else
                    TextFormField(
                      controller: _customerController,
                      decoration: authInputDecoration(
                        hintText: 'Customer ID',
                        prefixIcon: Icons.person_outline_rounded,
                      ).copyWith(labelText: 'Customer ID'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  const SizedBox(height: 14),
                  if (scopedVehicles.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: scopedVehicles.any(
                        (v) => v.id == _selectedVehicleId,
                      )
                          ? _selectedVehicleId
                          : scopedVehicles.first.id,
                      isExpanded: true,
                      decoration: authInputDecoration(
                        hintText: 'Select vehicle',
                        prefixIcon: Icons.directions_car_outlined,
                      ).copyWith(labelText: 'Vehicle'),
                      items: scopedVehicles
                          .map(
                            (v) => DropdownMenuItem(
                              value: v.id,
                              child: Text(
                                '${v.plate} · ${v.brand} ${v.model}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setState(() => _selectedVehicleId = value);
                      },
                    )
                  else
                    TextFormField(
                      controller: _vehicleController,
                      decoration: authInputDecoration(
                        hintText: 'Vehicle ID',
                        prefixIcon: Icons.directions_car_outlined,
                      ).copyWith(labelText: 'Vehicle ID'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  const SizedBox(height: 14),
                  if (_mechanics.isNotEmpty)
                    DropdownButtonFormField<String?>(
                      initialValue: _selectedMechanicId,
                      isExpanded: true,
                      decoration: authInputDecoration(
                        hintText: 'Unassigned (Optional)',
                        prefixIcon: Icons.engineering_outlined,
                      ).copyWith(labelText: 'Lead Technician (Optional)'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Unassigned'),
                        ),
                        ..._mechanics.map(
                          (m) => DropdownMenuItem<String?>(
                            value: m.employeeId,
                            child: Text(
                              _technicianLabel(m),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedMechanicId = value);
                      },
                    )
                  else if (!_isCatalogLoading)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.engineering_outlined,
                            size: 18,
                            color: Color(0xFF64748B),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'No approved technicians in this branch yet. You can assign one later on each task.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _titleController,
                    decoration: authInputDecoration(
                      hintText: 'e.g. Front suspension inspection',
                      prefixIcon: Icons.title_rounded,
                    ).copyWith(labelText: 'Title'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _concernController,
                    maxLines: 2,
                    decoration: authInputDecoration(
                      hintText: 'Reason reported by customer (Optional)',
                      prefixIcon: Icons.chat_bubble_outline_rounded,
                    ).copyWith(labelText: 'Customer Concern (Optional)'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _diagnosisController,
                    maxLines: 3,
                    decoration: authInputDecoration(
                      hintText: 'Describe initial vehicle issue or DTC',
                      prefixIcon: Icons.assignment_outlined,
                    ).copyWith(labelText: 'Diagnosis'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _mileageController,
                    keyboardType: TextInputType.number,
                    decoration: authInputDecoration(
                      hintText: 'e.g. 45200 (Optional)',
                      prefixIcon: Icons.speed_rounded,
                    ).copyWith(labelText: 'Mileage In (km, Optional)'),
                    validator: (v) {
                      final trimmed = v?.trim() ?? '';
                      if (trimmed.isEmpty) return null;
                      return int.tryParse(trimmed) == null ? 'Invalid' : null;
                    },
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
                  if (vm.isLoading)
                    SizedBox(
                      height: 48,
                      child: Center(
                        child: DriveOSInlineProgress(
                          label: loc.translate('create_work_order_cta'),
                        ),
                      ),
                    )
                  else
                    DriveOSLiquidButton(
                      label: loc.translate('create_work_order_cta'),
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
      },
    );
  }
}
