import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/app_shell.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/appearance_controller.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/agenda_screen.dart';
import 'package:nudge/features/appointments/presentation/widgets/date_selector_strip.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/screens/settings_screen.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';
import 'package:nudge/features/updates/data/github_update_service.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:nudge/features/updates/presentation/widgets/app_update_dialog.dart';

class _InMemoryUpdatePreferencesStore implements AppUpdatePreferencesStore {
  _InMemoryUpdatePreferencesStore({this.initialValue = false});

  bool initialValue;

  @override
  Future<bool> readAutoDownloadEnabled() async => initialValue;

  @override
  Future<void> writeAutoDownloadEnabled(bool enabled) async {
    initialValue = enabled;
  }
}

class _StubAppearancePreferencesStore implements AppearancePreferencesStore {
  @override
  Future<AppearancePreferences> read() async => const AppearancePreferences();

  @override
  Future<void> write(AppearancePreferences prefs) async {}
}

class _StubAuthController extends AuthController {
  @override
  AuthState build() => const AuthState();
}

class _StubSyncController extends SyncController {
  _StubSyncController([this._syncCompleter]);

  final Completer<void>? _syncCompleter;

  @override
  SyncUiState build() => const SyncUiState();

  @override
  Future<SyncResult> syncNow({bool silent = false, int? expectedEpoch}) async {
    if (_syncCompleter != null) {
      await _syncCompleter.future;
    }
    return const SyncResult();
  }
}

class _StubContactsController extends ContactsController {
  @override
  ContactsState build() => const ContactsState(hasLoadedOnce: true);

  @override
  Future<void> refreshContacts({
    bool requestPermissionIfDenied = false,
  }) async {}
}

class _SpyAppUpdateController extends AppUpdateController {
  _SpyAppUpdateController(this.initialState);

  final AppUpdateState initialState;
  int checkCalls = 0;
  bool? lastSilentCheck;

  @override
  AppUpdateState build() => initialState;

  @override
  Future<bool> checkForUpdate({bool silent = true}) async {
    checkCalls++;
    lastSilentCheck = silent;
    return state.hasUpdate;
  }
}

AppUpdateInfo _sampleUpdate({
  String tagName = 'v1.15.0',
  int sizeBytes = 4096,
}) {
  return AppUpdateInfo(
    tagName: tagName,
    version: const AppVersion(major: 1, minor: 15, patch: 0),
    releaseNotes: '- Limpieza de APKs\n- Descarga en segundo plano',
    apkDownloadUrl: Uri.parse(
      'https://github.com/MidKnight458/Nudge/releases/download/$tagName/nudge-$tagName.apk',
    ),
    apkFileName: 'nudge-$tagName.apk',
    apkSizeBytes: sizeBytes,
    htmlUrl: Uri.parse(
      'https://github.com/MidKnight458/Nudge/releases/tag/$tagName',
    ),
  );
}

void main() {
  void mockPlatformHaptics() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall _) async => null,
        );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
  }

  group('Updates UI, Install Prompt, Settings & Onboarding consistency', () {
    testWidgets(
      'AppUpdateDialog shows background-continue & cancel while downloading, and install-now when ready',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final info = _sampleUpdate();

        // 1. Downloading state
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('dialog_downloading_scope'),
            overrides: [
              appUpdateControllerProvider.overrideWith(
                () => _SpyAppUpdateController(
                  AppUpdateState(
                    installedVersion: const AppVersion(
                      major: 1,
                      minor: 14,
                      patch: 0,
                    ),
                    availableUpdate: info,
                    isDownloading: true,
                    downloadProgress: 0.45,
                    receivedBytes: 1843,
                    totalBytes: 4096,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(body: AppUpdateDialog()),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Seguir en segundo plano'), findsOneWidget);
        expect(find.text('Cancelar descarga'), findsOneWidget);
        expect(find.byType(ExpressiveWavyProgressIndicator), findsOneWidget);
        expect(
          find.textContaining('Puedes cerrar esta ventana'),
          findsOneWidget,
        );

        // 2. Ready-to-install state
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('dialog_ready_scope'),
            overrides: [
              appUpdateControllerProvider.overrideWith(
                () => _SpyAppUpdateController(
                  AppUpdateState(
                    installedVersion: const AppVersion(
                      major: 1,
                      minor: 14,
                      patch: 0,
                    ),
                    availableUpdate: info,
                    downloadedApkPath: '/tmp/nudge-v1.15.0.apk',
                    downloadProgress: 1.0,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(body: AppUpdateDialog(installReadyPrompt: true)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Actualización v1.15.0 lista para instalar'),
          findsOneWidget,
        );
        expect(find.text('Instalar APK ahora'), findsOneWidget);
        expect(find.text('Más tarde'), findsOneWidget);
      },
    );

    testWidgets(
      'HomeShellScreen presents install-ready prompt once when pendingInstallPromptTag is set',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        mockPlatformHaptics();
        final info = _sampleUpdate();
        final spyController = _SpyAppUpdateController(
          AppUpdateState(
            installedVersion: const AppVersion(major: 1, minor: 14, patch: 0),
            availableUpdate: info,
            downloadedApkPath: '/tmp/nudge-v1.15.0.apk',
            downloadProgress: 1.0,
            pendingInstallPromptTag: 'v1.15.0',
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              appUpdateControllerProvider.overrideWith(() => spyController),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: HomeShellScreen(
                tabsOverride: <Widget>[
                  Center(child: Text('AgendaTab')),
                  Center(child: Text('ArchiveTab')),
                  Center(child: Text('ClientsTab')),
                  Center(child: Text('SettingsTab')),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Actualización v1.15.0 lista para instalar'),
          findsOneWidget,
        );
        expect(find.byType(AppUpdateDialog), findsOneWidget);

        await tester.tap(find.text('Más tarde'));
        await tester.pumpAndSettle();
        expect(find.byType(AppUpdateDialog), findsNothing);
      },
    );

    testWidgets(
      'SettingsScreen Updates section and OnboardingScreen Step 5 share AppUpdatesCustomizationCard toggle and persist changes',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final store = _InMemoryUpdatePreferencesStore(initialValue: false);
        final service = GitHubUpdateService(
          installedVersionReader: () async => '1.15.0+25',
          isAndroidOverride: false,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('settings_updates_scope'),
            overrides: [
              gitHubUpdateServiceProvider.overrideWithValue(service),
              appUpdatePreferencesStoreProvider.overrideWithValue(store),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              workerAttachmentCountsProvider.overrideWith(
                (Ref ref) =>
                    Stream<Map<String, int>>.value(const <String, int>{}),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: SettingsSectionDetailScreen(
                section: SettingsSection.updates,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppUpdatesCustomizationCard), findsOneWidget);
        expect(find.text('Actualizaciones automáticas'), findsOneWidget);

        await tester.tap(find.text('Actualizaciones automáticas'));
        await tester.pumpAndSettle();
        expect(store.initialValue, isTrue);

        // Verify Onboarding Step 5 renders the same shared card with persisted value.
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('onboarding_updates_scope'),
            overrides: [
              authControllerProvider.overrideWith(_StubAuthController.new),
              gitHubUpdateServiceProvider.overrideWithValue(service),
              appUpdatePreferencesStoreProvider.overrideWithValue(store),
              appearancePreferencesStoreProvider.overrideWithValue(
                _StubAppearancePreferencesStore(),
              ),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: OnboardingScreen(isReplay: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (var i = 0; i < 4; i++) {
          await tester.tap(find.text('Siguiente'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Paso 5 de 5'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byType(AppUpdatesCustomizationCard),
          200,
          scrollable: find
              .byWidgetPredicate(
                (Widget widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down,
              )
              .last,
        );
        expect(find.byType(AppUpdatesCustomizationCard), findsOneWidget);
        final onboardingSwitch = tester.widget<Switch>(
          find.descendant(
            of: find.byType(AppUpdatesCustomizationCard),
            matching: find.byType(Switch),
          ),
        );
        expect(onboardingSwitch.value, isTrue);
      },
    );

    testWidgets(
      'AgendaScreen manual refresh triggers silent update check and shows ready-to-install banner',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final info = _sampleUpdate();
        final spyController = _SpyAppUpdateController(
          AppUpdateState(
            installedVersion: const AppVersion(major: 1, minor: 14, patch: 0),
            availableUpdate: info,
            downloadedApkPath: '/tmp/nudge-v1.15.0.apk',
            downloadProgress: 1.0,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(_StubAuthController.new),
              syncControllerProvider.overrideWith(_StubSyncController.new),
              contactsControllerProvider.overrideWith(
                _StubContactsController.new,
              ),
              appUpdateControllerProvider.overrideWith(() => spyController),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              selectedDayAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              tomorrowAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              agendaWindowAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              pendingSyncCountProvider.overrideWith(
                (Ref ref) => Stream<int>.value(0),
              ),
              nextUpcomingDayProvider.overrideWith(
                (Ref ref) =>
                    Stream<
                      ({DateTime? date, List<AppointmentEntity> appointments})
                    >.value((
                      date: null,
                      appointments: const <AppointmentEntity>[],
                    )),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: AgendaScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Actualización v1.15.0 lista'), findsOneWidget);
        expect(find.text('Instalar'), findsOneWidget);
        expect(spyController.checkCalls, 0);

        await tester.tap(find.byTooltip('Sincronizar'));
        await tester.pumpAndSettle();

        expect(spyController.checkCalls, 1);
        expect(spyController.lastSilentCheck, isTrue);
      },
    );

    testWidgets(
      'AgendaScreen expandable panel pill drags upward to collapse header to NUDGE and toggles open/closed',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        mockPlatformHaptics();
        final info = _sampleUpdate();
        final spyController = _SpyAppUpdateController(
          AppUpdateState(
            installedVersion: const AppVersion(major: 1, minor: 14, patch: 0),
            availableUpdate: info,
            isDownloading: true,
            downloadProgress: 0.52,
            receivedBytes: 2130,
            totalBytes: 4096,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('agenda_expand_scope'),
            overrides: [
              authControllerProvider.overrideWith(_StubAuthController.new),
              syncControllerProvider.overrideWith(_StubSyncController.new),
              contactsControllerProvider.overrideWith(
                _StubContactsController.new,
              ),
              appUpdateControllerProvider.overrideWith(() => spyController),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              selectedDayAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              tomorrowAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              agendaWindowAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              pendingSyncCountProvider.overrideWith(
                (Ref ref) => Stream<int>.value(0),
              ),
              nextUpcomingDayProvider.overrideWith(
                (Ref ref) =>
                    Stream<
                      ({DateTime? date, List<AppointmentEntity> appointments})
                    >.value((
                      date: null,
                      appointments: const <AppointmentEntity>[],
                    )),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: AgendaScreen(),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        // Live downloading banner displays wavy bar and wavy circular loading indicator.
        expect(find.byType(ExpressiveWavyProgressIndicator), findsOneWidget);
        expect(find.byType(ExpressiveWavyCircularIndicator), findsOneWidget);
        expect(find.byType(ExpressiveRefreshIndicator), findsOneWidget);

        final pillFinder = find.byKey(
          const ValueKey<String>('agenda_expand_pill'),
        );
        final stripFinder = find.byType(DateSelectorStrip);
        expect(pillFinder, findsOneWidget);
        expect(stripFinder, findsOneWidget);

        final initialPillTop = tester.getTopLeft(pillFinder).dy;
        final initialNudgeBottom = tester.getBottomLeft(find.text('NUDGE')).dy;
        expect(initialPillTop, greaterThan(initialNudgeBottom + 120));

        // Drag the pill handle upward smoothly to collapse top header up to NUDGE AppBar.
        await tester.drag(pillFinder, const Offset(0, -360));
        await tester.pump();
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        final collapsedPillTop = tester.getTopLeft(pillFinder).dy;
        expect(collapsedPillTop, lessThan(initialPillTop - 100));
        expect(collapsedPillTop, lessThan(initialNudgeBottom + 60));
        expect(find.text('NUDGE'), findsOneWidget);

        // Tap the pill handle to restore full calendar & banners header.
        await tester.tap(pillFinder);
        for (var i = 0; i < 14; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        final restoredPillTop = tester.getTopLeft(pillFinder).dy;
        expect(restoredPillTop, greaterThan(collapsedPillTop + 100));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AgendaScreen pull-to-refresh shows wavy circular badge and triggers silent update check',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final syncCompleter = Completer<void>();
        final spyController = _SpyAppUpdateController(
          AppUpdateState(
            installedVersion: const AppVersion(major: 1, minor: 16, patch: 0),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('agenda_ptr_scope'),
            overrides: [
              authControllerProvider.overrideWith(_StubAuthController.new),
              syncControllerProvider.overrideWith(
                () => _StubSyncController(syncCompleter),
              ),
              contactsControllerProvider.overrideWith(
                _StubContactsController.new,
              ),
              appUpdateControllerProvider.overrideWith(() => spyController),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              selectedDayAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              tomorrowAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              agendaWindowAppointmentsProvider.overrideWith(
                (Ref ref) => Stream<List<AppointmentEntity>>.value(
                  const <AppointmentEntity>[],
                ),
              ),
              pendingSyncCountProvider.overrideWith(
                (Ref ref) => Stream<int>.value(0),
              ),
              nextUpcomingDayProvider.overrideWith(
                (Ref ref) =>
                    Stream<
                      ({DateTime? date, List<AppointmentEntity> appointments})
                    >.value((
                      date: null,
                      appointments: const <AppointmentEntity>[],
                    )),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: AgendaScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(spyController.checkCalls, 0);
        await tester.fling(
          find.byType(ExpressiveRefreshIndicator),
          const Offset(0, 320),
          800,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        expect(
          find.byKey(const ValueKey<String>('expressive_refresh_badge')),
          findsOneWidget,
        );
        expect(spyController.checkCalls, 1);
        expect(spyController.lastSilentCheck, isTrue);

        syncCompleter.complete();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('expressive_refresh_badge')),
          findsNothing,
        );
      },
    );
  });
}
