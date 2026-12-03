import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/network/api_client.dart';
import 'package:mobile_application_driveos/core/network/api_constants.dart';
import 'package:mobile_application_driveos/features/analytics/application/analytics_application.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';

/// Resolves the assigned branch identifier for a non-admin workshop employee.
Future<String?> resolveEmployeeBranchId({String? employeeId}) async {
  var resolvedEmpId = employeeId;

  if (getIt.isRegistered<GetAnalytics>()) {
    try {
      final summary = await getIt<GetAnalytics>().employeeSummary();
      if (summary.branchIds.isNotEmpty &&
          summary.branchIds.first.trim().isNotEmpty) {
        return summary.branchIds.first.trim();
      }
      if ((resolvedEmpId == null || resolvedEmpId.isEmpty) &&
          summary.employeeId.isNotEmpty) {
        resolvedEmpId = summary.employeeId;
      }
    } catch (_) {}
  }

  if (resolvedEmpId != null &&
      resolvedEmpId.isNotEmpty &&
      getIt.isRegistered<ManageEmployeeRegistrations>()) {
    try {
      final regs = await getIt<ManageEmployeeRegistrations>().list(
        employeeId: resolvedEmpId,
        status: 'APPROVED',
      );
      if (regs.isNotEmpty && regs.first.branchId.isNotEmpty) {
        return regs.first.branchId;
      }
      final anyRegs = await getIt<ManageEmployeeRegistrations>().list(
        employeeId: resolvedEmpId,
      );
      if (anyRegs.isNotEmpty && anyRegs.first.branchId.isNotEmpty) {
        return anyRegs.first.branchId;
      }
    } catch (_) {}
  }

  if (getIt.isRegistered<ManageWorkOrders>()) {
    try {
      final orders = await getIt<ManageWorkOrders>().list();
      for (final order in orders) {
        if (order.branchId != null && order.branchId!.trim().isNotEmpty) {
          return order.branchId!.trim();
        }
      }
    } catch (_) {}
  }

  return null;
}

/// Resolves the human-readable branch name for [branchId] using [ApiClient].
///
/// Falls back to `/api/v1/branches/catalog` when direct branch lookup is
/// restricted for non-administrative roles.
Future<String?> resolveBranchDisplayName(String branchId) async {
  if (branchId.trim().isEmpty || !getIt.isRegistered<ApiClient>()) {
    return null;
  }
  final client = getIt<ApiClient>();

  try {
    final raw = await client.get(ApiConstants.branchById(branchId));
    if (raw is Map<String, dynamic>) {
      final name = raw['name']?.toString().trim();
      if (name != null && name.isNotEmpty) return name;
    }
  } catch (_) {
    // Non-admin roles may fall back to the public authenticated catalog.
  }

  for (final path in [
    '${ApiConstants.branches}/catalog',
    '/api/v1/inventory/branches',
  ]) {
    try {
      final response = await client.get(path);
      final items = _extractList(response);
      for (final item in items.whereType<Map<String, dynamic>>()) {
        if (item['id']?.toString() == branchId) {
          final name = item['name']?.toString().trim();
          if (name != null && name.isNotEmpty) return name;
        }
      }
    } catch (_) {}
  }

  try {
    final invBranch = await client.get('/api/v1/inventory/branches/$branchId');
    if (invBranch is Map<String, dynamic>) {
      final name = invBranch['name']?.toString().trim();
      if (name != null && name.isNotEmpty) return name;
    }
  } catch (_) {}

  return null;
}

List<dynamic> _extractList(dynamic raw) {
  return switch (raw) {
    final List list => list,
    final Map<String, dynamic> map =>
      (map['content'] ??
              map['items'] ??
              map['data'] ??
              map['results'] ??
              const [])
          as List,
    _ => const [],
  };
}
