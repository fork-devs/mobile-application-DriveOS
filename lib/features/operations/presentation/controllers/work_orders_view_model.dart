import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event_bus.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

/// Presentation ViewModel managing the workshop work orders list and filter
/// tabs.
class WorkOrdersViewModel extends ChangeNotifier {
  final ManageWorkOrders _manageWorkOrders;

  /// Optional fleet vehicles use case to resolve plates and models.
  final GetVehicles? getVehicles;

  /// Optional fleet customers use case to resolve owner names and phones.
  final GetCustomers? getCustomers;
  final SessionStorage _sessionStorage;
  final DomainEventBus? _eventBus;
  StreamSubscription<ActiveBranchChangedEvent>? _branchSubscription;

  /// Creates a [WorkOrdersViewModel].
  WorkOrdersViewModel({
    required this._manageWorkOrders,
    this.getVehicles,
    this.getCustomers,
    required this._sessionStorage,
    this._eventBus,
  }) {
    _branchSubscription =
        _eventBus?.on<ActiveBranchChangedEvent>().listen((_) => loadOrders());
  }

  /// Whether orders are currently loading.
  bool isLoading = false;

  /// Latest error message, if any.
  String? errorMessage;

  /// Active status filter (`null` means all statuses).
  String? statusFilter;

  /// Loaded work orders matching the current filter.
  List<WorkOrder> orders = const [];

  /// Fleet vehicles indexed by ID for card display.
  Map<String, Vehicle> vehiclesById = const {};

  /// Fleet customers indexed by ID for card display.
  Map<String, Customer> customersById = const {};

  /// Returns vehicle brand and model for [order], or empty string if unknown.
  String vehicleTitleFor(WorkOrder order) {
    final v = order.vehicleId != null ? vehiclesById[order.vehicleId!] : null;
    if (v == null) return '';
    return '${v.brand} ${v.model}'.trim();
  }

  /// Returns vehicle plate for [order], or empty string if unknown.
  String vehiclePlateFor(WorkOrder order) {
    final v = order.vehicleId != null ? vehiclesById[order.vehicleId!] : null;
    return v?.plate ?? '';
  }

  /// Returns customer name and optional phone for [order].
  String customerLabelFor(WorkOrder order) {
    final c =
        order.customerId != null ? customersById[order.customerId!] : null;
    final v = order.vehicleId != null ? vehiclesById[order.vehicleId!] : null;
    final name = c?.fullName ?? v?.customerName ?? '';
    final phone = c?.phone ?? v?.customerPhone ?? '';
    if (name.isEmpty) return '';
    return phone.isNotEmpty ? '$name · $phone' : name;
  }

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage.activeBranchId ?? '';

  /// Active branch display name from [SessionStorage].
  String get activeBranchName =>
      _sessionStorage.activeBranchName ?? 'DriveOS Branch';

  /// Loads initial orders.
  Future<void> init() => loadOrders();

  /// Returns loaded work orders matching [status] (`null` returns all orders).
  List<WorkOrder> ordersForStatus(String? status) {
    if (status == null || status.isEmpty) return orders;
    final target = status.toUpperCase();
    return orders.where((o) => o.status.toUpperCase() == target).toList();
  }

  /// Updates [statusFilter] locally for the active Kanban tab.
  Future<void> setFilter(String? status) async {
    if (statusFilter == status) return;
    statusFilter = status;
    notifyListeners();
  }

  /// Fetches work orders from [ManageWorkOrders].
  Future<void> loadOrders() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final ordersFuture = _manageWorkOrders.list(
        branchId: activeBranchId.isEmpty ? null : activeBranchId,
      );
      final vehiclesFuture = () async {
        if (getVehicles == null) return <Vehicle>[];
        try {
          return await getVehicles!();
        } catch (_) {
          return <Vehicle>[];
        }
      }();
      final customersFuture = () async {
        if (getCustomers == null) return <Customer>[];
        try {
          return await getCustomers!();
        } catch (_) {
          return <Customer>[];
        }
      }();

      final results = await Future.wait([
        ordersFuture,
        vehiclesFuture,
        customersFuture,
      ]);
      orders = results[0] as List<WorkOrder>;
      final loadedVehicles = results[1] as List<Vehicle>;
      final loadedCustomers = results[2] as List<Customer>;
      vehiclesById = {for (final v in loadedVehicles) v.id: v};
      customersById = {for (final c in loadedCustomers) c.id: c};
      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  /// Opens a new work order and prepends it to [orders].
  Future<bool> openOrder({
    required String customerId,
    required String vehicleId,
    String? title,
    String? customerConcern,
    required String diagnosis,
    String? mechanicId,
    String? appointmentId,
    int? mileageIn,
    DateTime? promisedAt,
    List<String> entryInspectionImages = const [],
  }) async {
    if (activeBranchId.isEmpty) {
      errorMessage = 'Please select an active branch first.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final created = await _manageWorkOrders.open(
        customerId: customerId,
        vehicleId: vehicleId,
        branchId: activeBranchId,
        mechanicId: mechanicId,
        title: title,
        customerConcern: customerConcern,
        diagnosis: diagnosis,
        appointmentId: appointmentId,
        mileageIn: mileageIn,
        promisedAt: promisedAt,
        entryInspectionImages: entryInspectionImages,
      );
      orders = [created, ...orders];
      isLoading = false;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _branchSubscription?.cancel();
    super.dispose();
  }
}
