import 'package:mobile_application_driveos/core/domain/event/domain_event.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event_bus.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/core/infrastructure/remote/branch_api.dart';
import 'package:mobile_application_driveos/features/core/infrastructure/remote/profile_api.dart';
import 'package:mobile_application_driveos/features/core/infrastructure/remote/workshop_api.dart';

/// Concrete [CoreRepository] coordinating tenant APIs, [SessionStorage],
/// and [DomainEventBus] events.
class CoreRepositoryImpl implements CoreRepository {
  final WorkshopApi _workshopApi;
  final BranchApi _branchApi;
  final ProfileApi _profileApi;
  final SessionStorage _sessionStorage;
  final DomainEventBus _eventBus;

  /// Creates a [CoreRepositoryImpl].
  const CoreRepositoryImpl({
    required this._workshopApi,
    required this._branchApi,
    required this._profileApi,
    required this._sessionStorage,
    required this._eventBus,
  });

  @override
  Future<List<Workshop>> getWorkshopsByOwner(String ownerId) async {
    final dtos = await _workshopApi.getWorkshopsByOwner(ownerId);
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<Workshop> getWorkshopById(String workshopId) async {
    final dto = await _workshopApi.getWorkshopById(workshopId);
    return dto.toDomain();
  }

  @override
  Future<Workshop> createWorkshop({
    required String ownerId,
    required String businessName,
    required String brandName,
    required String taxId,
    int mileageIntervalConfig = 5000,
  }) async {
    final dto = await _workshopApi.createWorkshop(
      ownerId: ownerId,
      businessName: businessName,
      brandName: brandName,
      taxId: taxId,
      mileageIntervalConfig: mileageIntervalConfig,
    );
    return dto.toDomain();
  }

  @override
  Future<Workshop> updateWorkshop({
    required String workshopId,
    required String businessName,
    required String brandName,
    required String taxId,
    int mileageIntervalConfig = 5000,
  }) async {
    final dto = await _workshopApi.updateWorkshop(
      workshopId: workshopId,
      businessName: businessName,
      brandName: brandName,
      taxId: taxId,
      mileageIntervalConfig: mileageIntervalConfig,
    );
    return dto.toDomain();
  }

  @override
  Future<List<Branch>> getBranchesByWorkshop(String workshopId) async {
    final dtos = await _branchApi.getBranchesByWorkshop(workshopId);
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<List<CustomerBranchCatalogItem>> getBranchCatalog({
    String? workshopId,
  }) async {
    try {
      final dtos = await _branchApi.getBranchesCatalog(workshopId: workshopId);
      if (dtos.isNotEmpty) {
        return dtos.map((dto) => dto.toDomain()).toList();
      }
    } catch (_) {}

    final branches = await _branchApi.getBranchesByWorkshop(workshopId);
    return branches
        .map(
          (b) => CustomerBranchCatalogItem(
            branchId: b.id,
            workshopId: b.workshopId,
            workshopBrandName: b.name,
            workshopBusinessName: b.name,
            branchCode: b.code,
            branchName: b.name,
            address: b.address,
            phone: b.phone,
            coverImageUrl: b.bannerImageUrl,
            latitude: b.latitude,
            longitude: b.longitude,
          ),
        )
        .toList();
  }

  @override
  Future<Branch> getBranchById(String branchId) async {
    final dto = await _branchApi.getBranchById(branchId);
    return dto.toDomain();
  }

  @override
  Future<Branch> createBranch({
    required String workshopId,
    required String code,
    required String name,
    required String address,
    required String phone,
    double? latitude,
    double? longitude,
  }) async {
    final dto = await _branchApi.createBranch(
      workshopId: workshopId,
      code: code,
      name: name,
      address: address,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
    );
    return dto.toDomain();
  }

  @override
  Future<Branch> updateBranch({
    required String branchId,
    required String code,
    required String name,
    required String address,
    required String phone,
    double? latitude,
    double? longitude,
  }) async {
    final dto = await _branchApi.updateBranch(
      branchId: branchId,
      code: code,
      name: name,
      address: address,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
    );
    return dto.toDomain();
  }

  @override
  Future<Branch> uploadBranchBanner({
    required String branchId,
    required String filePath,
  }) async {
    final dto = await _branchApi.uploadBranchBanner(
      branchId: branchId,
      filePath: filePath,
    );
    return dto.toDomain();
  }

  @override
  Future<void> selectActiveBranch({
    required String branchId,
    required String branchName,
    String? workshopId,
  }) async {
    await _sessionStorage.saveActiveBranch(
      branchId: branchId,
      branchName: branchName,
      workshopId: workshopId,
    );
    _eventBus.emit(
      ActiveBranchChangedEvent(
        branchId: branchId,
        branchName: branchName,
      ),
    );
  }

  @override
  Future<List<SubscriptionPlan>> getPlans() async {
    final dtos = await _branchApi.getPlans();
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<BranchSubscription> assignBranchSubscription({
    required String branchId,
    required String planId,
    required String billingCycle,
  }) async {
    final dto = await _branchApi.assignBranchSubscription(
      branchId: branchId,
      planId: planId,
      billingCycle: billingCycle,
    );
    return dto.toDomain();
  }

  @override
  Future<void> cancelBranchSubscription(String branchId) =>
      _branchApi.cancelBranchSubscription(branchId);

  @override
  Future<UserProfileContext> getMyProfileContext() async {
    final dto = await _profileApi.getMyProfileContext();
    return dto.toDomain();
  }

  @override
  Future<UserProfileContext> updateMyProfileImage(
    String profileImageUrl,
  ) async {
    final dto = await _profileApi.updateMyProfileImage(profileImageUrl);
    return dto.toDomain();
  }

  @override
  Future<UserProfileContext> uploadMyProfileImage(String filePath) async {
    final dto = await _profileApi.uploadMyProfileImage(filePath);
    return dto.toDomain();
  }

  @override
  Future<UnifiedProfileLookup> lookupProfileByDocument(
    String documentNumber,
  ) async {
    final dto = await _profileApi.lookupProfileByDocument(documentNumber);
    return dto.toDomain();
  }

  @override
  Future<OwnerProfile> createOwnerProfile({
    required String userId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  }) async {
    final dto = await _profileApi.createOwnerProfile(
      userId: userId,
      firstName: firstName,
      lastName: lastName,
      documentType: documentType,
      documentNumber: documentNumber,
      phone: phone,
    );
    return dto.toDomain();
  }

  @override
  Future<OwnerProfile> updateOwnerProfile({
    required String ownerId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  }) async {
    final dto = await _profileApi.updateOwnerProfile(
      ownerId: ownerId,
      firstName: firstName,
      lastName: lastName,
      documentType: documentType,
      documentNumber: documentNumber,
      phone: phone,
    );
    return dto.toDomain();
  }

  @override
  Future<EmployeeProfile> createEmployeeProfile({
    required String userId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  }) async {
    final dto = await _profileApi.createEmployeeProfile(
      userId: userId,
      firstName: firstName,
      lastName: lastName,
      documentType: documentType,
      documentNumber: documentNumber,
      phone: phone,
    );
    return dto.toDomain();
  }

  @override
  Future<EmployeeProfile> updateEmployeeProfile({
    required String employeeId,
    required String firstName,
    required String lastName,
    required String documentType,
    required String documentNumber,
    required String phone,
  }) async {
    final dto = await _profileApi.updateEmployeeProfile(
      employeeId: employeeId,
      firstName: firstName,
      lastName: lastName,
      documentType: documentType,
      documentNumber: documentNumber,
      phone: phone,
    );
    return dto.toDomain();
  }

  @override
  Future<List<OperatingHoursDay>> getWorkshopOperatingHours(
    String workshopId,
  ) async {
    final dtos = await _branchApi.getWorkshopOperatingHours(workshopId);
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<List<OperatingHoursDay>> replaceWorkshopOperatingHours({
    required String workshopId,
    required List<OperatingHoursDay> schedule,
  }) async {
    final dtos = await _branchApi.replaceWorkshopOperatingHours(
      workshopId: workshopId,
      schedule: schedule,
    );
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<List<OperatingHoursDay>> getBranchOperatingHours(
    String branchId,
  ) async {
    final dtos = await _branchApi.getBranchOperatingHours(branchId);
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<List<OperatingHoursDay>> replaceBranchOperatingHours({
    required String branchId,
    required List<OperatingHoursDay> schedule,
  }) async {
    final dtos = await _branchApi.replaceBranchOperatingHours(
      branchId: branchId,
      schedule: schedule,
    );
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<void> resetBranchOperatingHours(String branchId) =>
      _branchApi.resetBranchOperatingHours(branchId);

  @override
  Future<List<OperatingHoursException>> getWorkshopExceptions(
    String workshopId,
  ) async {
    final dtos = await _branchApi.getWorkshopExceptions(workshopId);
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<OperatingHoursException> createWorkshopException({
    required String workshopId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  }) async {
    final dto = await _branchApi.createWorkshopException(
      workshopId: workshopId,
      date: date,
      closed: closed,
      openTime: openTime,
      closeTime: closeTime,
      reason: reason,
    );
    return dto.toDomain();
  }

  @override
  Future<void> deleteWorkshopException({
    required String workshopId,
    required String exceptionId,
  }) =>
      _branchApi.deleteWorkshopException(
        workshopId: workshopId,
        exceptionId: exceptionId,
      );

  @override
  Future<List<OperatingHoursException>> getBranchExceptions(
    String branchId,
  ) async {
    final dtos = await _branchApi.getBranchExceptions(branchId);
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  @override
  Future<OperatingHoursException> createBranchException({
    required String branchId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  }) async {
    final dto = await _branchApi.createBranchException(
      branchId: branchId,
      date: date,
      closed: closed,
      openTime: openTime,
      closeTime: closeTime,
      reason: reason,
    );
    return dto.toDomain();
  }

  @override
  Future<void> deleteBranchException({
    required String branchId,
    required String exceptionId,
  }) =>
      _branchApi.deleteBranchException(
        branchId: branchId,
        exceptionId: exceptionId,
      );

  @override
  Future<EffectiveAvailability> getBranchAvailability({
    required String branchId,
    required String date,
  }) async {
    final dto = await _branchApi.getBranchAvailability(
      branchId: branchId,
      date: date,
    );
    return dto.toDomain();
  }
}
