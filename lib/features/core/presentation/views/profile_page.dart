import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/auth/application/auth_application.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/controllers/profile_view_model.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_logout_sheet.dart';

/// Unified user profile screen displaying live backend identity, active
/// branch context, operating hours access, and language/sign-out actions.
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

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<ProfileViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.init();
    });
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

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('profile_title'),
              showBackButton: true,
            ),
            body: DriveOSContentTransition(
              child: vm.isLoading && vm.profileContext == null
                  ? const DriveOSSkeletonDetail(
                      key: ValueKey('profile_skeleton'),
                    )
                  : DriveOSPullToRefresh(
                      key: const ValueKey('profile_content'),
                      skeleton: const DriveOSSkeletonDetail(),
                      onRefresh: vm.refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                        children: [
                          if (vm.errorMessage != null)
                            AuthErrorBanner(message: vm.errorMessage!),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border:
                                  Border.all(color: DriveOSColors.borderSlate),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: DriveOSColors.primaryBlue
                                      .withValues(alpha: 0.12),
                                  backgroundImage:
                                      vm.profileImageUrl != null &&
                                              vm.profileImageUrl!.isNotEmpty
                                          ? NetworkImage(vm.profileImageUrl!)
                                          : null,
                                  child: vm.profileImageUrl == null ||
                                          vm.profileImageUrl!.isEmpty
                                      ? const Icon(
                                          Icons.person_rounded,
                                          size: 28,
                                          color: DriveOSColors.primaryBlue,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        vm.displayName,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          color: DriveOSColors.graphiteText,
                                        ),
                                      ),
                                      if (vm.email.isNotEmpty)
                                        Text(
                                          vm.email,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: DriveOSColors.graphiteText
                                                .withValues(alpha: 0.68),
                                          ),
                                        ),
                                      if (vm.phone != null &&
                                          vm.phone!.isNotEmpty)
                                        Text(
                                          vm.phone!,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: DriveOSColors.graphiteText
                                                .withValues(alpha: 0.62),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (isAdmin && vm.activeBranchId.isNotEmpty) ...[
                            ListTile(
                              key: const Key('tile_operating_hours'),
                              tileColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: const BorderSide(
                                  color: DriveOSColors.borderSlate,
                                ),
                              ),
                              leading: const Icon(
                                Icons.schedule_rounded,
                                color: DriveOSColors.primaryBlue,
                              ),
                              title: Text(
                                loc.translate('operating_hours_title'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                loc.translate('operating_hours_subtitle'),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => context.push(
                                '/operating-hours?branchId=${vm.activeBranchId}'
                                '&workshopId=${vm.activeWorkshopId}',
                              ),
                            ),
                            const SizedBox(height: 12),
                            ListTile(
                              tileColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: const BorderSide(
                                  color: DriveOSColors.borderSlate,
                                ),
                              ),
                              leading: const Icon(
                                Icons.home_repair_service_outlined,
                                color: DriveOSColors.primaryBlue,
                              ),
                              title: Text(
                                loc.translate('services_catalog_title'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                loc.translate('services_catalog_subtitle'),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => context.push(
                                '/services-catalog?branchId=${vm.activeBranchId}',
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          ValueListenableBuilder<Locale>(
                            valueListenable: appLocaleNotifier,
                            builder: (context, locale, _) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: DriveOSColors.borderSlate,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    loc.translate('language_label'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  SegmentedButton<String>(
                                    segments: const [
                                      ButtonSegment<String>(
                                        value: 'es',
                                        label: Text('ES'),
                                      ),
                                      ButtonSegment<String>(
                                        value: 'en',
                                        label: Text('EN'),
                                      ),
                                    ],
                                    selected: {locale.languageCode},
                                    onSelectionChanged: (sel) {
                                      final code = sel.first;
                                      appLocaleNotifier.value = Locale(code);
                                      if (getIt.isRegistered<SessionStorage>()) {
                                        getIt<SessionStorage>()
                                            .saveLocale(code);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            key: const Key('btn_profile_sign_out'),
                            onPressed: _handleLogout,
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: DriveOSColors.severityCrimson,
                            ),
                            label: Text(
                              loc.translate('sign_out'),
                              style: const TextStyle(
                                color: DriveOSColors.severityCrimson,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}
