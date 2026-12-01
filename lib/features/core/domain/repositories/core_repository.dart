import 'package:mobile_application_driveos/features/core/domain/model/entities/branch.dart';
import 'package:mobile_application_driveos/features/core/domain/model/entities/operating_hours.dart';
import 'package:mobile_application_driveos/features/core/domain/model/entities/profile.dart';
import 'package:mobile_application_driveos/features/core/domain/model/entities/workshop.dart';

/// Output port defining workshop, branch, profile, and subscription operations.
abstract interface class CoreRepository {
  /// Lists workshops belonging to [ownerId].
  Future<List<Workshop>> getWorkshopsByOwner(String ownerId);

  /// Fetches a workshop by [workshopId].
  Future<Workshop> getWorkshopById(String workshopId);

  /// Creates a new workshop for [ownerId].
  Future<Workshop> createWorkshop({
    required String ownerId,
    required String businessName,
    required String brandName,
    required String taxId,
    int mileageIntervalConfig = 5000,
  });

  /// Updates an existing workshop identified by [workshopId].
  Future<Workshop> updateWorkshop({
    required String workshopId,
    required String businessName,
    required String brandName,
    required String taxId,
    int mileageIntervalConfig = 5000,
  });

  /// Lists all branches belonging to [workshopId].
  Future<List<Branch>> getBranchesByWorkshop(String workshopId);

  /// Lists active branches from the public customer catalog.
  Future<List<CustomerBranchCatalogItem>> getBranchCatalog({
    String? workshopId,
  });

  /// Fetches a branch by [branchId].
  Future<Branch> getBranchById(String branchId);

  /// Creates a new branch under [workshopId].
  Future<Branch> createBranch({
    required String workshopId,
    required String code,
    required String name,
    required String address,
    required String phone,
    double? latitude,
    double? longitude,
  });

  /// Updates an existing branch identified by [branchId].
  Future<Branch> updateBranch({
    required String branchId,
    required String code,
    required String name,
    required String address,
    required String phone,
    double? latitude,
    double? longitude,
  });

  /// Uploads a banner image at [filePath] for [branchId].
  Future<Branch> uploadBranchBanner({
    required String branchId,
    required String filePath,
  });

  /// Persists the active branch selection and emits `ActiveBranchChangedEvent`.
  Future<void> selectActiveBranch({
    required String branchId,
    required String branchName,
    String? workshopId,
  });

  /// Lists available subscription plans.
  Future<List<SubscriptionPlan>> getPlans();

  /// Assigns [planId] with [billingCycle] to [branchId].
  Future<BranchSubscription> assignBranchSubscription({
    required String branchId,
    required String planId,
    required String billingCycle,
  });

  /// Cancels the active subscription for [branchId].
  Future<void> cancelBranchSubscription(String branchId);

  /// Returns the authenticated user's unified profile context.
  Future<UserProfileContext> getMyProfileContext();

  /// Updates the authenticated user's profile image URL.
  Future<UserProfileContext> updateMyProfileImage(String profileImageUrl);

  /// Uploads a binary profile image at [filePath] for the authenticated user.
  Future<UserProfileContext> uploadMyProfileImage(String filePath);

  /// Looks up a unified profile by [documentNumber].
  Future<UnifiedProfileLookup> lookupProfileByDocument(String documentNumber);

  /// Creates an owner profile for [userId].
  Future<OwnerProfile> createOwnerProfile({
    required String userId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  });

  /// Updates an owner profile identified by [ownerId].
  Future<OwnerProfile> updateOwnerProfile({
    required String ownerId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  });

  /// Creates an employee profile for [userId].
  Future<EmployeeProfile> createEmployeeProfile({
    required String userId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  });

  /// Updates an employee profile identified by [employeeId].
  Future<EmployeeProfile> updateEmployeeProfile({
    required String employeeId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  });

  // Operating Hours & Availability
  /// Lists the default weekly schedule for [workshopId].
  Future<List<OperatingHoursDay>> getWorkshopOperatingHours(String workshopId);

  /// Replaces the default weekly schedule for [workshopId].
  Future<List<OperatingHoursDay>> replaceWorkshopOperatingHours({
    required String workshopId,
    required List<OperatingHoursDay> schedule,
  });

  /// Lists the effective weekly schedule for [branchId].
  Future<List<OperatingHoursDay>> getBranchOperatingHours(String branchId);

  /// Overrides the weekly schedule for [branchId].
  Future<List<OperatingHoursDay>> replaceBranchOperatingHours({
    required String branchId,
    required List<OperatingHoursDay> schedule,
  });

  /// Resets [branchId] operating hours back to the parent workshop schedule.
  Future<void> resetBranchOperatingHours(String branchId);

  /// Lists operating hour exceptions for [workshopId].
  Future<List<OperatingHoursException>> getWorkshopExceptions(
    String workshopId,
  );

  /// Creates an operating hour exception for [workshopId].
  Future<OperatingHoursException> createWorkshopException({
    required String workshopId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  });

  /// Deletes [exceptionId] from [workshopId].
  Future<void> deleteWorkshopException({
    required String workshopId,
    required String exceptionId,
  });

  /// Lists operating hour exceptions for [branchId].
  Future<List<OperatingHoursException>> getBranchExceptions(String branchId);

  /// Creates an operating hour exception for [branchId].
  Future<OperatingHoursException> createBranchException({
    required String branchId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  });

  /// Deletes [exceptionId] from [branchId].
  Future<void> deleteBranchException({
    required String branchId,
    required String exceptionId,
  });

  /// Resolves the effective availability of [branchId] for [date] (`YYYY-MM-DD`).
  Future<EffectiveAvailability> getBranchAvailability({
    required String branchId,
    required String date,
  });
}
