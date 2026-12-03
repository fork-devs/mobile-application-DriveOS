import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';

/// Use case managing workshop/branch weekly operating schedules, holiday
/// exceptions, and daily availability checks.
class ManageOperatingHours {
  final CoreRepository _repository;

  /// Creates a [ManageOperatingHours] use case.
  const ManageOperatingHours(this._repository);

  /// Lists default weekly operating hours for [workshopId].
  Future<List<OperatingHoursDay>> getWorkshopOperatingHours(
    String workshopId,
  ) =>
      _repository.getWorkshopOperatingHours(workshopId);

  /// Replaces the weekly operating hours for [workshopId].
  Future<List<OperatingHoursDay>> replaceWorkshopOperatingHours({
    required String workshopId,
    required List<OperatingHoursDay> schedule,
  }) =>
      _repository.replaceWorkshopOperatingHours(
        workshopId: workshopId,
        schedule: schedule,
      );

  /// Lists effective weekly operating hours for [branchId].
  Future<List<OperatingHoursDay>> getBranchOperatingHours(String branchId) =>
      _repository.getBranchOperatingHours(branchId);

  /// Overrides weekly operating hours for [branchId].
  Future<List<OperatingHoursDay>> replaceBranchOperatingHours({
    required String branchId,
    required List<OperatingHoursDay> schedule,
  }) =>
      _repository.replaceBranchOperatingHours(
        branchId: branchId,
        schedule: schedule,
      );

  /// Resets [branchId] operating hours back to the parent workshop schedule.
  Future<void> resetBranchOperatingHours(String branchId) =>
      _repository.resetBranchOperatingHours(branchId);

  /// Lists operating hour exceptions for [workshopId].
  Future<List<OperatingHoursException>> getWorkshopExceptions(
    String workshopId,
  ) =>
      _repository.getWorkshopExceptions(workshopId);

  /// Adds an operating hour exception for [workshopId].
  Future<OperatingHoursException> createWorkshopException({
    required String workshopId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  }) =>
      _repository.createWorkshopException(
        workshopId: workshopId,
        date: date,
        closed: closed,
        openTime: openTime,
        closeTime: closeTime,
        reason: reason?.trim(),
      );

  /// Deletes [exceptionId] from [workshopId].
  Future<void> deleteWorkshopException({
    required String workshopId,
    required String exceptionId,
  }) =>
      _repository.deleteWorkshopException(
        workshopId: workshopId,
        exceptionId: exceptionId,
      );

  /// Lists operating hour exceptions for [branchId].
  Future<List<OperatingHoursException>> getBranchExceptions(String branchId) =>
      _repository.getBranchExceptions(branchId);

  /// Adds an operating hour exception for [branchId].
  Future<OperatingHoursException> createBranchException({
    required String branchId,
    required String date,
    required bool closed,
    String? openTime,
    String? closeTime,
    String? reason,
  }) =>
      _repository.createBranchException(
        branchId: branchId,
        date: date,
        closed: closed,
        openTime: openTime,
        closeTime: closeTime,
        reason: reason?.trim(),
      );

  /// Deletes [exceptionId] from [branchId].
  Future<void> deleteBranchException({
    required String branchId,
    required String exceptionId,
  }) =>
      _repository.deleteBranchException(
        branchId: branchId,
        exceptionId: exceptionId,
      );

  /// Resolves effective availability of [branchId] on [date] (`YYYY-MM-DD`).
  Future<EffectiveAvailability> getBranchAvailability({
    required String branchId,
    required String date,
  }) =>
      _repository.getBranchAvailability(branchId: branchId, date: date);
}
