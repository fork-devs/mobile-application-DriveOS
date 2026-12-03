import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_time_picker_sheet.dart';
import 'package:mobile_application_driveos/features/core/application/core_application.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/core/presentation/controllers/profile_view_model.dart';
import 'package:mobile_application_driveos/features/core/presentation/views/operating_hours_page.dart';
import 'package:mobile_application_driveos/features/core/presentation/views/profile_page.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';

class _FakeCoreRepository implements CoreRepository {
  @override
  Future<UserProfileContext> getMyProfileContext() async =>
      const UserProfileContext(
        userId: 'u-1',
        roles: ['WORKSHOP_ADMIN'],
        owner: OwnerProfile(
          id: 'own-1',
          userId: 'u-1',
          firstName: 'Alex',
          lastName: 'Rivera',
          documentType: 'DNI',
          documentNumber: '12345678',
          phone: '+51 999 000 111',
        ),
      );

  @override
  Future<UserProfileContext> uploadMyProfileImage(String filePath) async =>
      const UserProfileContext(
        userId: 'u-1',
        roles: ['WORKSHOP_ADMIN'],
        owner: OwnerProfile(
          id: 'own-1',
          userId: 'u-1',
          firstName: 'Alex',
          lastName: 'Rivera',
          documentType: 'DNI',
          documentNumber: '12345678',
          phone: '+51 999 000 111',
          profileImageUrl: 'https://cdn.driveos.pe/profiles/u-1-new.png',
        ),
      );

  @override
  Future<List<OperatingHoursDay>> getBranchOperatingHours(
    String branchId,
  ) async =>
      const [
        OperatingHoursDay(
          dayOfWeek: 'MONDAY',
          openTime: '08:00:00',
          closeTime: '18:00:00',
          active: true,
        ),
        OperatingHoursDay(
          dayOfWeek: 'SUNDAY',
          active: false,
        ),
      ];

  @override
  Future<List<OperatingHoursException>> getBranchExceptions(
    String branchId,
  ) async =>
      const [
        OperatingHoursException(
          id: 'exc-1',
          date: '2026-12-25',
          closed: true,
          reason: 'Christmas Holiday',
        ),
      ];

  @override
  Future<EffectiveAvailability> getBranchAvailability({
    required String branchId,
    required String date,
  }) async =>
      EffectiveAvailability(
        branchId: branchId,
        date: date,
        open: true,
        openTime: '08:00:00',
        closeTime: '18:00:00',
        source: 'WORKSHOP_SCHEDULE',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSessionStorage extends SessionStorage {
  @override
  String? get email => 'alex@driveos.app';

  @override
  String? get activeBranchId => 'br-1';

  @override
  String? get activeBranchName => 'Miraflores HQ';

  @override
  String? get activeWorkshopId => 'ws-1';

  @override
  List<String> get roles => const ['WORKSHOP_ADMIN'];
}

Widget _wrapWithApp(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void main() {
  testWidgets('ProfilePage renders owner identity and Operating Hours tile',
      (tester) async {
    final repo = _FakeCoreRepository();
    final vm = ProfileViewModel(
      getMyProfileContext: GetMyProfileContext(repo),
      sessionStorage: _FakeSessionStorage(),
    );

    await tester.pumpWidget(_wrapWithApp(ProfilePage(viewModel: vm)));
    await tester.pumpAndSettle();

    expect(find.text('Alex Rivera'), findsOneWidget);
    expect(find.text('alex@driveos.app'), findsWidgets);
    expect(find.byKey(const Key('tile_operating_hours')), findsOneWidget);
  });

  testWidgets('OperatingHoursPage renders weekly schedule and exceptions',
      (tester) async {
    final repo = _FakeCoreRepository();
    await tester.pumpWidget(
      _wrapWithApp(
        OperatingHoursPage(
          branchId: 'br-1',
          workshopId: 'ws-1',
          manageOperatingHours: ManageOperatingHours(repo),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('2026-12-25'), findsOneWidget);
    expect(find.text('Christmas Holiday'), findsOneWidget);
  });

  testWidgets('showDriveOSTimePickerSheet returns confirmed time',
      (tester) async {
    TimeOfDay? picked;
    await tester.pumpWidget(
      _wrapWithApp(
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                picked = await showDriveOSTimePickerSheet(
                  context,
                  initialTime: const TimeOfDay(hour: 9, minute: 30),
                  minimumTime: const TimeOfDay(hour: 8, minute: 0),
                  maximumTime: const TimeOfDay(hour: 18, minute: 0),
                );
              },
              child: const Text('Pick Time'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Pick Time'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_confirm_time_picker')));
    await tester.pumpAndSettle();

    expect(picked, const TimeOfDay(hour: 9, minute: 30));
  });

  test('ProfileViewModel updates DriveOSProfileAvatarStore after upload',
      () async {
    DriveOSProfileAvatarStore.clear();
    final repo = _FakeCoreRepository();
    final storage = _FakeSessionStorage();
    final vm = ProfileViewModel(
      getMyProfileContext: GetMyProfileContext(repo),
      uploadMyProfileImage: UploadMyProfileImage(repo),
      sessionStorage: storage,
    );

    final ok = await vm.uploadProfileImage('/tmp/avatar.png');
    expect(ok, isTrue);
    expect(
      DriveOSProfileAvatarStore.imageUrlNotifier.value,
      'https://cdn.driveos.pe/profiles/u-1-new.png',
    );
    DriveOSProfileAvatarStore.clear();
  });
}
