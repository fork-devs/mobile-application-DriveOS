import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Biometric modalities actively supported and enrolled on this device.
enum BiometricCapability {
  /// Fingerprint authentication is available.
  fingerprintOnly,

  /// Face recognition authentication is available.
  faceOnly,

  /// Both fingerprint and face recognition are available.
  both,

  /// Only device PIN/pattern/passcode fallback is available.
  deviceCredentialOnly,

  /// No local authentication mechanism is available.
  none,
}

/// Outcome of a local biometric verification attempt.
enum BiometricAuthStatus {
  /// Verification succeeded.
  success,

  /// Verification was cancelled by the user.
  cancelled,

  /// Biometric or device credential hardware is unavailable.
  unavailable,

  /// Verification failed with an unexpected platform or runtime error.
  error,
}

/// Result returned by [BiometricAuthService.authenticate].
class BiometricAuthResult {
  /// Verification outcome status.
  final BiometricAuthStatus status;

  /// Optional diagnostic message when verification fails.
  final String? message;

  /// Creates a [BiometricAuthResult].
  const BiometricAuthResult({
    required this.status,
    this.message,
  });

  /// Whether verification succeeded.
  bool get isSuccess => status == BiometricAuthStatus.success;
}

/// Manages hardware-backed biometric unlock preferences and OS prompt
/// verification.
class BiometricAuthService {
  final LocalAuthentication _localAuth;
  final FlutterSecureStorage _secureStorage;

  static const String _enabledPrefix = 'driveos_biometric_enabled_';
  static const String _promptedPrefix = 'driveos_biometric_prompted_';

  /// Creates a [BiometricAuthService].
  BiometricAuthService({
    LocalAuthentication? localAuth,
    FlutterSecureStorage? secureStorage,
  })  : _localAuth = localAuth ?? LocalAuthentication(),
        _secureStorage = secureStorage ?? const FlutterSecureStorage();

  /// Returns whether the device supports biometric hardware or device lock.
  Future<bool> isDeviceSupported() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported || canCheck;
    } catch (_) {
      return false;
    }
  }

  /// Detects which biometric modalities are enrolled on this device.
  Future<BiometricCapability> getCapability() async {
    try {
      final types = await _localAuth.getAvailableBiometrics();
      final hasFace = types.contains(BiometricType.face);
      final hasFingerprint = types.contains(BiometricType.fingerprint) ||
          types.contains(BiometricType.strong);

      if (hasFace && hasFingerprint) return BiometricCapability.both;
      if (hasFace) return BiometricCapability.faceOnly;
      if (hasFingerprint) return BiometricCapability.fingerprintOnly;

      final supported = await isDeviceSupported();
      return supported
          ? BiometricCapability.deviceCredentialOnly
          : BiometricCapability.none;
    } catch (_) {
      return BiometricCapability.none;
    }
  }

  /// Returns whether biometric unlock is enabled for [userId].
  Future<bool> isBiometricEnabledForUser(String userId) async {
    if (userId.trim().isEmpty) return false;
    try {
      final value = await _secureStorage.read(key: '$_enabledPrefix$userId');
      return value == 'true';
    } catch (_) {
      return false;
    }
  }

  /// Persists the biometric unlock preference for [userId] in secure storage.
  Future<void> setBiometricEnabled(String userId, bool enabled) async {
    if (userId.trim().isEmpty) return;
    try {
      if (enabled) {
        await _secureStorage.write(
          key: '$_enabledPrefix$userId',
          value: 'true',
        );
      } else {
        await _secureStorage.delete(key: '$_enabledPrefix$userId');
      }
      await markEnrollmentPrompted(userId);
    } catch (_) {
      // Ignore secure storage errors gracefully.
    }
  }

  /// Marks that [userId] has seen the biometric enrollment prompt.
  Future<void> markEnrollmentPrompted(String userId) async {
    if (userId.trim().isEmpty) return;
    try {
      await _secureStorage.write(
        key: '$_promptedPrefix$userId',
        value: 'true',
      );
    } catch (_) {
      // Ignore secure storage errors gracefully.
    }
  }

  /// Prompts the OS biometric or device credential dialog.
  Future<BiometricAuthResult> authenticate({required String reason}) async {
    try {
      final supported = await isDeviceSupported();
      if (!supported) {
        return const BiometricAuthResult(
          status: BiometricAuthStatus.unavailable,
          message: 'Biometric authentication is not available on this device.',
        );
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );

      if (authenticated) {
        return const BiometricAuthResult(status: BiometricAuthStatus.success);
      }
      return const BiometricAuthResult(status: BiometricAuthStatus.cancelled);
    } on PlatformException catch (e) {
      return BiometricAuthResult(
        status: BiometricAuthStatus.error,
        message: e.message ?? e.code,
      );
    } catch (e) {
      return BiometricAuthResult(
        status: BiometricAuthStatus.error,
        message: e.toString(),
      );
    }
  }
}
