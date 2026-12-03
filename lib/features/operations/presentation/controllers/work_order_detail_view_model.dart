import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/network/api_client.dart';
import 'package:mobile_application_driveos/core/network/api_constants.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/billing/application/billing_application.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/inventory/application/inventory_application.dart';
import 'package:mobile_application_driveos/features/inventory/domain/inventory_domain.dart';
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

  /// Optional employee registrations use case to resolve branch mechanics.
  final ManageEmployeeRegistrations? manageEmployees;

  /// Optional inventory products use case to resolve spare part catalog.
  final ManageInventoryProducts? manageProducts;

  /// Optional HTTP client to resolve employee and user display names.
  final ApiClient? apiClient;

  /// Optional session storage for active branch fallback.
  final SessionStorage? sessionStorage;

  /// Optional quotes use case for creating consolidated work order quotes.
  final ManageQuotes? manageQuotes;

  /// Creates a [WorkOrderDetailViewModel].
  WorkOrderDetailViewModel({
    required this._manageWorkOrders,
    required this._manageTasks,
    this._manageEvidences,
    this.getVehicles,
    this.getCustomers,
    this.manageEmployees,
    this.manageProducts,
    this.apiClient,
    this.sessionStorage,
    this.manageQuotes,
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

  /// Approved branch mechanics available for task assignment.
  List<EmployeeRegistration> mechanics = const [];

  /// Technicians filtered for the mechanic assignment dropdown.
  List<EmployeeRegistration> get assignableMechanics {
    final techs = mechanics.where((m) {
      final r = m.role.toUpperCase();
      return r == 'TECHNICIAN' || r == 'MECANICO';
    }).toList();
    return techs.isNotEmpty ? techs : mechanics;
  }

  /// Branch inventory products available for task spare parts.
  List<InventoryProduct> branchProducts = const [];

  /// Resolved display names keyed by user or employee identifier.
  Map<String, String> mechanicNames = const {};

  final Set<String> _currentEmployeeIds = {};

  /// Whether the active user has supervisor, advisor, or admin privileges.
  bool get isSupervisorOrAdmin {
    final roles = sessionStorage?.roles;
    if (roles == null || roles.isEmpty) return true;
    return roles.any((r) {
      final upper = r.toUpperCase();
      return upper == 'SUPERADMIN' ||
          upper == 'WORKSHOP_ADMIN' ||
          upper == 'ADMIN_TALLER' ||
          upper == 'SERVICE_ADVISOR' ||
          upper == 'ASESOR';
    });
  }

  /// Whether the active user is a customer.
  bool get isCustomerRole {
    final roles = sessionStorage?.roles;
    if (roles == null || roles.isEmpty) return false;
    return roles.any((r) {
      final upper = r.toUpperCase();
      return upper == 'CUSTOMER' || upper == 'CLIENTE';
    });
  }

  /// Whether the active work order status allows starting or completing tasks.
  bool get isOrderExecutable {
    final status = order?.status.toUpperCase() ?? '';
    return status == 'IN_PROGRESS' || status == 'IN_QUALITY_CONTROL';
  }

  /// Whether the active user can start or complete [task].
  bool canExecuteTask(WorkOrderTask task) {
    if (sessionStorage == null || isSupervisorOrAdmin) return true;
    if (isCustomerRole) return false;
    final assigned = task.assignedMechanicId;
    if (assigned == null || assigned.isEmpty) return false;
    return _currentEmployeeIds.contains(assigned);
  }

  /// Returns a human-readable label for [mechanicId].
  String resolveMechanicLabel(String? mechanicId) {
    if (mechanicId == null || mechanicId.isEmpty) return 'Unassigned';
    final name = mechanicNames[mechanicId];
    final match = mechanics
        .where((m) => m.employeeId == mechanicId || m.id == mechanicId)
        .firstOrNull;
    if (name != null && name.isNotEmpty) {
      if (match != null && match.specialityName.isNotEmpty) {
        return '$name · ${match.specialityName}';
      }
      return name;
    }
    if (match != null) {
      return '${match.specialityName} (${match.role})';
    }
    final shortId = mechanicId.length >= 6
        ? mechanicId.substring(0, 6)
        : mechanicId;
    return 'Technician #$shortId';
  }

  /// Resolves an [InventoryProduct] by [productId], if loaded.
  InventoryProduct? resolveProduct(String productId) =>
      branchProducts.where((p) => p.id == productId).firstOrNull;

  /// Whether any task contains products awaiting supervisor or customer action.
  bool get hasPendingSupplements => tasks.any(
    (t) => t.products.any((p) => p.approvalStatus == 'PENDING_SUPERVISOR_CHECK'),
  );

  /// Whether any task contains products sent to customer awaiting decision.
  bool get hasSentSupplements => tasks.any(
    (t) => t.products.any((p) => p.approvalStatus == 'SENT_TO_CUSTOMER'),
  );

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

      final branchId =
          (loadedOrder.branchId != null && loadedOrder.branchId!.isNotEmpty)
              ? loadedOrder.branchId!
              : (sessionStorage?.activeBranchId ?? '');
      if (branchId.isNotEmpty) {
        final catalogResults = await Future.wait([
          manageEmployees != null
              ? manageEmployees!
                  .list(branchId: branchId, status: 'APPROVED')
                  .catchError((_) => <EmployeeRegistration>[])
              : Future.value(<EmployeeRegistration>[]),
          manageProducts != null
              ? manageProducts!
                  .listByBranch(branchId: branchId)
                  .catchError((_) => <InventoryProduct>[])
              : Future.value(<InventoryProduct>[]),
        ]);
        mechanics = catalogResults[0] as List<EmployeeRegistration>;
        branchProducts = catalogResults[1] as List<InventoryProduct>;
      }
      await _resolveMechanicNames();
      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _resolveMechanicNames() async {
    final client = apiClient;
    if (client == null) return;

    final resolved = <String, String>{};
    try {
      final usersResponse = await client.get(ApiConstants.users);
      if (usersResponse is List) {
        for (final raw in usersResponse.whereType<Map<String, dynamic>>()) {
          final id = raw['id']?.toString();
          final fullName = raw['fullName']?.toString().trim();
          if (id != null &&
              id.isNotEmpty &&
              fullName != null &&
              fullName.isNotEmpty) {
            resolved[id] = fullName;
          }
        }
      }
    } catch (_) {
      // Non-admin roles may not have access to /api/v1/users.
    }

    final regToEmpId = <String, String>{
      for (final m in mechanics)
        if (m.id.isNotEmpty && m.employeeId.isNotEmpty) m.id: m.employeeId,
    };

    final idsToLookup = <String>{
      ...mechanics.map((m) => m.employeeId),
      ...tasks.map(
        (t) =>
            regToEmpId[t.assignedMechanicId] ?? t.assignedMechanicId ?? '',
      ),
      if (order?.mechanicId != null)
        regToEmpId[order!.mechanicId] ?? order!.mechanicId!,
    }.where((id) => id.isNotEmpty && !resolved.containsKey(id));

    await Future.wait(
      idsToLookup.map((id) async {
        try {
          final raw = await client.get(ApiConstants.employeeById(id));
          if (raw is Map<String, dynamic>) {
            final first = raw['firstName']?.toString().trim() ?? '';
            final last = raw['lastName']?.toString().trim() ?? '';
            final full = '$first $last'.trim();
            if (full.isNotEmpty) {
              resolved[id] = full;
              final userId = raw['userId']?.toString();
              if (userId != null && userId.isNotEmpty) {
                resolved[userId] = full;
              }
              for (final entry in regToEmpId.entries) {
                if (entry.value == id) {
                  resolved[entry.key] = full;
                }
              }
            }
          }
        } catch (_) {
          // Ignore individual lookup failures.
        }
      }),
    );

    mechanicNames = resolved;

    _currentEmployeeIds.clear();
    final currentUserId = sessionStorage?.userId;
    if (currentUserId != null && currentUserId.isNotEmpty) {
      _currentEmployeeIds.add(currentUserId);
      try {
        final meRaw = await client.get(
          ApiConstants.employees,
          queryParameters: {'userId': currentUserId},
        );
        if (meRaw is Map<String, dynamic>) {
          final empId = meRaw['id']?.toString();
          if (empId != null && empId.isNotEmpty) {
            _currentEmployeeIds.add(empId);
            for (final m in mechanics) {
              if (m.employeeId == empId && m.id.isNotEmpty) {
                _currentEmployeeIds.add(m.id);
              }
            }
          }
        }
      } catch (_) {
        // Ignore if user has no employee profile.
      }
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

  /// Completes [taskId] and reloads the order to capture any automatic
  /// `IN_PROGRESS -> IN_QUALITY_CONTROL -> READY` order transition.
  Future<void> completeTask(String taskId) async {
    await _mutateTask(() => _manageTasks.complete(taskId));
    final currentOrder = order;
    if (currentOrder != null) {
      await loadOrder(currentOrder.orderId);
    }
  }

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

  /// Assigns [mechanicId] to [taskId].
  Future<bool> assignMechanic(String taskId, String mechanicId) =>
      _mutateTaskBool(
        () => _manageTasks.assignMechanic(
          taskId: taskId,
          mechanicId: mechanicId,
        ),
      );

  /// Updates [taskId] details.
  Future<bool> updateTask({
    required String taskId,
    required String serviceId,
    String? assignedMechanicId,
    required String description,
    List<String> evidenceImages = const [],
  }) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    return _mutateTaskBool(
      () => _manageTasks.update(
        workOrderId: currentOrder.orderId,
        taskId: taskId,
        serviceId: serviceId,
        assignedMechanicId: assignedMechanicId,
        description: description,
        evidenceImages: evidenceImages,
      ),
    );
  }

  /// Deletes [taskId] from the active work order.
  Future<bool> deleteTask(String taskId) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    try {
      await _manageTasks.delete(
        workOrderId: currentOrder.orderId,
        taskId: taskId,
      );
      tasks = tasks.where((t) => t.id != taskId).toList();
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Adds or proposes a spare part on [taskId] and refreshes order totals.
  Future<bool> addTaskProduct({
    required String taskId,
    required String productId,
    required int quantity,
    required double unitPrice,
  }) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    try {
      await _manageTasks.addProduct(
        taskId: taskId,
        productId: productId,
        quantity: quantity,
        unitPrice: unitPrice,
      );
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Updates [productId] quantity on [taskId] and refreshes order totals.
  Future<bool> updateTaskProductQuantity({
    required String taskId,
    required String productId,
    required int quantity,
  }) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    try {
      await _manageTasks.updateProductQuantity(
        taskId: taskId,
        productId: productId,
        quantity: quantity,
      );
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Removes [productId] from [taskId] and refreshes order totals.
  Future<bool> deleteTaskProduct({
    required String taskId,
    required String productId,
  }) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    try {
      await _manageTasks.deleteProduct(
        taskId: taskId,
        productId: productId,
      );
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Uploads photographic evidence at [filePath] for [taskId].
  Future<bool> uploadTaskEvidence({
    required String taskId,
    required String filePath,
  }) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    return _mutateTaskBool(
      () => _manageTasks.uploadEvidence(
        workOrderId: currentOrder.orderId,
        taskId: taskId,
        filePath: filePath,
      ),
    );
  }

  /// Deletes photographic evidence [imageUrl] from [taskId].
  Future<bool> deleteTaskEvidence({
    required String taskId,
    required String imageUrl,
  }) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    return _mutateTaskBool(
      () => _manageTasks.deleteEvidence(
        workOrderId: currentOrder.orderId,
        taskId: taskId,
        imageUrl: imageUrl,
      ),
    );
  }

  /// Sends pending supervisor-checked supplements to the customer.
  Future<bool> sendSupplementsToCustomer() async {
    final currentOrder = order;
    if (currentOrder == null || _manageEvidences == null) return false;
    try {
      await _manageEvidences.sendSupplementsToCustomer(currentOrder.orderId);
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Approves pending supplements for the active work order.
  Future<bool> approveSupplements() async {
    final currentOrder = order;
    if (currentOrder == null || _manageEvidences == null) return false;
    try {
      await _manageEvidences.approveSupplements(currentOrder.orderId);
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Rejects pending supplements for the active work order.
  Future<bool> rejectSupplements() async {
    final currentOrder = order;
    if (currentOrder == null || _manageEvidences == null) return false;
    try {
      await _manageEvidences.rejectSupplements(currentOrder.orderId);
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> _mutateTaskBool(Future<WorkOrderTask> Function() action) async {
    try {
      final updated = await action();
      tasks = tasks.map((t) => t.id == updated.id ? updated : t).toList();
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Transitions the active work order to [destination] and reloads.
  Future<bool> transitionOrder(String destination) async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    try {
      await _manageWorkOrders.transition(
        orderId: currentOrder.orderId,
        destination: destination,
      );
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Approves the active work order and reloads.
  Future<bool> approveOrder() async {
    final currentOrder = order;
    if (currentOrder == null) return false;
    try {
      await _manageWorkOrders.approve(currentOrder.orderId);
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Creates a consolidated quote for the active work order and transitions
  /// the order to `QUOTED` if needed.
  Future<bool> createConsolidatedQuote({
    double discountPercentage = 0.0,
    String? notes,
  }) async {
    final currentOrder = order;
    if (currentOrder == null || manageQuotes == null) return false;
    final branchId =
        (currentOrder.branchId != null && currentOrder.branchId!.isNotEmpty)
            ? currentOrder.branchId!
            : (sessionStorage?.activeBranchId ?? '');
    if (branchId.isEmpty) {
      errorMessage = 'Branch identifier is required to create a quote.';
      notifyListeners();
      return false;
    }
    try {
      await manageQuotes!.create(
        workOrderId: currentOrder.orderId,
        branchId: branchId,
        discountPercentage: discountPercentage,
        notes: notes,
      );
      final status = currentOrder.status.toUpperCase();
      if (status != 'QUOTED' &&
          status != 'IN_PROGRESS' &&
          status != 'IN_QUALITY_CONTROL' &&
          status != 'READY' &&
          status != 'COMPLETED') {
        await _manageWorkOrders.quote(currentOrder.orderId).catchError(
          (_) => WorkOrderTransitionResult(
            orderId: currentOrder.orderId,
            status: currentOrder.status,
            origin: currentOrder.status,
          ),
        );
      }
      await loadOrder(currentOrder.orderId);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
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
