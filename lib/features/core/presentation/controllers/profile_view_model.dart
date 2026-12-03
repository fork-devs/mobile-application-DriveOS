import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/network/branch_name_resolver.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/core/application/core_application.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';

/// Presentation ViewModel managing the authenticated user's profile context
/// and session metadata.
class ProfileViewModel extends ChangeNotifier {
  final GetMyProfileContext _getMyProfileContext;
  final UploadMyProfileImage? _uploadMyProfileImage;
  final GetBranchCatalog? _getBranchCatalog;
  final GetCustomers? _getCustomers;
  final SessionStorage _sessionStorage;

  /// Creates a [ProfileViewModel].
  ProfileViewModel({
    required this._getMyProfileContext,
    this._uploadMyProfileImage,
    this._getBranchCatalog,
    this._getCustomers,
    required this._sessionStorage,
  });

  /// Whether profile data is currently loading.
  bool isLoading = false;

  /// Whether a new avatar photo is currently uploading.
  bool isUploadingImage = false;

  /// Latest error message, if any.
  String? errorMessage;

  /// Loaded unified profile context.
  UserProfileContext? profileContext;

  /// Fleet customer profile loaded from `GET /api/v1/customers/me`.
  Customer? fleetCustomerProfile;

  /// Public workshop branches visible to customer accounts.
  List<CustomerBranchCatalogItem> customerBranches = const [];

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage.activeBranchId ?? '';

  /// Active branch display name from [SessionStorage].
  String get activeBranchName => _sessionStorage.activeBranchName ?? '';

  /// Active workshop identifier from [SessionStorage].
  String get activeWorkshopId => _sessionStorage.activeWorkshopId ?? '';

  /// Signed-in user email from [SessionStorage].
  String get email => _sessionStorage.email ?? '';

  /// Signed-in user role codes.
  List<String> get roles =>
      profileContext?.roles ?? _sessionStorage.roles;

  /// Resolved display name from owner, employee, or customer profile.
  String get displayName {
    final ctx = profileContext;
    if (ctx?.owner != null) {
      return '${ctx!.owner!.firstName} ${ctx.owner!.lastName}'.trim();
    }
    if (ctx?.employee != null) {
      return '${ctx!.employee!.firstName} ${ctx.employee!.lastName}'.trim();
    }
    final cust = ctx?.customer;
    if (cust != null) {
      final first = cust['firstName']?.toString().trim() ?? '';
      final last = cust['lastName']?.toString().trim() ?? '';
      final combined = '$first $last'.trim();
      if (combined.isNotEmpty) return combined;
      final business = cust['businessName']?.toString().trim() ?? '';
      if (business.isNotEmpty) return business;
      final fullName = cust['fullName']?.toString().trim() ?? '';
      if (fullName.isNotEmpty) return fullName;
      final name = cust['name']?.toString().trim() ?? '';
      if (name.isNotEmpty) return name;
    }
    if (fleetCustomerProfile != null &&
        fleetCustomerProfile!.fullName.trim().isNotEmpty) {
      return fleetCustomerProfile!.fullName.trim();
    }
    return email.isNotEmpty ? email : 'DriveOS User';
  }

  /// Resolved contact phone number, if present.
  String? get phone =>
      profileContext?.owner?.phone ??
      profileContext?.employee?.phone ??
      profileContext?.customer?['phone']?.toString() ??
      fleetCustomerProfile?.phone;

  /// Resolved avatar image URL, if present.
  String? get profileImageUrl =>
      profileContext?.owner?.profileImageUrl ??
      profileContext?.employee?.profileImageUrl ??
      profileContext?.customer?['profileImageUrl']?.toString();

  /// Formatted identity document label for display.
  String get documentDisplay {
    final owner = profileContext?.owner;
    if (owner != null && owner.documentNumber.isNotEmpty) {
      return '${owner.documentType}: ${owner.documentNumber}';
    }
    final employee = profileContext?.employee;
    if (employee != null && employee.documentNumber.isNotEmpty) {
      return '${employee.documentType}: ${employee.documentNumber}';
    }
    final cust = profileContext?.customer;
    final docNum =
        (cust?['documentNumber'] ?? cust?['docNumber'])?.toString().trim() ??
        '';
    if (docNum.isNotEmpty) {
      final docType =
          (cust?['documentType'] ?? cust?['docType'])?.toString().trim() ??
          'DNI';
      return '$docType: $docNum';
    }
    if (fleetCustomerProfile != null &&
        fleetCustomerProfile!.docNumber.trim().isNotEmpty) {
      return '${fleetCustomerProfile!.docType}: ${fleetCustomerProfile!.docNumber}';
    }
    return '—';
  }

  /// Formatted contact phone label for display.
  String get phoneDisplay =>
      (phone != null && phone!.trim().isNotEmpty) ? phone!.trim() : '—';

  /// Human-readable display label for the signed-in user's primary role.
  String get roleDisplay {
    final normalized = roles
        .map((r) => r.toUpperCase().replaceFirst('ROLE_', '').trim())
        .where((r) => r.isNotEmpty)
        .toSet();
    if (normalized.contains('SUPERADMIN') ||
        normalized.contains('WORKSHOP_ADMIN') ||
        normalized.contains('ADMIN_TALLER') ||
        normalized.contains('OWNER')) {
      return 'Workshop Admin';
    }
    if (normalized.contains('SERVICE_ADVISOR') ||
        normalized.contains('ASESOR')) {
      return 'Service Advisor';
    }
    if (normalized.contains('TECHNICIAN') || normalized.contains('MECANICO')) {
      return 'Technician';
    }
    if (normalized.contains('CUSTOMER') || normalized.contains('CLIENTE')) {
      return 'Customer';
    }
    if (normalized.isEmpty) return 'DriveOS User';
    return normalized.first
        .split('_')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0]}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  /// Loads the unified profile context.
  Future<void> init() => refresh();

  /// Refreshes the unified profile context from DriveOS Core.
  Future<void> refresh() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      profileContext = await _getMyProfileContext();
      DriveOSProfileAvatarStore.setImageUrl(profileImageUrl);
      await _ensureBranchContext();
      if (roleDisplay == 'Customer') {
        if (_getBranchCatalog != null) {
          customerBranches = await _getBranchCatalog().catchError(
            (_) => <CustomerBranchCatalogItem>[],
          );
        }
        if (_getCustomers != null) {
          try {
            fleetCustomerProfile = await _getCustomers.me();
          } catch (_) {}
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

  Future<void> _ensureBranchContext() async {
    var branchId = _sessionStorage.activeBranchId ?? '';
    final currentName = _sessionStorage.activeBranchName ?? '';
    if (branchId.isEmpty && profileContext?.owner == null) {
      branchId =
          await resolveEmployeeBranchId(
            employeeId: profileContext?.employee?.id,
          ) ??
          '';
    }
    if (branchId.isEmpty) return;
    if (currentName.isNotEmpty && currentName != 'Assigned Branch') return;

    final resolvedName = await resolveBranchDisplayName(branchId);
    if (resolvedName != null && resolvedName.isNotEmpty) {
      await _sessionStorage.saveActiveBranch(
        branchId: branchId,
        branchName: resolvedName,
      );
    }
  }

  /// Uploads a new profile photo at [filePath].
  Future<bool> uploadProfileImage(String filePath) async {
    if (_uploadMyProfileImage == null) return false;
    isUploadingImage = true;
    errorMessage = null;
    notifyListeners();

    try {
      profileContext = await _uploadMyProfileImage(filePath);
      DriveOSProfileAvatarStore.setImageUrl(profileImageUrl);
      isUploadingImage = false;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isUploadingImage = false;
      notifyListeners();
      return false;
    }
  }
}
