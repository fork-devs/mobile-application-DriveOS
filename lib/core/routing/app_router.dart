import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/auth/presentation/controllers/forgot_password_view_model.dart';
import 'package:mobile_application_driveos/features/auth/presentation/controllers/login_view_model.dart';
import 'package:mobile_application_driveos/features/auth/presentation/controllers/register_view_model.dart';
import 'package:mobile_application_driveos/features/auth/presentation/views/biometric_lock_page.dart';
import 'package:mobile_application_driveos/features/auth/presentation/views/forgot_password_page.dart';
import 'package:mobile_application_driveos/features/auth/presentation/views/login_page.dart';
import 'package:mobile_application_driveos/features/auth/presentation/views/register_page.dart';
import 'package:mobile_application_driveos/features/billing/presentation/views/billing_dashboard_page.dart';
import 'package:mobile_application_driveos/features/core/presentation/views/branch_selection_page.dart';
import 'package:mobile_application_driveos/features/core/presentation/views/operating_hours_page.dart';
import 'package:mobile_application_driveos/features/core/presentation/views/profile_page.dart';
import 'package:mobile_application_driveos/features/customer/presentation/views/customer_home_page.dart';
import 'package:mobile_application_driveos/features/fleet/presentation/views/customer_directory_page.dart';
import 'package:mobile_application_driveos/features/main/presentation/main_page.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/services_catalog_page.dart';

/// Builds the declarative [GoRouter] configuration for DriveOS Mobile.
class AppRouter {
  AppRouter._();

  /// Creates the application [GoRouter] using [sessionStorage] for redirects.
  static GoRouter create(SessionStorage sessionStorage) {
    final initialLocation = RoleRouter.resolveInitialRoute(
      sessionStorage,
      preferActiveBranch: true,
    );

    return GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) =>
              LoginPage(viewModel: getIt<LoginViewModel>()),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) =>
              RegisterPage(viewModel: getIt<RegisterViewModel>()),
        ),
        GoRoute(
          path: '/forgot-password',
          builder: (context, state) =>
              ForgotPasswordPage(viewModel: getIt<ForgotPasswordViewModel>()),
        ),
        GoRoute(
          path: '/branches',
          builder: (context, state) => const BranchSelectionPage(),
        ),
        GoRoute(
          path: '/main',
          builder: (context, state) => const MainPage(),
        ),
        GoRoute(
          path: '/customer',
          builder: (context, state) => const CustomerHomePage(),
        ),
        GoRoute(
          path: '/profile',
          pageBuilder: (context, state) => _slideFadePage(
            state: state,
            child: const ProfilePage(),
          ),
        ),
        GoRoute(
          path: '/operating-hours',
          pageBuilder: (context, state) => _slideFadePage(
            state: state,
            child: OperatingHoursPage(
              branchId: state.uri.queryParameters['branchId'] ?? '',
              workshopId: state.uri.queryParameters['workshopId'],
            ),
          ),
        ),
        GoRoute(
          path: '/billing',
          pageBuilder: (context, state) => _slideFadePage(
            state: state,
            child: const BillingDashboardPage(),
          ),
        ),
        GoRoute(
          path: '/services-catalog',
          pageBuilder: (context, state) => _slideFadePage(
            state: state,
            child: ServicesCatalogPage(
              branchId: state.uri.queryParameters['branchId'],
            ),
          ),
        ),
        GoRoute(
          path: '/biometric-lock',
          pageBuilder: (context, state) => _slideFadePage(
            state: state,
            child: const BiometricLockPage(),
          ),
        ),
        GoRoute(
          path: '/customer-directory',
          pageBuilder: (context, state) => _slideFadePage(
            state: state,
            child: const CustomerDirectoryPage(),
          ),
        ),
      ],
    );
  }

  static CustomTransitionPage<void> _slideFadePage({
    required GoRouterState state,
    required Widget child,
  }) {
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 190),
      child: child,
      transitionsBuilder: (context, animation, _, pageChild) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(curved),
            child: pageChild,
          ),
        );
      },
    );
  }
}
