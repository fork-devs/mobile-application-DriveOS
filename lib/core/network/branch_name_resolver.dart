import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/network/api_client.dart';
import 'package:mobile_application_driveos/core/network/api_constants.dart';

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

  try {
    final catalog = await client.get('${ApiConstants.branches}/catalog');
    if (catalog is List) {
      for (final item in catalog.whereType<Map<String, dynamic>>()) {
        if (item['id']?.toString() == branchId) {
          final name = item['name']?.toString().trim();
          if (name != null && name.isNotEmpty) return name;
        }
      }
    }
  } catch (_) {
    // Ignore when branch catalog is unavailable.
  }

  return null;
}
