import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/security/biometric_auth_service.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/application/auth_application.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/controllers/profile_view_model.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_logout_sheet.dart';

/// Unified user profile screen displaying live backend identity, branch
/// context, workshop settings, biometric security, and sign-out actions.
class ProfilePage extends StatefulWidget {
  /// Optional injected [ProfileViewModel] for testing.
  final ProfileViewModel? viewModel;

  /// Creates a [ProfilePage].
  const ProfilePage({super.key, this.viewModel});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final ProfileViewModel _viewModel;
  final ImagePicker _imagePicker = ImagePicker();
  BiometricCapability _biometricCapability = BiometricCapability.none;
  bool _biometricEnabled = false;

  bool get _hasEnrolledBiometrics =>
      _biometricCapability == BiometricCapability.fingerprintOnly ||
      _biometricCapability == BiometricCapability.faceOnly ||
      _biometricCapability == BiometricCapability.both;

  IconData get _biometricIcon => switch (_biometricCapability) {
    BiometricCapability.faceOnly => Icons.face_rounded,
    _ => Icons.fingerprint_rounded,
  };

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<ProfileViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.init();
      _loadBiometricState();
    });
  }

  Future<void> _loadBiometricState() async {
    if (!getIt.isRegistered<BiometricAuthService>() ||
        !getIt.isRegistered<SessionStorage>()) {
      return;
    }
    final userId = getIt<SessionStorage>().userId ?? '';
    if (userId.isEmpty) return;

    final biometric = getIt<BiometricAuthService>();
    final capability = await biometric.getCapability();
    final hasBiometric =
        capability == BiometricCapability.fingerprintOnly ||
        capability == BiometricCapability.faceOnly ||
        capability == BiometricCapability.both;
    final enabled = hasBiometric
        ? await biometric.isBiometricEnabledForUser(userId)
        : false;
    if (!mounted) return;
    setState(() {
      _biometricCapability = capability;
      _biometricEnabled = enabled;
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    if (!getIt.isRegistered<BiometricAuthService>() ||
        !getIt.isRegistered<SessionStorage>()) {
      return;
    }
    final userId = getIt<SessionStorage>().userId ?? '';
    if (userId.isEmpty) return;

    final biometric = getIt<BiometricAuthService>();
    if (value) {
      final reason = switch (_biometricCapability) {
        BiometricCapability.fingerprintOnly =>
          'Confirm your fingerprint to enable quick unlock',
        BiometricCapability.faceOnly =>
          'Confirm face recognition to enable quick unlock',
        _ => 'Confirm your biometrics to enable quick unlock',
      };
      final result = await biometric.authenticate(reason: reason);
      if (!mounted) return;
      if (!result.isSuccess) {
        DriveOSToast.show(
          context,
          result.message ??
              AppLocalizations.of(context).translate('biometric_error_toast'),
          type: DriveOSToastType.warning,
        );
        return;
      }
    }

    await biometric.setBiometricEnabled(userId, value);
    if (!mounted) return;
    setState(() => _biometricEnabled = value);
    final loc = AppLocalizations.of(context);
    DriveOSToast.show(
      context,
      value
          ? loc.translate('biometric_enabled_toast')
          : loc.translate('biometric_disabled_toast'),
      type: DriveOSToastType.success,
    );
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final ok = await _viewModel.uploadProfileImage(picked.path);
      if (!mounted) return;

      DriveOSToast.show(
        context,
        ok
            ? 'Profile photo updated.'
            : (_viewModel.errorMessage ?? 'Could not update profile photo.'),
        type: ok ? DriveOSToastType.success : DriveOSToastType.error,
      );
    } catch (e) {
      if (!mounted) return;
      DriveOSToast.show(
        context,
        'Could not select image: $e',
        type: DriveOSToastType.error,
      );
    }
  }

  void _showAvatarSourceSheet() {
    if (_viewModel.isUploadingImage) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_outlined,
                  color: DriveOSColors.primaryBlue,
                ),
                title: const Text('Take photo'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickAndUploadAvatar(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: DriveOSColors.primaryBlue,
                ),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickAndUploadAvatar(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDriveOSLogoutSheet(context);
    if (!confirmed) return;

    if (getIt.isRegistered<Logout>()) {
      await getIt<Logout>()();
    } else if (getIt.isRegistered<SessionStorage>()) {
      await getIt<SessionStorage>().clearSession();
    }
    if (mounted) {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final scope = RoleRouter.resolveScopeOrNull(vm.roles);
        final isAdmin = scope == MobileRoleScope.workshopAdmin;
        final isStaff = scope == MobileRoleScope.technician;

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('profile_title'),
              subtitle: vm.roleDisplay,
              showBackButton: true,
            ),
            body: DriveOSContentTransition(
              child: vm.isLoading && vm.profileContext == null && vm.email.isEmpty
                  ? const DriveOSSkeletonDetail(
                      key: ValueKey('profile_skeleton'),
                    )
                  : DriveOSPullToRefresh(
                      key: const ValueKey('profile_content'),
                      skeleton: const DriveOSSkeletonDetail(),
                      onRefresh: vm.refresh,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (vm.errorMessage != null) ...[
                              AuthErrorBanner(message: vm.errorMessage!),
                              const SizedBox(height: 12),
                            ],

                            // Identity Hero Card
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF0F172A),
                                    DriveOSColors.primaryBlue,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                children: [
                                  GestureDetector(
                                    key: const Key('profile_avatar_button'),
                                    onTap: _showAvatarSourceSheet,
                                    child: Stack(
                                      alignment: Alignment.bottomRight,
                                      children: [
                                        CircleAvatar(
                                          radius: 36,
                                          backgroundColor: Colors.white
                                              .withAlpha(30),
                                          backgroundImage:
                                              vm.profileImageUrl != null &&
                                                  vm.profileImageUrl!.isNotEmpty
                                              ? NetworkImage(
                                                  vm.profileImageUrl!,
                                                )
                                              : null,
                                          child: vm.isUploadingImage
                                              ? const SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2.2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : (vm.profileImageUrl == null ||
                                                      vm.profileImageUrl!.isEmpty
                                                  ? Text(
                                                      vm.displayName.isNotEmpty
                                                          ? vm.displayName[0]
                                                              .toUpperCase()
                                                          : 'U',
                                                      style: const TextStyle(
                                                        fontSize: 28,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: Colors.white,
                                                      ),
                                                    )
                                                  : null),
                                        ),
                                        Container(
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: DriveOSColors.primaryBlue,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.camera_alt_rounded,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    vm.displayName,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  if (vm.email.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      vm.email,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withAlpha(24),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withAlpha(55),
                                      ),
                                    ),
                                    child: Text(
                                      vm.roleDisplay,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Personal Info Card
                            _ProfileSectionCard(
                              icon: Icons.badge_outlined,
                              title: 'Personal Info',
                              children: [
                                _InfoRow(
                                  label: 'Document',
                                  value: vm.documentDisplay,
                                ),
                                const SizedBox(height: 10),
                                _InfoRow(
                                  label: 'Phone',
                                  value: vm.phoneDisplay,
                                ),
                                const SizedBox(height: 10),
                                _InfoRow(
                                  label: 'Email',
                                  value: vm.email.isNotEmpty ? vm.email : '—',
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Branch & Role Context Card
                            if (isAdmin || isStaff) ...[
                              _ProfileSectionCard(
                                icon: isAdmin
                                    ? Icons.business_outlined
                                    : Icons.storefront_outlined,
                                title: isAdmin
                                    ? 'Active Branch'
                                    : 'Assigned Branch',
                                children: [
                                  _InfoRow(
                                    label: 'Branch',
                                    value: vm.activeBranchName.isNotEmpty
                                        ? vm.activeBranchName
                                        : '—',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Workshop Settings Card (Admin only)
                            if (isAdmin && vm.activeBranchId.isNotEmpty) ...[
                              _ProfileSectionCard(
                                icon: Icons.tune_rounded,
                                title: 'Workshop Settings',
                                children: [
                                  _SettingsActionTile(
                                    icon: Icons.design_services_outlined,
                                    title: loc.translate(
                                      'services_catalog_title',
                                    ),
                                    subtitle: loc.translate(
                                      'services_catalog_subtitle',
                                    ),
                                    onTap: () => context.push(
                                      '/services-catalog?branchId=${vm.activeBranchId}',
                                    ),
                                  ),
                                  const Divider(
                                    height: 16,
                                    color: Color(0xFFF1F5F9),
                                  ),
                                  _SettingsActionTile(
                                    icon: Icons.storefront_outlined,
                                    title: 'Workshop Branches',
                                    subtitle:
                                        'Switch or manage active workshop branch',
                                    onTap: () => context.push('/branches'),
                                  ),
                                  const Divider(
                                    height: 16,
                                    color: Color(0xFFF1F5F9),
                                  ),
                                  _SettingsActionTile(
                                    key: const Key('tile_operating_hours'),
                                    icon: Icons.schedule_outlined,
                                    title: loc.translate(
                                      'operating_hours_title',
                                    ),
                                    subtitle: loc.translate(
                                      'operating_hours_subtitle',
                                    ),
                                    onTap: () => context.push(
                                      '/operating-hours?branchId=${vm.activeBranchId}'
                                      '&workshopId=${vm.activeWorkshopId}',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Security Card
                            if (_hasEnrolledBiometrics) ...[
                              _ProfileSectionCard(
                                icon: _biometricIcon,
                                title: loc.translate('security_section'),
                                children: [
                                  SwitchListTile.adaptive(
                                    contentPadding: EdgeInsets.zero,
                                    activeThumbColor: DriveOSColors.primaryBlue,
                                    title: Text(
                                      switch (_biometricCapability) {
                                        BiometricCapability.fingerprintOnly =>
                                          loc.translate(
                                            'biometric_fingerprint_title',
                                          ),
                                        BiometricCapability.faceOnly =>
                                          loc.translate('biometric_face_title'),
                                        BiometricCapability.both =>
                                          loc.translate('biometric_both_title'),
                                        _ => loc.translate(
                                          'biometric_default_title',
                                        ),
                                      },
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: DriveOSColors.graphiteText,
                                      ),
                                    ),
                                    subtitle: Text(
                                      loc.translate('biometric_subtitle'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                    value: _biometricEnabled,
                                    onChanged: _toggleBiometric,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Language Card
                            _ProfileSectionCard(
                              icon: Icons.translate_rounded,
                              title: loc.translate('language_label'),
                              children: [
                                ValueListenableBuilder<Locale>(
                                  valueListenable: appLocaleNotifier,
                                  builder: (context, locale, _) {
                                    final isSpanish =
                                        locale.languageCode == 'es';
                                    return Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        ChoiceChip(
                                          label: const Text('Español (PE)'),
                                          selected: isSpanish,
                                          selectedColor: DriveOSColors
                                              .primaryBlue
                                              .withAlpha(24),
                                          onSelected: (selected) {
                                            if (!selected) return;
                                            appLocaleNotifier.value =
                                                const Locale('es', 'PE');
                                            if (getIt.isRegistered<
                                                SessionStorage>()) {
                                              getIt<SessionStorage>()
                                                  .saveLocale('es');
                                            }
                                          },
                                        ),
                                        ChoiceChip(
                                          label: const Text('English (US)'),
                                          selected: !isSpanish,
                                          selectedColor: DriveOSColors
                                              .primaryBlue
                                              .withAlpha(24),
                                          onSelected: (selected) {
                                            if (!selected) return;
                                            appLocaleNotifier.value =
                                                const Locale('en', 'US');
                                            if (getIt.isRegistered<
                                                SessionStorage>()) {
                                              getIt<SessionStorage>()
                                                  .saveLocale('en');
                                            }
                                          },
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),

                            // Soft Crimson Logout button
                            SizedBox(
                              height: 50,
                              child: OutlinedButton.icon(
                                key: const Key('btn_profile_sign_out'),
                                onPressed: _handleLogout,
                                icon: const Icon(
                                  Icons.logout_rounded,
                                  size: 19,
                                  color: DriveOSColors.severityCrimson,
                                ),
                                label: Text(
                                  loc.translate('sign_out'),
                                  style: const TextStyle(
                                    color: DriveOSColors.severityCrimson,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: DriveOSColors.severityCrimson
                                      .withAlpha(12),
                                  side: BorderSide(
                                    color: DriveOSColors.severityCrimson
                                        .withAlpha(80),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileSectionCard extends StatelessWidget {
  const _ProfileSectionCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DriveOSColors.borderSlate),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: DriveOSColors.primaryBlue),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: DriveOSColors.graphiteText,
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsActionTile extends StatelessWidget {
  const _SettingsActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: DriveOSColors.primaryBlue.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: DriveOSColors.primaryBlue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: DriveOSColors.graphiteText,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}
