import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/core/application/core_application.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';

/// Presentation ViewModel managing the authenticated user's profile context
/// and session metadata.
class ProfileViewModel extends ChangeNotifier {
  final GetMyProfileContext _getMyProfileContext;
  final UploadMyProfileImage? _uploadMyProfileImage;
  final SessionStorage _sessionStorage;

  /// Creates a [ProfileViewModel].
  ProfileViewModel({
    required this._getMyProfileContext,
    this._uploadMyProfileImage,
    required this._sessionStorage,
  });

  /// Whether profile data is currently loading.
  bool isLoading = false;

  /// Latest error message, if any.
  String? errorMessage;

  /// Loaded unified profile context.
  UserProfileContext? profileContext;

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage.activeBranchId ?? '';

  /// Active branch display name from [SessionStorage].
  String get activeBranchName => _sessionStorage.activeBranchName ?? '';

  /// Active workshop identifier from [SessionStorage].
  String get activeWorkshopId => _sessionStorage.activeWorkshopId ?? '';

  /// Signed-in user email from [SessionStorage].
  String get email => _sessionStorage.username ?? '';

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
    final customerName = ctx?.customer?['fullName']?.toString();
    if (customerName != null && customerName.isNotEmpty) {
      return customerName;
    }
    return email.isNotEmpty ? email : 'DriveOS User';
  }

  /// Resolved contact phone number, if present.
  String? get phone =>
      profileContext?.owner?.phone ??
      profileContext?.employee?.phone ??
      profileContext?.customer?['phone']?.toString();

  /// Resolved avatar image URL, if present.
  String? get profileImageUrl =>
      profileContext?.owner?.profileImageUrl ??
      profileContext?.customer?['profileImageUrl']?.toString();

  /// Loads the unified profile context.
  Future<void> init() => refresh();

  /// Refreshes the unified profile context from DriveOS Core.
  Future<void> refresh() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      profileContext = await _getMyProfileContext();
      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  /// Uploads a new profile photo at [filePath].
  Future<bool> uploadProfileImage(String filePath) async {
    if (_uploadMyProfileImage == null) return false;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      profileContext = await _uploadMyProfileImage(filePath);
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
}
