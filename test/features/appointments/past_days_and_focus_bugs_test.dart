import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/app_shell.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/network/connectivity_service.dart';
import 'package:nudge/features/appointments/data/appointments_repository_impl.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/data/google_calendar_datasource.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/agenda_screen.dart';
import 'package:nudge/features/auth/domain/auth_repository.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/clients/presentation/screens/clients_screen.dart';
import 'package:nudge/features/contacts/domain/contacts_repository.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';

class _OnlineConnectivity implements ConnectivityService {
  @override
  Future<bool> get isOnline async => true;

  @override
  Stream<bool> get onConnectivityChanged => const Stream<bool>.empty();
}

class _SignedInAuth implements AuthRepository {
  static const AuthUser _user = AuthUser(
    id: 'uid_test',
    email: 'test@nudge.app',
    displayName: 'Test User',
  );

  @override
  Stream<AuthUser?> get authStateChanges => Stream<AuthUser?>.value(_user);

  @override
  AuthUser? get currentUser => _user;

  @override
  Future<AuthUser?> signIn() async => _user;

  @override
  Future<AuthUser?> signInSilently() async => _user;

  @override
  Future<void> signOut() async {}

  @override
  Future<void> clearAuthCache() async {}

  @override
  Future<AuthenticatedCalendarClient?> openCalendarClient({
    bool requestScopeIfNeeded = false,
  }) async => null;

  @override
  Future<AuthenticatedDriveClient?> openDriveClient({
    bool requestScopeIfNeeded = false,
  }) async => null;
}

class _FakeCalendarDatasource implements GoogleCalendarDatasource {
  int _seq = 1;

  @override
  void clearCachedCalendar() {}

  @override
  Future<String> ensureNudgeCalendar({
    bool requestScopeIfNeeded = false,
  }) async => 'nudge_cal';

  @override
  Future<void> shareNudgeCalendarWithEmail(
    String email, {
    String role = 'reader',
  }) async {}

  @override
  Future<String> insertEvent(
    AppointmentEntity appointment, {
    bool requestScopeIfNeeded = false,
    String? workerName,
    String? workerColorId,
  }) async => 'ev_${_seq++}';

  @override
  Future<void> patchEvent(
    AppointmentEntity appointment, {
    bool requestScopeIfNeeded = false,
    String? workerName,
    String? workerColorId,
  }) async {}

  @override
  Future<void> deleteEvent(String googleCalendarEventId) async {}

  @override
  Future<void> deleteLegacyPrimaryEvent(String googleCalendarEventId) async {}

  @override
  Future<List<CalendarRemoteEvent>> listActiveEvents({
    DateTime? timeMin,
    bool requestScopeIfNeeded = false,
  }) async => const <CalendarRemoteEvent>[];

  @override
  Future<CalendarDeltaPage> listEventsDelta({
    String? syncToken,
    DateTime? timeMin,
  }) async => const CalendarDeltaPage(events: <CalendarRemoteEvent>[]);
}

class _InMemoryFirestore implements FirestoreSyncDatasource {
  final Map<String, CloudAppointmentDocument> appointments =
      <String, CloudAppointmentDocument>{};

  @override
  Stream<List<CloudAppointmentDocument>> watchAppointments(String userId) =>
      Stream<List<CloudAppointmentDocument>>.value(
        appointments.values.toList(growable: false),
      );

  @override
  Future<List<CloudAppointmentDocument>> fetchAppointments(
    String userId,
  ) async => appointments.values.toList(growable: false);

  @override
  Future<void> upsertAppointment(
    String userId,
    CloudAppointmentDocument document,
  ) async {
    appointments[document.syncId] = document;
  }

  @override
  Future<void> markAppointmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? googleCalendarEventId,
  }) async {}

  @override
  Future<void> upsertClient(
    String userId,
    CloudClientDocument document,
  ) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubContactsController extends ContactsController {
  @override
  ContactsState build() =>
      const ContactsState(permissionState: ContactsPermissionState.granted);

  @override
  Future<void> refreshContacts({bool requestPermissionIfDenied = true}) async {}
}

class _StubSyncController extends SyncController {
  @override
  SyncUiState build() => const SyncUiState(isOnline: true);

  @override
  Future<SyncResult> syncNow({bool silent = false, int? expectedEpoch}) async =>
      const SyncResult();
}

class _StubAuthController extends AuthController {
  @override
  AuthState build() => const AuthState();
}

class _StubUpdateController extends AppUpdateController {
  @override
  AppUpdateState build() => AppUpdateState();

  @override
  Future<bool> checkForUpdate({bool silent = false}) async => false;

  @override
  Future<bool> checkOnceSilently() async => false;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    await initializeDateFormatting('en');
  });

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

  group('Bug 1: Auto-confirm appointments scheduled in the past', () {
    test('marks appointments on past days or past hours as confirmed automatically while keeping future ones unconfirmed', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final firestore = _InMemoryFirestore();
      final fixedNow = DateTime(2026, 12, 15, 14, 30);
      final repo = AppointmentsRepositoryImpl(
        localDatasource: LocalAppointmentsDatasource(db),
        remoteDatasource: _FakeCalendarDatasource(),
        firestoreDatasource: firestore,
        connectivityService: _OnlineConnectivity(),
        authRepository: _SignedInAuth(),
        nowProvider: () => fixedNow,
      );

      try {
        // 1. Past day -> confirmed automatically.
        final pastDay = await repo.createAppointment(
          AppointmentInput(
            clientName: 'Ana Pasada',
            clientRawPhone: '5511112222',
            clientPhoneE164: '5215511112222',
            title: 'Consulta pasada',
            startTime: DateTime(2026, 12, 10, 10, 0),
            endTime: DateTime(2026, 12, 10, 11, 0),
          ),
        );
        expect(pastDay.reminderSent, isTrue);
        expect(firestore.appointments[pastDay.syncId]?.reminderSent, isTrue);

        // 2. Same day but earlier hour (11:00 < 14:30) -> confirmed automatically.
        final pastHourToday = await repo.createAppointment(
          AppointmentInput(
            clientName: 'Luis Temprano',
            clientRawPhone: '5522223333',
            clientPhoneE164: '5215522223333',
            title: 'Cita mañana',
            startTime: DateTime(2026, 12, 15, 11, 0),
            endTime: DateTime(2026, 12, 15, 12, 0),
          ),
        );
        expect(pastHourToday.reminderSent, isTrue);

        // 3. Same day later hour (16:00 > 14:30) -> unconfirmed.
        final futureHourToday = await repo.createAppointment(
          AppointmentInput(
            clientName: 'Sofía Tarde',
            clientRawPhone: '5533334444',
            clientPhoneE164: '5215533334444',
            title: 'Cita tarde',
            startTime: DateTime(2026, 12, 15, 16, 0),
            endTime: DateTime(2026, 12, 15, 17, 0),
          ),
        );
        expect(futureHourToday.reminderSent, isFalse);

        // 4. Future day -> unconfirmed.
        final futureDay = await repo.createAppointment(
          AppointmentInput(
            clientName: 'Diego Futuro',
            clientRawPhone: '5544445555',
            clientPhoneE164: '5215544445555',
            title: 'Cita futura',
            startTime: DateTime(2026, 12, 16, 10, 0),
            endTime: DateTime(2026, 12, 16, 11, 0),
          ),
        );
        expect(futureDay.reminderSent, isFalse);

        // 5. Auto-confirmed past appointment can still be toggled unconfirmed manually.
        await repo.markReminderSent(pastDay.id, sent: false);
        final reloaded = await LocalAppointmentsDatasource(db)
            .getAppointmentById(pastDay.id);
        expect(reloaded?.reminderSent, isFalse);
      } finally {
        await db.close();
      }
    });
  });

  group('Bugs 2 & 3: Clients search focus leak & reset across tabs', () {
    testWidgets(
      'unfocuses and clears Clients search on tab switch, and opening/closing a dialog on Schedule never refocuses hidden Clients search',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final clients = <ClientEntity>[
          ClientEntity(
            id: 1,
            syncId: 'c1',
            name: 'María Pérez',
            rawPhone: '5512345678',
            phoneE164: '5215512345678',
            syncStatus: AppointmentSyncStatus.synced,
            lastModified: DateTime(2026, 12, 1),
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              clientsListProvider.overrideWith(
                (Ref ref) => Stream<List<ClientEntity>>.value(clients),
              ),
              contactsControllerProvider.overrideWith(
                _StubContactsController.new,
              ),
              syncControllerProvider.overrideWith(_StubSyncController.new),
              appUpdateControllerProvider.overrideWith(
                _StubUpdateController.new,
              ),
            ],
            child: MaterialApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: HomeShellScreen(
                tabsOverride: <Widget>[
                  Scaffold(
                    body: Center(
                      child: Builder(
                        builder: (BuildContext context) {
                          return FilledButton(
                            onPressed: () {
                              showDialog<void>(
                                context: context,
                                builder: (BuildContext dialogContext) {
                                  return AlertDialog(
                                    title: const Text('Calendar Dialog'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dialogContext).pop(),
                                        child: const Text('Close'),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                            child: const Text('OpenCalendarDialog'),
                          );
                        },
                      ),
                    ),
                  ),
                  const Center(child: Text('ArchiveTab')),
                  const ClientsScreen(),
                  const Center(child: Text('SettingsTab')),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Go to Clients tab, focus search box, and type query.
        await tester.tap(find.text('Clientes'));
        await tester.pumpAndSettle();

        final searchFieldFinder = find.byType(TextField);
        await tester.tap(searchFieldFinder);
        await tester.pumpAndSettle();
        await tester.enterText(searchFieldFinder, 'María');
        await tester.pumpAndSettle();

        expect(
          tester.widget<TextField>(searchFieldFinder).controller?.text,
          'María',
        );
        expect(
          tester
              .state<EditableTextState>(find.byType(EditableText))
              .widget
              .focusNode
              .hasFocus,
          isTrue,
        );

        // Switch to Schedule tab -> unfocuses immediately and clears Clients search.
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        expect(
          FocusManager.instance.primaryFocus?.context?.widget,
          isNot(isA<EditableText>()),
        );

        // Open and close calendar-style modal dialog on Schedule -> focus must NOT jump back to Clients!
        await tester.tap(find.text('OpenCalendarDialog'));
        await tester.pumpAndSettle();
        expect(find.text('Calendar Dialog'), findsOneWidget);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        final clientsEditable = tester.state<EditableTextState>(
          find.byType(EditableText, skipOffstage: false),
        );
        expect(clientsEditable.widget.focusNode.hasFocus, isFalse);

        // Return to Clients tab -> search box is empty.
        await tester.tap(find.text('Clientes'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          isEmpty,
        );
      },
    );
  });

  group('Bugs 4 & 5: Past-day empty copy & hiding Upcoming Appointments on past days', () {
    Widget buildAgendaForDay({
      required DateTime day,
      required Locale locale,
      required ({DateTime? date, List<AppointmentEntity> appointments})
      upcoming,
    }) {
      return ProviderScope(
        overrides: [
          selectedDateProvider.overrideWith((Ref ref) => day),
          authControllerProvider.overrideWith(_StubAuthController.new),
          syncControllerProvider.overrideWith(_StubSyncController.new),
          contactsControllerProvider.overrideWith(_StubContactsController.new),
          appUpdateControllerProvider.overrideWith(_StubUpdateController.new),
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
                >.value(upcoming),
          ),
        ],
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AgendaScreen(),
        ),
      );
    }

    testWidgets(
      'shows "You had no appointments" / "No tuviste citas" and hides Upcoming Appointments on past days',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final pastDay = DateTime(2026, 1, 1);
        final novDay = DateTime(2026, 11, 10);
        final novAppt = AppointmentEntity(
          id: 50,
          syncId: 'sync-nov',
          clientId: 50,
          clientName: 'Paciente Noviembre',
          clientRawPhone: '5511223344',
          clientPhoneE164: '5215511223344',
          title: 'Cita Noviembre',
          startTime: DateTime(2026, 11, 10, 10, 0),
          endTime: DateTime(2026, 11, 10, 11, 0),
          reminderSent: true,
          syncStatus: AppointmentSyncStatus.synced,
          lastModified: novDay,
        );
        final upcomingPayload = (
          date: novDay,
          appointments: <AppointmentEntity>[novAppt],
        );

        // English past day -> "You had no appointments scheduled for..." & NO Upcoming Appointments.
        await tester.pumpWidget(
          buildAgendaForDay(
            day: pastDay,
            locale: const Locale('en'),
            upcoming: upcomingPayload,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('You had no appointments scheduled for'),
          findsOneWidget,
        );
        expect(find.textContaining('You have no appointments'), findsNothing);
        expect(find.text('Upcoming Appointments'), findsNothing);
        expect(find.text('Cita Noviembre'), findsNothing);

        // Spanish past day -> "No tuviste citas agendadas para el..." & NO Próximas Citas.
        await tester.pumpWidget(
          buildAgendaForDay(
            day: pastDay,
            locale: const Locale('es'),
            upcoming: upcomingPayload,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('No tuviste citas agendadas para el'),
          findsOneWidget,
        );
        expect(find.textContaining('No tienes citas agendadas'), findsNothing);
        expect(find.text('Próximas Citas'), findsNothing);
        expect(find.text('Cita Noviembre'), findsNothing);
      },
    );

    testWidgets(
      'keeps "You have no appointments" and Upcoming Appointments on today/future days',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final futureDay = DateTime.now().add(const Duration(days: 5));
        final laterDay = futureDay.add(const Duration(days: 2));
        final futureAppt = AppointmentEntity(
          id: 51,
          syncId: 'sync-future',
          clientId: 51,
          clientName: 'Paciente Futuro',
          clientRawPhone: '5511223344',
          clientPhoneE164: '5215511223344',
          title: 'Cita Próxima',
          startTime: DateTime(laterDay.year, laterDay.month, laterDay.day, 10),
          endTime: DateTime(laterDay.year, laterDay.month, laterDay.day, 11),
          reminderSent: false,
          syncStatus: AppointmentSyncStatus.synced,
          lastModified: laterDay,
        );

        await tester.pumpWidget(
          buildAgendaForDay(
            day: futureDay,
            locale: const Locale('en'),
            upcoming: (
              date: laterDay,
              appointments: <AppointmentEntity>[futureAppt],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('You have no appointments scheduled for'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('Upcoming Appointments'),
          200,
          scrollable: find
              .byWidgetPredicate(
                (Widget w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .last,
        );
        expect(find.text('Upcoming Appointments'), findsOneWidget);
        expect(find.text('Cita Próxima'), findsOneWidget);
      },
    );

    test(
      'nextUpcomingDayProvider returns empty when selectedDate is before today',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        final local = LocalAppointmentsDatasource(db);
        final repo = AppointmentsRepositoryImpl(
          localDatasource: local,
          remoteDatasource: _FakeCalendarDatasource(),
          firestoreDatasource: _InMemoryFirestore(),
          connectivityService: _OnlineConnectivity(),
          authRepository: _SignedInAuth(),
        );

        try {
          await local.createAppointmentOffline(
            AppointmentInput(
              clientName: 'Cliente Noviembre',
              clientRawPhone: '5511223344',
              clientPhoneE164: '5215511223344',
              title: 'Cita de Noviembre',
              startTime: DateTime(2026, 11, 10, 10),
              endTime: DateTime(2026, 11, 10, 11),
            ),
          );

          final container = ProviderContainer(
            overrides: [
              appointmentsRepositoryProvider.overrideWithValue(repo),
              selectedDateProvider.overrideWith(
                (Ref ref) => DateTime(2026, 1, 1),
              ),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
            ],
          );
          addTearDown(container.dispose);

          final result = await container.read(nextUpcomingDayProvider.future);
          expect(result.date, isNull);
          expect(result.appointments, isEmpty);
        } finally {
          await db.close();
        }
      },
    );
  });
}
