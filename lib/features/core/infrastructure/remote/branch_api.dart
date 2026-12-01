import 'package:mobile_application_driveos/core/network/api_client.dart';
import 'package:mobile_application_driveos/core/network/api_constants.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/core/infrastructure/remote/dtos/core_dto.dart';

/// HTTP client for `erp-tenant-service` branch and subscription endpoints.
class BranchApi {
  final ApiClient _apiClient;

  /// Creates a [BranchApi] backed by [_apiClient].
  const BranchApi(this._apiClient);

  /// Lists all branches belonging to [workshopId], or all accessible active
  /// branches for the authenticated user when [workshopId] is omitted.
  Future<List<BranchDto>> getBranchesByWorkshop([String? workshopId]) async {
    final response = await _apiClient.get(
      ApiConstants.branches,
      queryParameters: workshopId != null && workshopId.isNotEmpty
          ? {'workshopId': workshopId}
          : null,
    );
    final list = response is List<dynamic>
        ? response
        : (response is Map<String, dynamic>
              ? (response['content'] ??
                        response['data'] ??
                        response['items'] ??
                        const <dynamic>[])
                    as List<dynamic>
              : const <dynamic>[]);
    return list
        .map((item) => BranchDto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Lists active branches from the public customer catalog.
  Future<List<CustomerBranchCatalogItemDto>> getBranchesCatalog({
    String? workshopId,
  }) async {
    final response = await _apiClient.get(
      ApiConstants.branchesCatalog,
      queryParameters: workshopId != null && workshopId.isNotEmpty
          ? {'workshopId': workshopId}
          : null,
    );
    final list = response is List<dynamic>
        ? response
        : (response is Map<String, dynamic>
              ? (response['content'] ??
                        response['data'] ??
                        response['items'] ??
                        const <dynamic>[])
                    as List<dynamic>
              : const <dynamic>[]);
    return list
        .map(
          (item) => CustomerBranchCatalogItemDto.fromJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  /// Fetches a single branch by [branchId].
  Future<BranchDto> getBranchById(String branchId) async {
    final response = await _apiClient.get(ApiConstants.branchById(branchId));
    return BranchDto.fromJson(response as Map<String, dynamic>);
  }

  /// Creates a new branch under [workshopId].
  Future<BranchDto> createBranch({
    required String workshopId,
    required String code,
    required String name,
    required String address,
    required String phone,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.branches,
      body: {
        'workshopId': workshopId,
        'code': code,
        'name': name,
        'address': address,
        'phone': phone,
        'latitude': ?latitude,
        'longitude': ?longitude,
      },
    );
    return BranchDto.fromJson(response as Map<String, dynamic>);
  }

  /// Updates an existing branch.
  Future<BranchDto> updateBranch({
    required String branchId,
    required String code,
    required String name,
    required String address,
    required String phone,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _apiClient.put(
      ApiConstants.branchById(branchId),
      body: {
        'code': code,
        'name': name,
        'address': address,
        'phone': phone,
        'latitude': ?latitude,
        'longitude': ?longitude,
      },
    );
    return BranchDto.fromJson(response as Map<String, dynamic>);
  }

  /// Uploads a binary banner image for [branchId].
  Future<BranchDto> uploadBranchBanner({
    required String branchId,
    required String filePath,
  }) async {
    final response = await _apiClient.multipartPost(
      ApiConstants.branchBanner(branchId),
      filePath: filePath,
    );
    return BranchDto.fromJson(response as Map<String, dynamic>);
  }

  /// Deletes the current banner image for [branchId] from Cloudflare R2.
  Future<void> deleteBranchBanner(String branchId) async {
    await _apiClient.delete(ApiConstants.branchBanner(branchId));
  }

  /// Lists available subscription plans.
  Future<List<SubscriptionPlanDto>> getPlans() async {
    final response = await _apiClient.get(ApiConstants.plans);
    final list = response as List<dynamic>;
    return list
        .map(
          (item) => SubscriptionPlanDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Assigns a subscription plan to [branchId].
  Future<BranchSubscriptionDto> assignBranchSubscription({
    required String branchId,
    required String planId,
    required String billingCycle,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.branchSubscriptions(branchId),
      body: {
        'planId': planId,
        'billingCycle': billingCycle,
      },
    );
    return BranchSubscriptionDto.fromJson(response as Map<String, dynamic>);
  }

  /// Cancels the active subscription for [branchId].
  Future<void> cancelBranchSubscription(String branchId) async {
    await _apiClient.delete(ApiConstants.branchSubscription(branchId));
  }

  /// Lists the default weekly operating hours for [workshopId].
  Future<List<OperatingHoursDayDto>> getWorkshopOperatingHours(
    String workshopId,
  ) async {
    final response = await _apiClient.get(
      ApiConstants.workshopOperatingHours(workshopId),
    );
    final list = response as List<dynamic>;
    return list
        .map(
          (item) =>
              OperatingHoursDayDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Replaces the weekly operating hours for [workshopId].
  Future<List<OperatingHoursDayDto>> replaceWorkshopOperatingHours({
    required String workshopId,
    required List<OperatingHoursDay> schedule,
  }) async {
    final response = await _apiClient.put(
      ApiConstants.workshopOperatingHours(workshopId),
      body: {
        'schedule': schedule.map(OperatingHoursDayDto.toRequestJson).toList(),
      },
    );
    final list = response as List<dynamic>;
    return list
        .map(
          (item) =>
              OperatingHoursDayDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Lists the effective weekly operating hours for [branchId].
  Future<List<OperatingHoursDayDto>> getBranchOperatingHours(
    String branchId,
  ) async {
    final response = await _apiClient.get(
      ApiConstants.branchOperatingHours(branchId),
    );
    final list = response as List<dynamic>;
    return list
        .map(
          (item) =>
              OperatingHoursDayDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Overrides the weekly operating hours for [branchId].
  Future<List<OperatingHoursDayDto>> replaceBranchOperatingHours({
    required String branchId,
    required List<OperatingHoursDay> schedule,
  }) async {
    final response = await _apiClient.put(
      ApiConstants.branchOperatingHours(branchId),
      body: {
        'schedule': schedule.map(OperatingHoursDayDto.toRequestJson).toList(),
      },
    );
    final list = response as List<dynamic>;
    return list
        .map(
          (item) =>
              OperatingHoursDayDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Resets [branchId] operating hours to the parent workshop schedule.
  Future<void> resetBranchOperatingHours(String branchId) async {
    await _apiClient.delete(ApiConstants.branchOperatingHours(branchId));
  }

  /// Lists operating hour exceptions for [workshopId].
  Future<List<OperatingHoursExceptionDto>> getWorkshopExceptions(
    String workshopId,
  ) async {
    final response = await _apiClient.get(
      ApiConstants.workshopOperatingHoursExceptions(workshopId),
    );
    final list = response as List<dynamic>;
    return list
        .map(
          (item) =>
              OperatingHoursExceptionDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Creates an operating hour exception for [workshopId].
  Future<OperatingHoursExceptionDto> createWorkshopException({
    required String workshopId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.workshopOperatingHoursExceptions(workshopId),
      body: {
        'date': date,
        'closed': closed,
        'openTime': openTime,
        'closeTime': closeTime,
        'reason': reason,
      },
    );
    return OperatingHoursExceptionDto.fromJson(
      response as Map<String, dynamic>,
    );
  }

  /// Deletes [exceptionId] from [workshopId].
  Future<void> deleteWorkshopException({
    required String workshopId,
    required String exceptionId,
  }) async {
    await _apiClient.delete(
      ApiConstants.workshopOperatingHoursExceptionById(workshopId, exceptionId),
    );
  }

  /// Lists operating hour exceptions for [branchId].
  Future<List<OperatingHoursExceptionDto>> getBranchExceptions(
    String branchId,
  ) async {
    final response = await _apiClient.get(
      ApiConstants.branchOperatingHoursExceptions(branchId),
    );
    final list = response as List<dynamic>;
    return list
        .map(
          (item) =>
              OperatingHoursExceptionDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Creates an operating hour exception for [branchId].
  Future<OperatingHoursExceptionDto> createBranchException({
    required String branchId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.branchOperatingHoursExceptions(branchId),
      body: {
        'date': date,
        'closed': closed,
        'openTime': openTime,
        'closeTime': closeTime,
        'reason': reason,
      },
    );
    return OperatingHoursExceptionDto.fromJson(
      response as Map<String, dynamic>,
    );
  }

  /// Deletes [exceptionId] from [branchId].
  Future<void> deleteBranchException({
    required String branchId,
    required String exceptionId,
  }) async {
    await _apiClient.delete(
      ApiConstants.branchOperatingHoursExceptionById(branchId, exceptionId),
    );
  }

  /// Resolves effective availability of [branchId] for [date].
  Future<EffectiveAvailabilityDto> getBranchAvailability({
    required String branchId,
    required String date,
  }) async {
    final response = await _apiClient.get(
      ApiConstants.branchAvailability(branchId),
      queryParameters: {'date': date},
    );
    return EffectiveAvailabilityDto.fromJson(
      response as Map<String, dynamic>,
    );
  }
}
