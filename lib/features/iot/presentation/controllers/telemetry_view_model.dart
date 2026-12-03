import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event_bus.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/analytics/application/analytics_application.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/iot/application/iot_application.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';

/// Presentation ViewModel managing branch OBD2 devices, active vehicle
/// registrations, and DTC telemetry alerts.
class TelemetryViewModel extends ChangeNotifier {
  final ManageObd2Devices _manageDevices;
  final ManageTelemetryAndDiagnostics _manageTelemetry;

  /// Optional fleet vehicles use case used when no OBD2 registrations exist.
  final GetVehicles? getVehicles;
  final SessionStorage _sessionStorage;
  final DomainEventBus? _eventBus;
  StreamSubscription<ActiveBranchChangedEvent>? _branchSubscription;

  /// Creates a [TelemetryViewModel].
  TelemetryViewModel({
    required this._manageDevices,
    required this._manageTelemetry,
    this.getVehicles,
    required this._sessionStorage,
    this._eventBus,
  }) {
    _branchSubscription =
        _eventBus?.on<ActiveBranchChangedEvent>().listen((_) => loadTelemetry());
  }

  /// Whether telemetry data is currently loading.
  bool isLoading = false;

  /// Latest error message, if any.
  String? errorMessage;

  /// Active severity filter (`null`, `CRITICAL`, `WARNING`).
  String? severityFilter;

  /// OBD2 hardware devices registered in the active branch.
  List<Obd2Device> devices = const [];

  /// Active vehicle-to-OBD2 registrations in the active branch.
  List<Obd2DeviceRegistration> registrations = const [];

  /// DTC alerts aggregated across registered and fleet vehicles.
  List<DtcAlert> dtcAlerts = const [];

  /// Fallback vehicle identifier from tenant fleet for snapshot inspection.
  String fallbackVehicleId = '';

  /// Fleet vehicles indexed by identifier for human-readable labels.
  Map<String, Vehicle> vehiclesById = const {};

  /// Optional vehicle identifier filter (`null` shows all vehicles).
  String? selectedVehicleId;

  /// Fleet vehicles available in the active tenant.
  List<Vehicle> get fleetVehicles => vehiclesById.values.toList();

  /// Unique vehicle identifiers that currently have DTC alerts.
  List<String> get alertVehicleIds {
    final ids = <String>[];
    for (final a in dtcAlerts) {
      if (!ids.contains(a.vehicleId)) {
        ids.add(a.vehicleId);
      }
    }
    return ids;
  }

  /// Returns a short vehicle badge label (plate when available) for [vehicleId].
  String vehicleShortLabel(String vehicleId) {
    final v = vehiclesById[vehicleId];
    if (v != null && v.plate.isNotEmpty) return v.plate;
    return vehicleId.length > 8 ? vehicleId.substring(0, 8) : vehicleId;
  }

  /// Returns the number of alerts belonging to [vehicleId].
  int alertCountForVehicle(String vehicleId) =>
      dtcAlerts.where((a) => a.vehicleId == vehicleId).length;

  /// Updates [selectedVehicleId] and notifies listeners.
  void selectVehicleFilter(String? vehicleId) {
    if (selectedVehicleId == vehicleId) return;
    selectedVehicleId = vehicleId;
    notifyListeners();
  }

  /// Returns a human-readable plate and model label for [vehicleId].
  String vehicleLabel(String vehicleId) {
    final v = vehiclesById[vehicleId];
    if (v != null) {
      return '${v.plate} · ${v.brand} ${v.model}';
    }
    return 'Vehicle: $vehicleId';
  }

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage.activeBranchId ?? '';

  /// Active branch display name from [SessionStorage].
  String get activeBranchName => _sessionStorage.activeBranchName ?? '';

  /// Returns [dtcAlerts] filtered by [selectedVehicleId] and [severity] group
  /// (`null`, `CRITICAL`, or `WARNING`).
  List<DtcAlert> alertsForSeverity(String? severity) {
    final scoped = selectedVehicleId == null
        ? dtcAlerts
        : dtcAlerts.where((a) => a.vehicleId == selectedVehicleId).toList();
    if (severity == null) return scoped;
    final upper = severity.toUpperCase();
    if (upper == 'CRITICAL') {
      return scoped.where((a) {
        final s = a.severity.toUpperCase();
        return s == 'CRITICAL' || s == 'HIGH';
      }).toList();
    }
    return scoped.where((a) {
      final s = a.severity.toUpperCase();
      return s == 'WARNING' || s == 'MODERATE' || s == 'LOW';
    }).toList();
  }

  /// Updates [severityFilter] and notifies listeners.
  Future<void> filterBySeverity(String? severity) async {
    if (severityFilter == severity) return;
    severityFilter = severity;
    notifyListeners();
  }

  /// Loads OBD2 devices, active registrations, and DTC alerts for [branchId].
  Future<void> loadTelemetry([String? branchId]) async {
    final targetBranch = branchId ?? activeBranchId;
    if (targetBranch.isEmpty && getVehicles == null) {
      devices = const [];
      registrations = const [];
      dtcAlerts = const [];
      notifyListeners();
      return;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final devicesFuture = () async {
        if (targetBranch.isEmpty) return <Obd2Device>[];
        try {
          return await _manageDevices.listDevices(branchId: targetBranch);
        } catch (_) {
          return <Obd2Device>[];
        }
      }();
      final regsFuture = () async {
        if (targetBranch.isEmpty) return <Obd2DeviceRegistration>[];
        try {
          return await _manageDevices.listRegistrations(
            branchId: targetBranch,
            status: 'ACTIVE',
          );
        } catch (_) {
          return <Obd2DeviceRegistration>[];
        }
      }();
      final vehiclesFuture = () async {
        if (getVehicles == null) return <Vehicle>[];
        try {
          return await getVehicles!();
        } catch (_) {
          return <Vehicle>[];
        }
      }();

      final isTechnician =
          RoleRouter.resolveScopeOrNull(_sessionStorage.roles) ==
          MobileRoleScope.technician;
      final assignedFuture = isTechnician
          ? _resolveTechnicianAssignedVehicleIds(targetBranch)
          : Future.value(<String>{});

      final results = await Future.wait([
        devicesFuture,
        regsFuture,
        vehiclesFuture,
        assignedFuture,
      ]);
      devices = results[0] as List<Obd2Device>;
      final rawRegistrations = results[1] as List<Obd2DeviceRegistration>;
      final rawVehicles = results[2] as List<Vehicle>;
      final assignedVehicleIds = results[3] as Set<String>;

      registrations = isTechnician
          ? rawRegistrations
              .where((r) => assignedVehicleIds.contains(r.vehicleId))
              .toList()
          : rawRegistrations;
      final loadedVehicles = isTechnician
          ? rawVehicles
              .where((v) => assignedVehicleIds.contains(v.id))
              .toList()
          : rawVehicles;

      vehiclesById = {for (final v in loadedVehicles) v.id: v};
      fallbackVehicleId =
          loadedVehicles.isNotEmpty ? loadedVehicles.first.id : '';

      final vehicleIds = isTechnician
          ? assignedVehicleIds
          : <String>{
              ...registrations.map((r) => r.vehicleId),
              ...loadedVehicles.map((v) => v.id),
            };

      if (vehicleIds.isEmpty) {
        dtcAlerts = const [];
      } else {
        final byId = <String, DtcAlert>{};
        await Future.wait([
          ...vehicleIds.map((vehicleId) async {
            try {
              final alerts = await _manageTelemetry.getVehicleDtcAlerts(
                vehicleId: vehicleId,
              );
              for (final a in alerts) {
                byId[a.id] = a;
              }
            } catch (_) {}
            try {
              final diag = await _manageTelemetry.getDiagnostics(vehicleId);
              for (final a in [...diag.activeAlerts, ...diag.recentAlerts]) {
                final existing = byId[a.id];
                if (existing == null ||
                    (existing.sensorValues.isEmpty &&
                        a.sensorValues.isNotEmpty)) {
                  byId[a.id] = a;
                }
              }
            } catch (_) {}
          }),
          ...registrations.map((reg) async {
            try {
              final alerts = await _manageTelemetry.getRegistrationDtcAlerts(
                registrationId: reg.id,
              );
              for (final a in alerts) {
                byId.putIfAbsent(a.id, () => a);
              }
            } catch (_) {}
          }),
        ]);
        final sorted = byId.values.toList()
          ..sort((a, b) {
            final pa = _severityRank(a.severity);
            final pb = _severityRank(b.severity);
            if (pa != pb) return pa.compareTo(pb);
            final ta = a.createdAt;
            final tb = b.createdAt;
            if (ta != null && tb != null) return tb.compareTo(ta);
            if (tb != null) return 1;
            if (ta != null) return -1;
            return 0;
          });
        dtcAlerts = sorted;
        if (selectedVehicleId != null &&
            !dtcAlerts.any((a) => a.vehicleId == selectedVehicleId)) {
          selectedVehicleId = null;
        }
      }

      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  Future<Set<String>> _resolveTechnicianAssignedVehicleIds(
    String branchId,
  ) async {
    final vehicleIds = <String>{};
    final assignedOrderIds = <String>{};
    String? employeeId;

    if (getIt.isRegistered<GetAnalytics>()) {
      try {
        final summary = await getIt<GetAnalytics>().employeeSummary();
        employeeId = summary.employeeId;
        for (final item in summary.assignedWorkOrders) {
          final orderId = (item['orderId'] ?? item['workOrderId'] ?? item['id'])
              ?.toString();
          if (orderId != null && orderId.isNotEmpty) {
            assignedOrderIds.add(orderId);
          }
          final vId = item['vehicleId']?.toString();
          if (vId != null && vId.isNotEmpty) {
            vehicleIds.add(vId);
          }
        }
      } catch (_) {}
    }

    if (getIt.isRegistered<ManageWorkOrders>()) {
      try {
        final orders = await getIt<ManageWorkOrders>().list(
          branchId: branchId.isNotEmpty ? branchId : null,
        );
        for (final order in orders) {
          final matchesOrder = assignedOrderIds.contains(order.orderId);
          final matchesMechanic =
              employeeId != null &&
              employeeId.isNotEmpty &&
              order.mechanicId == employeeId;
          if ((matchesOrder || matchesMechanic) &&
              order.vehicleId != null &&
              order.vehicleId!.isNotEmpty) {
            vehicleIds.add(order.vehicleId!);
          }
        }
      } catch (_) {}
    }

    return vehicleIds;
  }

  /// Registers a new OBD2 dongle in the active branch with at least one
  /// hardware identifier ([serialNumber], [macAddress], or [imei]).
  Future<bool> registerDevice({
    String? macAddress,
    String? serialNumber,
    String? imei,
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
      final created = await _manageDevices.createDevice(
        branchId: activeBranchId,
        macAddress: macAddress,
        serialNumber: serialNumber,
        imei: imei,
      );
      devices = [created, ...devices];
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

  /// Links [obd2DeviceId] to [vehicleId] in the active branch.
  Future<bool> linkDeviceToVehicle({
    required String obd2DeviceId,
    required String vehicleId,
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
      await _manageDevices.linkDevice(
        obd2DeviceId: obd2DeviceId,
        branchId: activeBranchId,
        vehicleId: vehicleId,
      );
      await loadTelemetry(activeBranchId);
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

  static int _severityRank(String severity) {
    switch (severity.toUpperCase()) {
      case 'CRITICAL':
        return 0;
      case 'HIGH':
        return 1;
      case 'WARNING':
      case 'MODERATE':
        return 2;
      default:
        return 3;
    }
  }
}
