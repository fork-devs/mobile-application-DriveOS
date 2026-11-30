import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';

/// Searchable workshop directory for customers and vehicles.
class CustomerDirectoryPage extends StatefulWidget {
  /// Optional injected [GetCustomers] use case for testing.
  final GetCustomers? getCustomers;

  /// Optional injected [CreateCustomer] use case for testing.
  final CreateCustomer? createCustomer;

  /// Optional injected [ManageCustomer] use case for testing.
  final ManageCustomer? manageCustomer;

  /// Optional injected [GetVehicles] use case for testing.
  final GetVehicles? getVehicles;

  /// Optional injected [CreateVehicle] use case for testing.
  final CreateVehicle? createVehicle;

  /// Optional injected [ManageVehicle] use case for testing.
  final ManageVehicle? manageVehicle;

  /// Optional injected [ManageCustomerRegistrations] use case for testing.
  final ManageCustomerRegistrations? manageRegistrations;

  /// Optional injected [SessionStorage] for branch-scoped filtering.
  final SessionStorage? sessionStorage;

  /// Creates a [CustomerDirectoryPage].
  const CustomerDirectoryPage({
    super.key,
    this.getCustomers,
    this.createCustomer,
    this.manageCustomer,
    this.getVehicles,
    this.createVehicle,
    this.manageVehicle,
    this.manageRegistrations,
    this.sessionStorage,
  });

  @override
  State<CustomerDirectoryPage> createState() => _CustomerDirectoryPageState();
}

enum _DirectoryTab { customers, vehicles }

class _CustomerDirectoryPageState extends State<CustomerDirectoryPage> {
  late final GetCustomers _getCustomers;
  late final CreateCustomer _createCustomer;
  late final ManageCustomer? _manageCustomer;
  late final GetVehicles? _getVehicles;
  late final CreateVehicle? _createVehicle;
  late final ManageVehicle? _manageVehicle;
  late final ManageCustomerRegistrations? _manageRegistrations;
  late final SessionStorage? _sessionStorage;

  final _searchController = TextEditingController();

  _DirectoryTab _activeTab = _DirectoryTab.customers;
  bool _isLoading = true;
  String? _errorMessage;
  List<Customer> _customers = const [];
  List<Vehicle> _vehicles = const [];
  Set<String> _branchCustomerIds = const {};
  bool _filterByActiveBranch = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _getCustomers = widget.getCustomers ?? getIt<GetCustomers>();
    _createCustomer = widget.createCustomer ?? getIt<CreateCustomer>();
    _manageCustomer =
        widget.manageCustomer ??
        (getIt.isRegistered<ManageCustomer>() ? getIt<ManageCustomer>() : null);
    _getVehicles =
        widget.getVehicles ??
        (getIt.isRegistered<GetVehicles>() ? getIt<GetVehicles>() : null);
    _createVehicle =
        widget.createVehicle ??
        (getIt.isRegistered<CreateVehicle>() ? getIt<CreateVehicle>() : null);
    _manageVehicle =
        widget.manageVehicle ??
        (getIt.isRegistered<ManageVehicle>() ? getIt<ManageVehicle>() : null);
    _manageRegistrations =
        widget.manageRegistrations ??
        (getIt.isRegistered<ManageCustomerRegistrations>()
            ? getIt<ManageCustomerRegistrations>()
            : null);
    _sessionStorage =
        widget.sessionStorage ??
        (getIt.isRegistered<SessionStorage>() ? getIt<SessionStorage>() : null);
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _activeBranchId => _sessionStorage?.activeBranchId ?? '';

  String get _activeBranchName => _sessionStorage?.activeBranchName ?? '';

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final branchId = _activeBranchId;
      final customersFuture = _getCustomers();
      final vehiclesFuture = _getVehicles != null
          ? _getVehicles().catchError((_) => <Vehicle>[])
          : Future.value(<Vehicle>[]);
      final registrationsFuture =
          _manageRegistrations != null && branchId.isNotEmpty
          ? _manageRegistrations
                .list(branchId: branchId)
                .catchError((_) => <CustomerRegistration>[])
          : Future.value(<CustomerRegistration>[]);

      final results = await Future.wait([
        customersFuture,
        vehiclesFuture,
        registrationsFuture,
      ]);

      final customers = results[0] as List<Customer>;
      final vehicles = results[1] as List<Vehicle>;
      final registrations = results[2] as List<CustomerRegistration>;

      if (mounted) {
        setState(() {
          _customers = customers;
          _vehicles = vehicles;
          _branchCustomerIds = registrations
              .map((r) => r.customerId)
              .where((id) => id.isNotEmpty)
              .toSet();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  List<Customer> get _filteredCustomers {
    final q = _query.trim().toLowerCase();
    return _customers.where((c) {
      if (_filterByActiveBranch &&
          _branchCustomerIds.isNotEmpty &&
          !_branchCustomerIds.contains(c.id)) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.fullName.toLowerCase().contains(q) ||
          c.docNumber.toLowerCase().contains(q) ||
          c.email.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q);
    }).toList();
  }

  List<Vehicle> get _filteredVehicles {
    final q = _query.trim().toLowerCase();
    return _vehicles.where((v) {
      if (_filterByActiveBranch &&
          _branchCustomerIds.isNotEmpty &&
          !_branchCustomerIds.contains(v.customerId)) {
        return false;
      }
      if (q.isEmpty) return true;
      return v.plate.toLowerCase().contains(q) ||
          v.brand.toLowerCase().contains(q) ||
          v.model.toLowerCase().contains(q) ||
          v.vin.toLowerCase().contains(q) ||
          (v.customerName ?? '').toLowerCase().contains(q);
    }).toList();
  }

  int _vehicleCountForCustomer(String customerId) =>
      _vehicles.where((v) => v.customerId == customerId).length;

  Customer? _customerForVehicle(Vehicle vehicle) {
    for (final c in _customers) {
      if (c.id == vehicle.customerId) return c;
    }
    return null;
  }

  Future<void> _openCreateCustomerSheet() async {
    final loc = AppLocalizations.of(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CustomerFormSheet(
        title: loc.translate('add_customer'),
        saveLabel: loc.translate('save'),
        cancelLabel: loc.translate('cancel'),
        onSubmit: ({
          required fullName,
          required email,
          required phone,
          required docType,
          required docNumber,
        }) async {
          await _createCustomer(
            fullName: fullName,
            email: email,
            phone: phone,
            docType: docType,
            docNumber: docNumber,
          );
        },
      ),
    );

    if (saved == true && mounted) {
      await _loadData();
      if (mounted) {
        DriveOSToast.show(
          context,
          loc.translate('add_customer'),
          type: DriveOSToastType.success,
        );
      }
    }
  }

  Future<void> _openEditCustomerSheet(Customer customer) async {
    final manage = _manageCustomer;
    if (manage == null) return;
    final loc = AppLocalizations.of(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CustomerFormSheet(
        title: 'Edit Customer',
        saveLabel: loc.translate('save'),
        cancelLabel: loc.translate('cancel'),
        initialCustomer: customer,
        onSubmit: ({
          required fullName,
          required email,
          required phone,
          required docType,
          required docNumber,
        }) async {
          await manage.update(
            customerId: customer.id,
            fullName: fullName,
            email: email,
            phone: phone,
          );
        },
      ),
    );

    if (saved == true && mounted) {
      await _loadData();
      if (mounted) {
        DriveOSToast.show(
          context,
          'Customer updated.',
          type: DriveOSToastType.success,
        );
      }
    }
  }

  Future<void> _openCreateVehicleSheet({String? preselectedCustomerId}) async {
    final createVehicle = _createVehicle;
    if (createVehicle == null) return;
    if (_customers.isEmpty) {
      DriveOSToast.show(
        context,
        'Register a customer first before adding a vehicle.',
        type: DriveOSToastType.error,
      );
      return;
    }

    final loc = AppLocalizations.of(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _VehicleFormSheet(
        title: 'Add Vehicle',
        saveLabel: loc.translate('save'),
        cancelLabel: loc.translate('cancel'),
        customers: _customers,
        initialCustomerId: preselectedCustomerId ?? _customers.first.id,
        onSubmit: ({
          required customerId,
          required plate,
          required brand,
          required model,
          required year,
          required vin,
        }) async {
          await createVehicle(
            customerId: customerId,
            plate: plate,
            brand: brand,
            model: model,
            year: year,
            vin: vin,
          );
        },
      ),
    );

    if (saved == true && mounted) {
      await _loadData();
      if (mounted) {
        DriveOSToast.show(
          context,
          'Vehicle registered.',
          type: DriveOSToastType.success,
        );
      }
    }
  }

  Future<void> _openEditVehicleSheet(Vehicle vehicle) async {
    final manage = _manageVehicle;
    if (manage == null) return;
    final loc = AppLocalizations.of(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _VehicleFormSheet(
        title: 'Edit Vehicle',
        saveLabel: loc.translate('save'),
        cancelLabel: loc.translate('cancel'),
        customers: _customers,
        initialCustomerId: vehicle.customerId,
        initialVehicle: vehicle,
        onSubmit: ({
          required customerId,
          required plate,
          required brand,
          required model,
          required year,
          required vin,
        }) async {
          await manage.update(
            vehicleId: vehicle.id,
            brand: brand,
            model: model,
            year: year,
            vin: vin,
          );
        },
      ),
    );

    if (saved == true && mounted) {
      await _loadData();
      if (mounted) {
        DriveOSToast.show(
          context,
          'Vehicle updated.',
          type: DriveOSToastType.success,
        );
      }
    }
  }

  Future<void> _openCustomerDetail(Customer customer) async {
    final customerVehicles = _vehicles
        .where((v) => v.customerId == customer.id)
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _CustomerDetailSheet(
        customer: customer,
        vehicles: customerVehicles,
        canManage: _manageCustomer != null,
        canAddVehicle: _createVehicle != null,
        onEdit: () {
          Navigator.of(sheetCtx).pop();
          _openEditCustomerSheet(customer);
        },
        onValidate: () async {
          final manage = _manageCustomer;
          if (manage == null) return;
          try {
            await manage.validate(customer.id);
            if (!sheetCtx.mounted) return;
            Navigator.of(sheetCtx).pop();
            await _loadData();
            if (mounted) {
              DriveOSToast.show(
                context,
                'Identity validation triggered.',
                type: DriveOSToastType.success,
              );
            }
          } catch (e) {
            if (!mounted) return;
            DriveOSToast.show(
              context,
              e.toString().replaceFirst('Exception: ', ''),
              type: DriveOSToastType.error,
            );
          }
        },
        onAddVehicle: () {
          Navigator.of(sheetCtx).pop();
          _openCreateVehicleSheet(preselectedCustomerId: customer.id);
        },
        onVehicleTap: (vehicle) {
          Navigator.of(sheetCtx).pop();
          _openVehicleDetail(vehicle);
        },
      ),
    );
  }

  Future<void> _openVehicleDetail(Vehicle vehicle) async {
    final owner = _customerForVehicle(vehicle);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _VehicleDetailSheet(
        vehicle: vehicle,
        owner: owner,
        canManage: _manageVehicle != null,
        onEdit: () {
          Navigator.of(sheetCtx).pop();
          _openEditVehicleSheet(vehicle);
        },
        onValidate: () async {
          final manage = _manageVehicle;
          if (manage == null) return;
          try {
            await manage.validate(vehicle.id);
            if (!sheetCtx.mounted) return;
            Navigator.of(sheetCtx).pop();
            await _loadData();
            if (mounted) {
              DriveOSToast.show(
                context,
                'Vehicle validation triggered.',
                type: DriveOSToastType.success,
              );
            }
          } catch (e) {
            if (!mounted) return;
            DriveOSToast.show(
              context,
              e.toString().replaceFirst('Exception: ', ''),
              type: DriveOSToastType.error,
            );
          }
        },
        onDelete: () async {
          final manage = _manageVehicle;
          if (manage == null) return;
          final confirmed = await _confirmDelete(
            title: 'Delete vehicle?',
            message:
                '${vehicle.plate} (${vehicle.brand} ${vehicle.model}) will be removed.',
          );
          if (confirmed != true) return;
          try {
            await manage.delete(vehicle.id);
            if (!sheetCtx.mounted) return;
            Navigator.of(sheetCtx).pop();
            await _loadData();
            if (mounted) {
              DriveOSToast.show(
                context,
                'Vehicle deleted.',
                type: DriveOSToastType.success,
              );
            }
          } catch (e) {
            if (!mounted) return;
            DriveOSToast.show(
              context,
              e.toString().replaceFirst('Exception: ', ''),
              type: DriveOSToastType.error,
            );
          }
        },
      ),
    );
  }

  Future<bool?> _confirmDelete({
    required String title,
    required String message,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: DriveOSColors.graphiteText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: DriveOSColors.severityCrimson,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final filteredCustomers = _filteredCustomers;
    final filteredVehicles = _filteredVehicles;
    final showVehiclesTab = _getVehicles != null;
    final showBranchFilter =
        _activeBranchId.isNotEmpty && _branchCustomerIds.isNotEmpty;

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      floatingActionButton: _activeTab == _DirectoryTab.customers
          ? FloatingActionButton.extended(
              backgroundColor: DriveOSColors.primaryBlue,
              foregroundColor: Colors.white,
              onPressed: _openCreateCustomerSheet,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(loc.translate('add_customer')),
            )
          : (_createVehicle != null
                ? FloatingActionButton.extended(
                    backgroundColor: DriveOSColors.primaryBlue,
                    foregroundColor: Colors.white,
                    onPressed: () => _openCreateVehicleSheet(),
                    icon: const Icon(Icons.directions_car_filled_outlined),
                    label: const Text('Add vehicle'),
                  )
                : null),
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: loc.translate('customer_directory_title'),
          subtitle: _activeBranchName.isNotEmpty
              ? _activeBranchName
              : loc.translate('customer_directory_subtitle'),
          showBackButton: true,
        ),
        body: Column(
          children: [
            if (showVehiclesTab)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: DriveOSColors.borderSlate),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TabPill(
                          label: 'Customers (${filteredCustomers.length})',
                          icon: Icons.people_outline_rounded,
                          selected: _activeTab == _DirectoryTab.customers,
                          onTap: () => setState(
                            () => _activeTab = _DirectoryTab.customers,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _TabPill(
                          label: 'Vehicles (${filteredVehicles.length})',
                          icon: Icons.directions_car_outlined,
                          selected: _activeTab == _DirectoryTab.vehicles,
                          onTap: () => setState(
                            () => _activeTab = _DirectoryTab.vehicles,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _query = val),
                decoration:
                    authInputDecoration(
                      hintText: _activeTab == _DirectoryTab.customers
                          ? loc.translate('search_customers')
                          : 'Search by plate, brand, model, or owner',
                      prefixIcon: Icons.search_rounded,
                    ).copyWith(
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
              ),
            ),
            if (showBranchFilter)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    FilterChip(
                      selected: !_filterByActiveBranch,
                      label: const Text('All workshop'),
                      onSelected: (_) =>
                          setState(() => _filterByActiveBranch = false),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      selected: _filterByActiveBranch,
                      label: Text(
                        _activeBranchName.isNotEmpty
                            ? _activeBranchName
                            : 'Active branch',
                      ),
                      onSelected: (_) =>
                          setState(() => _filterByActiveBranch = true),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          DriveOSSkeletonBox(height: 92),
                          SizedBox(height: 12),
                          DriveOSSkeletonBox(height: 92),
                        ],
                      ),
                    )
                  : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: DriveOSColors.severityCrimson,
                          ),
                        ),
                      ),
                    )
                  : _activeTab == _DirectoryTab.customers
                  ? _buildCustomersList(loc, filteredCustomers)
                  : _buildVehiclesList(filteredVehicles),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomersList(
    AppLocalizations loc,
    List<Customer> filtered,
  ) {
    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DriveOSEmptyStateIcon(
              icon: Icons.people_outline_rounded,
              color: DriveOSColors.primaryBlue,
            ),
            const SizedBox(height: 12),
            Text(
              loc.translate('no_customers'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: DriveOSColors.graphiteText,
              ),
            ),
          ],
        ),
      );
    }

    return DriveOSPullToRefresh(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final customer = filtered[index];
          final vehicleCount = _vehicleCountForCustomer(customer.id);
          return _CustomerCard(
            customer: customer,
            vehicleCount: vehicleCount,
            onTap: () => _openCustomerDetail(customer),
          );
        },
      ),
    );
  }

  Widget _buildVehiclesList(List<Vehicle> filtered) {
    if (filtered.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DriveOSEmptyStateIcon(
              icon: Icons.directions_car_outlined,
              color: DriveOSColors.primaryBlue,
            ),
            SizedBox(height: 12),
            Text(
              'No vehicles found',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: DriveOSColors.graphiteText,
              ),
            ),
          ],
        ),
      );
    }

    return DriveOSPullToRefresh(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final vehicle = filtered[index];
          final owner = _customerForVehicle(vehicle);
          return _VehicleCard(
            vehicle: vehicle,
            ownerName: owner?.fullName ?? vehicle.customerName,
            onTap: () => _openVehicleDetail(vehicle),
          );
        },
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? DriveOSColors.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : const Color(0xFF64748B),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.vehicleCount,
    required this.onTap,
  });

  final Customer customer;
  final int vehicleCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initials = customer.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return DriveOSTactileCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: DriveOSColors.primaryBlue.withAlpha(24),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: DriveOSColors.primaryBlue,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        customer.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusChip(status: customer.validationStatus),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _MetaItem(
                      icon: Icons.badge_outlined,
                      text: '${customer.docType}: ${customer.docNumber}',
                    ),
                    if (customer.phone.isNotEmpty)
                      _MetaItem(
                        icon: Icons.phone_outlined,
                        text: customer.phone,
                      ),
                  ],
                ),
                if (customer.email.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _MetaItem(icon: Icons.email_outlined, text: customer.email),
                ],
                if (vehicleCount > 0) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: DriveOSColors.warmNeutral,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$vehicleCount ${vehicleCount == 1 ? 'vehicle' : 'vehicles'}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.ownerName,
    required this.onTap,
  });

  final Vehicle vehicle;
  final String? ownerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DriveOSTactileCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: vehicle.imageUrl != null && vehicle.imageUrl!.isNotEmpty
                ? Image.network(
                    vehicle.imageUrl!,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _vehiclePlaceholder(),
                  )
                : _vehiclePlaceholder(),
          ),
          const SizedBox(width: 12),
          Expanded(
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
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        vehicle.plate,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _StatusChip(status: vehicle.validationStatus),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${vehicle.brand} ${vehicle.model} · ${vehicle.year}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
                const SizedBox(height: 4),
                if (ownerName != null && ownerName!.isNotEmpty)
                  _MetaItem(icon: Icons.person_outline_rounded, text: ownerName!),
                if (vehicle.vin.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  _MetaItem(icon: Icons.qr_code_2_rounded, text: vehicle.vin),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _vehiclePlaceholder() {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DriveOSColors.primaryBlue.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(
        Icons.directions_car_rounded,
        color: DriveOSColors.primaryBlue,
        size: 24,
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: const Color(0xFF64748B)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF475569),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    final color = switch (upper) {
      'VALIDATED' || 'ACTIVE' || 'VERIFIED' => DriveOSColors.preventiveGreen,
      'REJECTED' || 'OBSERVED' || 'INACTIVE' => DriveOSColors.severityCrimson,
      _ => const Color(0xFFD97706),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        upper,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _CustomerDetailSheet extends StatelessWidget {
  const _CustomerDetailSheet({
    required this.customer,
    required this.vehicles,
    required this.canManage,
    required this.canAddVehicle,
    required this.onEdit,
    required this.onValidate,
    required this.onAddVehicle,
    required this.onVehicleTap,
  });

  final Customer customer;
  final List<Vehicle> vehicles;
  final bool canManage;
  final bool canAddVehicle;
  final VoidCallback onEdit;
  final VoidCallback onValidate;
  final VoidCallback onAddVehicle;
  final ValueChanged<Vehicle> onVehicleTap;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd MMM yyyy');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      customer.fullName,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ),
                  _StatusChip(status: customer.validationStatus),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  _StatusChip(status: customer.status),
                  if (customer.createdAt != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      'Since ${dateFmt.format(customer.createdAt!.toLocal())}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              _DetailInfoTile(
                icon: Icons.badge_outlined,
                label: customer.docType,
                value: customer.docNumber,
              ),
              if (customer.phone.isNotEmpty)
                _DetailInfoTile(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: customer.phone,
                ),
              if (customer.email.isNotEmpty)
                _DetailInfoTile(
                  icon: Icons.email_outlined,
                  label: 'Email',
                  value: customer.email,
                ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'VEHICLES (${vehicles.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  if (canAddVehicle)
                    TextButton.icon(
                      onPressed: onAddVehicle,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add vehicle'),
                    ),
                ],
              ),
              if (vehicles.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: DriveOSColors.warmNeutral,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'No vehicles registered for this customer yet.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  ),
                )
              else
                ...vehicles.map(
                  (v) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: DriveOSColors.warmNeutral,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      onTap: () => onVehicleTap(v),
                      leading: const Icon(
                        Icons.directions_car_rounded,
                        color: DriveOSColors.primaryBlue,
                      ),
                      title: Text(
                        '${v.plate} · ${v.brand} ${v.model}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text('${v.year} · VIN: ${v.vin}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
                ),
              if (canManage) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                    ),
                    if (customer.validationStatus.toUpperCase() != 'VALIDATED')
                      FilledButton.icon(
                        onPressed: onValidate,
                        icon: const Icon(
                          Icons.verified_user_outlined,
                          size: 16,
                        ),
                        label: const Text('Revalidate ID'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VehicleDetailSheet extends StatelessWidget {
  const _VehicleDetailSheet({
    required this.vehicle,
    required this.owner,
    required this.canManage,
    required this.onEdit,
    required this.onValidate,
    required this.onDelete,
  });

  final Vehicle vehicle;
  final Customer? owner;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onValidate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      vehicle.plate,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Spacer(),
                  _StatusChip(status: vehicle.validationStatus),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${vehicle.brand} ${vehicle.model} (${vehicle.year})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              const SizedBox(height: 12),
              if (vehicle.imageUrl != null && vehicle.imageUrl!.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    vehicle.imageUrl!,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _DetailInfoTile(
                icon: Icons.qr_code_2_rounded,
                label: 'VIN',
                value: vehicle.vin,
              ),
              if (owner != null ||
                  (vehicle.customerName?.isNotEmpty ?? false))
                _DetailInfoTile(
                  icon: Icons.person_outline_rounded,
                  label: 'Owner',
                  value: owner?.fullName ?? vehicle.customerName ?? '',
                ),
              if ((owner?.phone ?? vehicle.customerPhone)?.isNotEmpty ?? false)
                _DetailInfoTile(
                  icon: Icons.phone_outlined,
                  label: 'Owner Phone',
                  value: owner?.phone ?? vehicle.customerPhone ?? '',
                ),
              if (canManage) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                    ),
                    if (vehicle.validationStatus.toUpperCase() != 'VALIDATED')
                      FilledButton.icon(
                        onPressed: onValidate,
                        icon: const Icon(Icons.verified_outlined, size: 16),
                        label: const Text('Validate'),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DriveOSColors.severityCrimson,
                      ),
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailInfoTile extends StatelessWidget {
  const _DetailInfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 17, color: const Color(0xFF64748B)),
          const SizedBox(width: 10),
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: DriveOSColors.graphiteText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerFormSheet extends StatefulWidget {
  const _CustomerFormSheet({
    required this.title,
    required this.saveLabel,
    required this.cancelLabel,
    required this.onSubmit,
    this.initialCustomer,
  });

  final String title;
  final String saveLabel;
  final String cancelLabel;
  final Customer? initialCustomer;
  final Future<void> Function({
    required String fullName,
    required String email,
    required String phone,
    required String docType,
    required String docNumber,
  })
  onSubmit;

  @override
  State<_CustomerFormSheet> createState() => _CustomerFormSheetState();
}

class _CustomerFormSheetState extends State<_CustomerFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _docNumCtrl;
  late String _docType;
  bool _isSaving = false;

  bool get _isEdit => widget.initialCustomer != null;

  @override
  void initState() {
    super.initState();
    final c = widget.initialCustomer;
    _nameCtrl = TextEditingController(text: c?.fullName ?? '');
    _emailCtrl = TextEditingController(text: c?.email ?? '');
    _phoneCtrl = TextEditingController(text: c?.phone ?? '');
    _docNumCtrl = TextEditingController(text: c?.docNumber ?? '');
    _docType = c?.docType ?? 'DNI';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _docNumCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      await widget.onSubmit(
        fullName: _nameCtrl.text,
        email: _emailCtrl.text,
        phone: _phoneCtrl.text,
        docType: _docType,
        docNumber: _docNumCtrl.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        DriveOSToast.show(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          type: DriveOSToastType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: authInputDecoration(
                  hintText: 'Full Name',
                  prefixIcon: Icons.person_outline_rounded,
                ).copyWith(labelText: 'Full Name'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: authInputDecoration(
                  hintText: 'Email',
                  prefixIcon: Icons.email_outlined,
                ).copyWith(labelText: 'Email'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: authInputDecoration(
                  hintText: 'Phone',
                  prefixIcon: Icons.phone_outlined,
                ).copyWith(labelText: 'Phone'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              if (!_isEdit) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _docType,
                  decoration: authInputDecoration(
                    hintText: 'Document Type',
                    prefixIcon: Icons.badge_outlined,
                  ).copyWith(labelText: 'Document Type'),
                  items: const [
                    DropdownMenuItem(value: 'DNI', child: Text('DNI')),
                    DropdownMenuItem(value: 'RUC', child: Text('RUC')),
                    DropdownMenuItem(value: 'CE', child: Text('CE')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _docType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _docNumCtrl,
                  decoration: authInputDecoration(
                    hintText: 'Document Number',
                    prefixIcon: Icons.numbers_rounded,
                  ).copyWith(labelText: 'Document Number'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: Text(widget.cancelLabel),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _isSaving ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(widget.saveLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VehicleFormSheet extends StatefulWidget {
  const _VehicleFormSheet({
    required this.title,
    required this.saveLabel,
    required this.cancelLabel,
    required this.customers,
    required this.initialCustomerId,
    required this.onSubmit,
    this.initialVehicle,
  });

  final String title;
  final String saveLabel;
  final String cancelLabel;
  final List<Customer> customers;
  final String initialCustomerId;
  final Vehicle? initialVehicle;
  final Future<void> Function({
    required String customerId,
    required String plate,
    required String brand,
    required String model,
    required int year,
    required String vin,
  })
  onSubmit;

  @override
  State<_VehicleFormSheet> createState() => _VehicleFormSheetState();
}

class _VehicleFormSheetState extends State<_VehicleFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _customerId;
  late final TextEditingController _plateCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _vinCtrl;
  bool _isSaving = false;

  bool get _isEdit => widget.initialVehicle != null;

  @override
  void initState() {
    super.initState();
    final v = widget.initialVehicle;
    _customerId = widget.initialCustomerId;
    _plateCtrl = TextEditingController(text: v?.plate ?? '');
    _brandCtrl = TextEditingController(text: v?.brand ?? '');
    _modelCtrl = TextEditingController(text: v?.model ?? '');
    _yearCtrl = TextEditingController(
      text: v != null ? v.year.toString() : '${DateTime.now().year}',
    );
    _vinCtrl = TextEditingController(text: v?.vin ?? '');
  }

  @override
  void dispose() {
    _plateCtrl.dispose();
    _brandCtrl.dispose();
    _modelCtrl.dispose();
    _yearCtrl.dispose();
    _vinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      await widget.onSubmit(
        customerId: _customerId,
        plate: _plateCtrl.text,
        brand: _brandCtrl.text,
        model: _modelCtrl.text,
        year: int.parse(_yearCtrl.text.trim()),
        vin: _vinCtrl.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        DriveOSToast.show(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          type: DriveOSToastType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              const SizedBox(height: 14),
              if (!_isEdit && widget.customers.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: widget.customers.any((c) => c.id == _customerId)
                      ? _customerId
                      : widget.customers.first.id,
                  isExpanded: true,
                  decoration: authInputDecoration(
                    hintText: 'Select customer',
                    prefixIcon: Icons.person_outline_rounded,
                  ).copyWith(labelText: 'Customer'),
                  items: widget.customers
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
                  onChanged: (v) {
                    if (v != null) setState(() => _customerId = v);
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _plateCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: authInputDecoration(
                    hintText: 'e.g. ABC-123',
                    prefixIcon: Icons.directions_car_outlined,
                  ).copyWith(labelText: 'Plate'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _brandCtrl,
                decoration: authInputDecoration(
                  hintText: 'e.g. Toyota',
                  prefixIcon: Icons.branding_watermark_outlined,
                ).copyWith(labelText: 'Brand'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _modelCtrl,
                      decoration: authInputDecoration(
                        hintText: 'e.g. Corolla',
                        prefixIcon: Icons.car_repair_outlined,
                      ).copyWith(labelText: 'Model'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _yearCtrl,
                      keyboardType: TextInputType.number,
                      decoration: authInputDecoration(
                        hintText: '2022',
                        prefixIcon: Icons.calendar_today_outlined,
                      ).copyWith(labelText: 'Year'),
                      validator: (v) {
                        final parsed = int.tryParse(v?.trim() ?? '');
                        if (parsed == null || parsed < 1950 || parsed > 2100) {
                          return 'Invalid';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _vinCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: authInputDecoration(
                  hintText: 'VIN',
                  prefixIcon: Icons.qr_code_2_rounded,
                ).copyWith(labelText: 'VIN'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: Text(widget.cancelLabel),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _isSaving ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(widget.saveLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
