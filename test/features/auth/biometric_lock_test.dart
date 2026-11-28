import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/security/biometric_auth_service.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/auth/presentation/views/biometric_lock_page.dart';

class _InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<Map<String, String>> readAll() async => Map<String, String>.from(_data);

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

class _FakeBiometricAuthService extends BiometricAuthService {
  BiometricAuthResult nextResult = const BiometricAuthResult(
    status: BiometricAuthStatus.cancelled,
  );
  int authCalls = 0;

  @override
  Future<BiometricCapability> getCapability() async =>
      BiometricCapability.fingerprintOnly;

  @override
  Future<BiometricAuthResult> authenticate({required String reason}) async {
    authCalls++;
    return nextResult;
  }
}

void main() {
  testWidgets('BiometricLockPage handles cancelled unlock and switch account', (
    tester,
  ) async {
    final bioService = _FakeBiometricAuthService();
    final storage = SessionStorage(store: _InMemoryKeyValueStore());
    await storage.saveSession(
      accessToken: 'tok',
      refreshToken: 'ref',
      userId: 'u-1',
      tenantId: 't-1',
      email: 'alex@driveos.dev',
      fullName: 'Alex Rivera',
      roles: const ['WORKSHOP_ADMIN'],
    );

    final router = GoRouter(
      initialLocation: '/biometric-lock',
      routes: [
        GoRoute(
          path: '/biometric-lock',
          builder: (context, state) => BiometricLockPage(
            biometricService: bioService,
            sessionStorage: storage,
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const Scaffold(body: Text('LoginScreen')),
        ),
        GoRoute(
          path: '/select-branch',
          builder: (context, state) =>
              const Scaffold(body: Text('SelectBranchScreen')),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Unlock DriveOS'), findsOneWidget);
    expect(find.text('alex@driveos.dev'), findsOneWidget);
    expect(
      find.text('Verification cancelled. Tap the button to try again.'),
      findsOneWidget,
    );
    expect(bioService.authCalls, 1);

    await tester.tap(find.text('Switch account'));
    await tester.pumpAndSettle();

    expect(find.text('LoginScreen'), findsOneWidget);
    expect(storage.isAuthenticated, isFalse);
  });

  testWidgets('BiometricLockPage navigates to role route on success', (
    tester,
  ) async {
    final bioService = _FakeBiometricAuthService()
      ..nextResult = const BiometricAuthResult(
        status: BiometricAuthStatus.success,
      );
    final storage = SessionStorage(store: _InMemoryKeyValueStore());
    await storage.saveSession(
      accessToken: 'tok',
      refreshToken: 'ref',
      userId: 'u-1',
      tenantId: 't-1',
      email: 'alex@driveos.dev',
      fullName: 'Alex Rivera',
      roles: const ['CUSTOMER'],
    );

    final router = GoRouter(
      initialLocation: '/biometric-lock',
      routes: [
        GoRoute(
          path: '/biometric-lock',
          builder: (context, state) => BiometricLockPage(
            biometricService: bioService,
            sessionStorage: storage,
          ),
        ),
        GoRoute(
          path: '/customer',
          builder: (context, state) =>
              const Scaffold(body: Text('CustomerHome')),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CustomerHome'), findsOneWidget);
  });
}
