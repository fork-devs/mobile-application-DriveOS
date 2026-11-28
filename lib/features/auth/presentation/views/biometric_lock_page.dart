import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/security/biometric_auth_service.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/features/auth/application/usecases/logout.dart';

/// Biometric app-lock gate shown when the active user enables fingerprint or
/// face unlock, while always allowing switching to another account.
class BiometricLockPage extends StatefulWidget {
  /// Optional injected [BiometricAuthService] for testing.
  final BiometricAuthService? biometricService;

  /// Optional injected [SessionStorage] for testing.
  final SessionStorage? sessionStorage;

  /// Optional injected [Logout] use case for testing.
  final Logout? logoutUseCase;

  /// Creates a [BiometricLockPage].
  const BiometricLockPage({
    super.key,
    this.biometricService,
    this.sessionStorage,
    this.logoutUseCase,
  });

  @override
  State<BiometricLockPage> createState() => _BiometricLockPageState();
}

class _BiometricLockPageState extends State<BiometricLockPage> {
  late final BiometricAuthService _biometricService;
  BiometricCapability _capability = BiometricCapability.fingerprintOnly;
  bool _isAuthenticating = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _biometricService =
        widget.biometricService ?? getIt<BiometricAuthService>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initAndUnlock());
  }

  Future<void> _initAndUnlock() async {
    final cap = await _biometricService.getCapability();
    if (!mounted) return;
    setState(() => _capability = cap);
    await _attemptUnlock();
  }

  Future<void> _attemptUnlock() async {
    if (_isAuthenticating) return;
    setState(() {
      _isAuthenticating = true;
      _statusMessage = null;
    });

    final loc = AppLocalizations.of(context);
    final reason = switch (_capability) {
      BiometricCapability.fingerprintOnly =>
        loc.translate('biometric_prompt_fingerprint'),
      BiometricCapability.faceOnly => loc.translate('biometric_prompt_face'),
      _ => loc.translate('biometric_prompt_generic'),
    };

    final result = await _biometricService.authenticate(reason: reason);
    if (!mounted) return;

    if (result.isSuccess) {
      final session = widget.sessionStorage ??
          (getIt.isRegistered<SessionStorage>()
              ? getIt<SessionStorage>()
              : null);
      final targetRoute = session != null
          ? RoleRouter.resolveInitialRoute(session, preferActiveBranch: true)
          : '/login';
      context.go(targetRoute);
      return;
    }

    setState(() {
      _isAuthenticating = false;
      _statusMessage = result.status == BiometricAuthStatus.cancelled
          ? loc.translate('biometric_unlock_cancelled')
          : (result.message ?? loc.translate('biometric_unlock_failed'));
    });
  }

  Future<void> _switchAccount() async {
    final logout = widget.logoutUseCase ??
        (getIt.isRegistered<Logout>() ? getIt<Logout>() : null);
    if (logout != null) {
      await logout();
    } else if (widget.sessionStorage != null) {
      await widget.sessionStorage!.clearSession();
    } else if (getIt.isRegistered<SessionStorage>()) {
      await getIt<SessionStorage>().clearSession();
    }
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final session = widget.sessionStorage ??
        (getIt.isRegistered<SessionStorage>() ? getIt<SessionStorage>() : null);
    final username = session?.email ?? session?.fullName ?? '';

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F172A), DriveOSColors.primaryBlue],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.30),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    _capability == BiometricCapability.faceOnly
                        ? Icons.face_rounded
                        : Icons.fingerprint_rounded,
                    size: 46,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  loc.translate('biometric_lock_title'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                if (username.isNotEmpty)
                  Text(
                    username,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                const SizedBox(height: 14),
                Text(
                  _statusMessage ??
                      switch (_capability) {
                        BiometricCapability.fingerprintOnly =>
                          loc.translate('biometric_prompt_fingerprint'),
                        BiometricCapability.faceOnly =>
                          loc.translate('biometric_prompt_face'),
                        _ => loc.translate('biometric_prompt_generic'),
                      },
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
                const Spacer(),
                DriveOSPrimaryPillButton(
                  label: loc.translate('biometric_unlock_button'),
                  icon: _capability == BiometricCapability.faceOnly
                      ? Icons.face_rounded
                      : Icons.fingerprint_rounded,
                  onPressed: _isAuthenticating ? null : _attemptUnlock,
                ),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: _switchAccount,
                  child: Text(
                    loc.translate('biometric_switch_account'),
                    style: const TextStyle(
                      color: Colors.white70,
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
  }
}
