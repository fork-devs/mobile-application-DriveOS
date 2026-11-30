import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

/// Presentation ViewModel managing a single work order's tasks, transitions,
/// and evidence timeline.
class WorkOrderDetailViewModel extends ChangeNotifier {
  final ManageWorkOrders _manageWorkOrders;
  final ManageWorkOrderTasks _manageTasks;
  final ManageEvidencesAndSupplements? _manageEvidences;

  /// Optional fleet vehicles use case to resolve vehicle metadata.
  final GetVehicles? getVehicles;

  /// Optional fleet customers use case to resolve owner metadata.
  final GetCustomers? getCustomers;

  /// Creates a [WorkOrderDetailViewModel].
  WorkOrderDetailViewModel({
    required this._manageWorkOrders,
    required this._manageTasks,
    this._manageEvidences,
    this.getVehicles,
    this.getCustomers,
  });

  /// Whether work order details are loading.
  bool isLoading = false;

  /// Latest error message, if any.
  String? errorMessage;

  /// Loaded work order aggregate.
  WorkOrder? order;

  /// Tasks attached to [order].
  List<WorkOrderTask> tasks = const [];

  /// Chronological photographic evidence timeline for [order].
  List<WorkOrderEvidence> evidences = const [];

  /// Resolved vehicle entity for [order], if available.
  Vehicle? vehicle;

  /// Resolved customer entity for [order], if available.
  Customer? customer;

  /// Total labor/service cost across [tasks] and direct order items.
  double get servicesTotal {
    final fromTasks = tasks.fold<double>(0.0, (s, t) => s + t.totalAmount);
    final fromItems =
        order?.items.fold<double>(0.0, (s, i) => s + i.laborPrice) ?? 0.0;
    return fromTasks > 0 ? fromTasks : fromItems;
  }

  /// Total spare parts cost across [tasks].
  double get productsTotal => tasks.fold<double>(
        0.0,
        (sum, t) =>
            sum +
            t.products.fold<double>(0.0, (ps, p) => ps + p.totalAmount),
      );

  /// Grand total of the work order.
  double get grandTotal =>
      order?.totalAmount ?? (servicesTotal + productsTotal);

  /// Loads work order details, tasks, and evidences for [workOrderId].
  Future<void> loadOrder(String workOrderId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final orderFuture = _manageWorkOrders.getById(workOrderId);
      final tasksFuture = _manageTasks.list(workOrderId);
      final evidencesFuture = _manageEvidences != null
          ? _manageEvidences
              .listEvidences(workOrderId)
              .catchError((_) => <WorkOrderEvidence>[])
          : Future.value(<WorkOrderEvidence>[]);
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
        orderFuture,
        tasksFuture,
        evidencesFuture,
        vehiclesFuture,
        customersFuture,
      ]);
      final loadedOrder = results[0] as WorkOrder;
      order = loadedOrder;
      tasks = results[1] as List<WorkOrderTask>;
      evidences = results[2] as List<WorkOrderEvidence>;
      final vehicles = results[3] as List<Vehicle>;
      final customers = results[4] as List<Customer>;
      vehicle = loadedOrder.vehicleId == null
          ? null
          : vehicles
                .where((v) => v.id == loadedOrder.vehicleId)
                .firstOrNull;
      customer = loadedOrder.customerId == null
          ? null
          : customers
                .where((c) => c.id == loadedOrder.customerId)
                .firstOrNull;
      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  /// Creates a task inside the active work order.
  Future<bool> addTask({
    required String serviceId,
    required String description,
  }) async {
    final currentOrder = order;
    if (currentOrder == null) return false;

    try {
      final created = await _manageTasks.create(
        workOrderId: currentOrder.orderId,
        serviceId: serviceId,
        description: description,
      );
      tasks = [...tasks, created];
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Starts [taskId].
  Future<void> startTask(String taskId) =>
      _mutateTask(() => _manageTasks.start(taskId));

  /// Completes [taskId].
  Future<void> completeTask(String taskId) =>
      _mutateTask(() => _manageTasks.complete(taskId));

  /// Reopens [taskId].
  Future<void> reopenTask(String taskId) =>
      _mutateTask(() => _manageTasks.reopen(taskId));

  Future<void> _mutateTask(Future<WorkOrderTask> Function() action) async {
    try {
      final updated = await action();
      tasks = tasks.map((t) => t.id == updated.id ? updated : t).toList();
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  /// Marks the active work order as completed.
  Future<bool> completeWorkOrder() async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    try {
      await _manageWorkOrders.complete(currentOrder.orderId);
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }
}
