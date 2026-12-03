import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/offline/offline_sync_service.dart';
import 'package:mobile_application_driveos/core/routing/app_router.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_offline_banner.dart';

/// Application entry point for DriveOS Mobile.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setupDependencies();

  final sessionStorage = getIt<SessionStorage>();
  await sessionStorage.initialize();

  final offlineSync = getIt<OfflineSyncService>();
  await offlineSync.init();

  final systemLocale = WidgetsBinding.instance.platformDispatcher.locale;
  appLocaleNotifier.value = AppLocalizations.resolveInitialLocale(
    sessionStorage.savedLocale,
    systemLocale,
  );

  final router = AppRouter.create(sessionStorage);
  runApp(DriveOSApp(router: router, offlineSyncService: offlineSync));
}

/// Root widget configuring Material 3 theming, localization, offline sync,
/// and routing.
class DriveOSApp extends StatefulWidget {
  /// The declarative router controlling application navigation.
  final GoRouter router;

  /// Optional [OfflineSyncService] for lifecycle sync and status banner.
  final OfflineSyncService? offlineSyncService;

  /// Creates a [DriveOSApp] with the given [router].
  const DriveOSApp({super.key, required this.router, this.offlineSyncService});

  @override
  State<DriveOSApp> createState() => _DriveOSAppState();
}

class _DriveOSAppState extends State<DriveOSApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.offlineSyncService?.flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.offlineSyncService?.flush();
    }
  }

  @override
  Widget build(BuildContext context) {
    const textTheme = TextTheme();
    const materialTheme = MaterialTheme(textTheme);

    return ValueListenableBuilder<Locale>(
      valueListenable: appLocaleNotifier,
      builder: (context, activeLocale, _) {
        return MaterialApp.router(
          title: 'DriveOS Workshop',
          debugShowCheckedModeBanner: false,
          theme: materialTheme.light(),
          darkTheme: materialTheme.dark(),
          themeMode: ThemeMode.light,
          locale: activeLocale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: widget.router,
          builder: (context, child) {
            final sync = widget.offlineSyncService;
            if (sync == null || child == null) {
              return child ?? const SizedBox.shrink();
            }
            return Column(
              children: [
                DriveOSOfflineBanner(syncService: sync),
                Expanded(child: child),
              ],
            );
          },
        );
      },
    );
  }
}
