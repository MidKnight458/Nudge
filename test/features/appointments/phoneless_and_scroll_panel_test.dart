import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/agenda_screen.dart';
import 'package:nudge/features/appointments/presentation/widgets/appointment_card.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/domain/entities/client_entity.dart';
import 'package:nudge/features/contacts/domain/contact_duplicate_finder.dart';
import 'package:nudge/features/contacts/domain/contacts_repository.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/contacts/presentation/widgets/contact_picker_sheet.dart';
import 'package:nudge/features/contacts/presentation/widgets/normalize_contact_phone_dialog.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

class _FakeContactsRepository implements ContactsRepository {
  _FakeContactsRepository({List<ContactEntity>? initialContacts})
    : contacts = List<ContactEntity>.of(
        initialContacts ?? const <ContactEntity>[],
      );

  final List<ContactEntity> contacts;
  final List<({String displayName, String rawPhone, String phoneE164})>
  savedCalls = <({String displayName, String rawPhone, String phoneE164})>[];
  int _nextId = 1;

  @override
  Future<ContactsPermissionState> checkPermission() async =>
      ContactsPermissionState.granted;

  @override
  Future<ContactsPermissionState> requestPermission() async =>
      ContactsPermissionState.granted;

  @override
  Future<List<ContactEntity>> getContacts() async =>
      ContactEntity.sortPrioritizingGoogle(contacts);

  @override
  Future<List<String>> getGoogleAccountNames() async => const <String>[
    'clinic@gmail.com',
  ];

  @override
  Future<ContactEntity> saveContactToDevice({
    required String displayName,
    required String rawPhone,
    required String phoneE164,
    String? googleAccountName,
  }) async {
    savedCalls.add((
      displayName: displayName,
      rawPhone: rawPhone,
      phoneE164: phoneE164,
    ));
    final created = ContactEntity(
      id: 'gc_${_nextId++}',
      displayName: displayName.trim(),
      rawPhone: rawPhone.trim(),
      phoneE164: phoneE164.trim(),
      isGoogleAccount: true,
      accountName: googleAccountName ?? 'clinic@gmail.com',
    );
    contacts.add(created);
    return created;
  }

  @override
  Future<ContactEntity?> updateContactOnDevice({
    String? contactId,
    required String previousName,
    required String previousPhoneE164,
    required String newDisplayName,
    required String newRawPhone,
    required String newPhoneE164,
  }) async {
    var index = -1;
    if (contactId != null && contactId.isNotEmpty) {
      index = contacts.indexWhere((c) => c.id == contactId);
    }
    if (index < 0 && previousPhoneE164.trim().isEmpty) {
      final matched = ContactDuplicateFinder.findPhoneLessDeviceContactMatch(
        contacts,
        displayName: previousName,
      );
      if (matched != null) {
        index = contacts.indexWhere((c) => c.id == matched.id);
      }
    }
    if (index < 0) {
      return null;
    }
    final prev = contacts[index];
    final updated = ContactEntity(
      id: prev.id,
      displayName: newDisplayName.trim(),
      rawPhone: newRawPhone.trim(),
      phoneE164: newPhoneE164.trim(),
      isGoogleAccount: prev.isGoogleAccount,
      accountName: prev.accountName,
    );
    contacts[index] = updated;
    return updated;
  }

  @override
  Future<int> deleteContactsFromDevice(List<String> contactIds) async => 0;
}

class _FakeClientsRepository implements ClientsRepository {
  _FakeClientsRepository(ClientEntity initialClient)
    : _client = initialClient,
      _controller = StreamController<List<ClientEntity>>.broadcast();

  ClientEntity _client;
  final StreamController<List<ClientEntity>> _controller;
  final List<ClientEntity> updates = <ClientEntity>[];

  ClientEntity get currentClient => _client;

  @override
  Stream<List<ClientEntity>> watchClients() async* {
    yield <ClientEntity>[_client];
    yield* _controller.stream;
  }

  @override
  Future<ClientEntity> createOrUpdateClient({
    int? existingClientId,
    required String name,
    required String rawPhone,
    required String phoneE164,
    String? googleContactId,
  }) async {
    _client = ClientEntity(
      id: existingClientId ?? _client.id,
      syncId: _client.syncId,
      googleContactId: googleContactId ?? _client.googleContactId,
      name: name.trim(),
      rawPhone: rawPhone.trim(),
      phoneE164: phoneE164.trim(),
      generalNotes: _client.generalNotes,
      syncStatus: AppointmentSyncStatus.pendingUpdate,
      lastModified: DateTime.now().toUtc(),
      appointmentCount: _client.appointmentCount,
      attachmentCount: _client.attachmentCount,
    );
    updates.add(_client);
    _controller.add(<ClientEntity>[_client]);
    return _client;
  }

  void dispose() {
    _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubContactsController extends ContactsController {
  _StubContactsController(this._repo);

  final _FakeContactsRepository _repo;

  @override
  ContactsState build() => ContactsState(
    permissionState: ContactsPermissionState.granted,
    allContacts: _repo.contacts,
    deviceGoogleAccounts: const <String>['clinic@gmail.com'],
    inferredDefaultCountry: IsoCode.MX,
    hasLoadedOnce: true,
  );

  @override
  Future<void> loadContacts({bool requestPermissionIfDenied = true}) async {}

  @override
  Future<void> refreshContacts({
    bool requestPermissionIfDenied = false,
  }) async {}

  @override
  Future<ContactEntity> saveManualContactToGoogle({
    required String displayName,
    required String rawPhone,
    required String phoneE164,
    String? googleAccountName,
  }) async {
    final created = await _repo.saveContactToDevice(
      displayName: displayName,
      rawPhone: rawPhone,
      phoneE164: phoneE164,
      googleAccountName: googleAccountName,
    );
    state = state.copyWith(allContacts: _repo.contacts);
    return created;
  }

  @override
  Future<ContactEntity?> updateDeviceContact({
    String? contactId,
    required String previousName,
    required String previousPhoneE164,
    required String newDisplayName,
    required String newRawPhone,
    required String newPhoneE164,
  }) async {
    final updated = await _repo.updateContactOnDevice(
      contactId: contactId,
      previousName: previousName,
      previousPhoneE164: previousPhoneE164,
      newDisplayName: newDisplayName,
      newRawPhone: newRawPhone,
      newPhoneE164: newPhoneE164,
    );
    if (updated != null) {
      state = state.copyWith(allContacts: _repo.contacts);
    }
    return updated;
  }
}

class _StubAuthController extends AuthController {
  @override
  AuthState build() => const AuthState();
}

class _SpySyncController extends SyncController {
  _SpySyncController([this._syncCompleter]);

  final Completer<void>? _syncCompleter;
  int syncCalls = 0;

  @override
  SyncUiState build() => const SyncUiState();

  @override
  Future<SyncResult> syncNow({bool silent = false, int? expectedEpoch}) async {
    syncCalls++;
    if (_syncCompleter != null && !_syncCompleter.isCompleted) {
      await _syncCompleter.future;
    }
    return const SyncResult();
  }
}

class _StubUpdateController extends AppUpdateController {
  @override
  AppUpdateState build() => AppUpdateState(
    installedVersion: const AppVersion(major: 1, minor: 17, patch: 0),
  );

  @override
  Future<bool> checkForUpdate({bool silent = true}) async => false;
}

List<AppointmentEntity> _sampleAppointments(DateTime day, {int count = 8}) {
  return List<AppointmentEntity>.generate(count, (int i) {
    final start = DateTime(day.year, day.month, day.day, 9 + i, 0);
    return AppointmentEntity(
      id: i + 1,
      syncId: 'sync-${i + 1}',
      clientId: i + 10,
      clientSyncId: 'client-${i + 10}',
      clientName: 'Paciente ${i + 1}',
      clientRawPhone: '461100000$i',
      clientPhoneE164: '52461100000$i',
      title: 'Consulta ${i + 1}',
      startTime: start,
      endTime: start.add(const Duration(minutes: 45)),
      reminderSent: false,
      syncStatus: AppointmentSyncStatus.synced,
      lastModified: DateTime(2026, 12, 1),
    );
  });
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

  group('Phone-less patients & normalize contact workflow', () {
    test('LocalAppointmentsDatasource & CalendarEventMetadataCodec isolate distinct phone-less clients', () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final ds = LocalAppointmentsDatasource(db);

      final ana = await ds.createAppointmentOffline(
        AppointmentInput(
          clientName: 'Ana Sin Tel',
          clientRawPhone: '',
          clientPhoneE164: '',
          title: 'Valoración',
          startTime: DateTime(2026, 12, 15, 10),
          endTime: DateTime(2026, 12, 15, 11),
        ),
      );
      final luis = await ds.createAppointmentOffline(
        AppointmentInput(
          clientName: 'Luis Sin Tel',
          clientRawPhone: '',
          clientPhoneE164: '',
          title: 'Seguimiento',
          startTime: DateTime(2026, 12, 15, 12),
          endTime: DateTime(2026, 12, 15, 13),
        ),
      );

      expect(ana.clientId, isNot(equals(luis.clientId)));
      expect(ana.hasValidWhatsAppPhone, isFalse);
      expect(luis.hasValidWhatsAppPhone, isFalse);

      final encodedDesc = CalendarEventMetadataCodec.encodeDescription(
        clientName: ana.clientName,
        clientPhoneE164: ana.clientPhoneE164,
        title: ana.title,
      );
      final decoded = CalendarEventMetadataCodec.decodeEvent(
        summary: CalendarEventMetadataCodec.buildEventSummary(
          title: ana.title,
          clientName: ana.clientName,
        ),
        description: encodedDesc,
      );
      expect(decoded.clientName, 'Ana Sin Tel');
      expect(decoded.clientPhoneE164, isEmpty);
    });

    testWidgets(
      'ContactPickerSheet allows saving manual contact without phone to Google Contacts',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        mockPlatformHaptics();
        final fakeRepo = _FakeContactsRepository();
        ContactEntity? pickedResult;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              contactsControllerProvider.overrideWith(
                () => _StubContactsController(fakeRepo),
              ),
              clientsListProvider.overrideWith(
                (Ref ref) =>
                    Stream<List<ClientEntity>>.value(const <ClientEntity>[]),
              ),
              appPreferencesProvider.overrideWith(
                (Ref ref) => Stream<AppPreferencesEntity>.value(
                  AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                ),
              ),
              authControllerProvider.overrideWith(_StubAuthController.new),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Builder(
                builder: (BuildContext context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () async {
                        pickedResult = await ContactPickerSheet.show(context);
                      },
                      child: const Text('Open Picker'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();

        // Enter manual mode.
        await tester.tap(find.text('Manual'));
        await tester.pumpAndSettle();

        expect(find.text('Teléfono / WhatsApp (opcional)'), findsOneWidget);
        expect(find.textContaining('Sin teléfono:'), findsOneWidget);

        // Enter ONLY a name and leave phone blank.
        await tester.enterText(
          find.byType(TextFormField).first,
          'Elena Morales',
        );
        await tester.pumpAndSettle();

        final saveButton = find.textContaining('Guardar y usar');
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        expect(fakeRepo.savedCalls, hasLength(1));
        expect(fakeRepo.savedCalls.single.displayName, 'Elena Morales');
        expect(fakeRepo.savedCalls.single.rawPhone, isEmpty);
        expect(fakeRepo.savedCalls.single.phoneE164, isEmpty);
        expect(pickedResult, isNotNull);
        expect(pickedResult!.displayName, 'Elena Morales');
        expect(pickedResult!.hasValidWhatsAppPhone, isFalse);
      },
    );

    testWidgets(
      'AppointmentCard disables reminder icon when phone is missing and opens NormalizeContactPhoneDialog to add it',
      (WidgetTester tester) async {
        mockPlatformHaptics();
        final fakeContactsRepo = _FakeContactsRepository(
          initialContacts: const <ContactEntity>[
            ContactEntity(
              id: 'gc_elena',
              displayName: 'Elena Morales',
              rawPhone: '',
              phoneE164: '',
              isGoogleAccount: true,
              accountName: 'clinic@gmail.com',
            ),
          ],
        );
        final initialClient = ClientEntity(
          id: 42,
          syncId: 'client-42',
          googleContactId: 'gc_elena',
          name: 'Elena Morales',
          rawPhone: '',
          phoneE164: '',
          syncStatus: AppointmentSyncStatus.synced,
          lastModified: DateTime(2026, 12, 1),
        );
        final fakeClientsRepo = _FakeClientsRepository(initialClient);
        addTearDown(fakeClientsRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              contactsControllerProvider.overrideWith(
                () => _StubContactsController(fakeContactsRepo),
              ),
              clientsRepositoryProvider.overrideWithValue(fakeClientsRepo),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: Consumer(
                  builder: (BuildContext context, WidgetRef ref, _) {
                    return StreamBuilder<List<ClientEntity>>(
                      stream: fakeClientsRepo.watchClients(),
                      initialData: <ClientEntity>[initialClient],
                      builder: (_, AsyncSnapshot<List<ClientEntity>> snap) {
                        final client = snap.data!.single;
                        final appt = AppointmentEntity(
                          id: 99,
                          syncId: 'appt-99',
                          clientId: client.id,
                          clientSyncId: client.syncId,
                          clientName: client.name,
                          clientRawPhone: client.rawPhone,
                          clientPhoneE164: client.phoneE164,
                          clientGoogleContactId: client.googleContactId,
                          title: 'Consulta General',
                          startTime: DateTime(2026, 12, 15, 10),
                          endTime: DateTime(2026, 12, 15, 11),
                          reminderSent: false,
                          syncStatus: AppointmentSyncStatus.synced,
                          lastModified: DateTime(2026, 12, 1),
                        );
                        return AppointmentCard(
                          appointment: appt,
                          onTap: () {},
                          onWhatsAppTap: () {},
                          onMissingPhoneTap: () =>
                              NormalizeContactPhoneDialog.show(
                                context,
                                clientId: appt.clientId,
                                clientName: appt.clientName,
                                clientGoogleContactId:
                                    appt.clientGoogleContactId,
                                initialRawPhone: appt.clientRawPhone,
                                initialPhoneE164: appt.clientPhoneE164,
                                appointment: appt,
                              ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final missingBtnFinder = find.byKey(
          const ValueKey<String>('appointment_missing_phone_btn_99'),
        );
        expect(missingBtnFinder, findsOneWidget);
        expect(find.byIcon(Icons.comments_disabled_outlined), findsOneWidget);
        expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);

        // Tap disabled reminder action -> popup opens to normalize contact.
        await tester.tap(missingBtnFinder);
        await tester.pumpAndSettle();

        expect(find.text('Normalizar contacto'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey<String>('normalize_phone_field')),
          '461 123 4567',
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Listo'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('normalize_save_button')),
        );
        await tester.pumpAndSettle();

        expect(fakeClientsRepo.currentClient.phoneE164, '524611234567');
        expect(fakeContactsRepo.contacts.single.phoneE164, '524611234567');
        expect(missingBtnFinder, findsNothing);
        expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);
      },
    );
  });

  group(
    'AgendaScreen scroll-driven panel without pull-to-refresh conflict',
    () {
      testWidgets(
        'scrolling appointments list expands panel to NUDGE and scrolling back up restores header without triggering pull-to-refresh; subsequent pull refreshes',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(412, 820);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          mockPlatformHaptics();

          final syncCompleter = Completer<void>();
          final spySync = _SpySyncController(syncCompleter);
          final contactsRepo = _FakeContactsRepository();
          final today = DateTime(2026, 12, 14);
          final appointments = _sampleAppointments(today, count: 8);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                selectedDateProvider.overrideWith((Ref ref) => today),
                authControllerProvider.overrideWith(_StubAuthController.new),
                syncControllerProvider.overrideWith(() => spySync),
                contactsControllerProvider.overrideWith(
                  () => _StubContactsController(contactsRepo),
                ),
                appUpdateControllerProvider.overrideWith(
                  _StubUpdateController.new,
                ),
                appPreferencesProvider.overrideWith(
                  (Ref ref) => Stream<AppPreferencesEntity>.value(
                    AppPreferencesEntity(updatedAt: DateTime.utc(2026)),
                  ),
                ),
                selectedDayAppointmentsProvider.overrideWith(
                  (Ref ref) =>
                      Stream<List<AppointmentEntity>>.value(appointments),
                ),
                tomorrowAppointmentsProvider.overrideWith(
                  (Ref ref) => Stream<List<AppointmentEntity>>.value(
                    const <AppointmentEntity>[],
                  ),
                ),
                agendaWindowAppointmentsProvider.overrideWith(
                  (Ref ref) =>
                      Stream<List<AppointmentEntity>>.value(appointments),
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

          final pillFinder = find.byKey(
            const ValueKey<String>('agenda_expand_pill'),
          );
          final verticalListFinder = find.byWidgetPredicate(
            (Widget w) => w is ListView && w.scrollDirection == Axis.vertical,
          );
          expect(pillFinder, findsOneWidget);
          expect(verticalListFinder, findsOneWidget);

          final initialPillTop = tester.getTopLeft(pillFinder).dy;
          final initialNudgeBottom = tester
              .getBottomLeft(find.text('NUDGE'))
              .dy;
          expect(initialPillTop, greaterThan(initialNudgeBottom + 120));

          // 1. Scroll down inside appointments list -> panel automatically slides UP to NUDGE.
          await tester.drag(verticalListFinder, const Offset(0, -340));
          await tester.pump();
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }

          final collapsedPillTop = tester.getTopLeft(pillFinder).dy;
          expect(collapsedPillTop, lessThan(initialPillTop - 100));
          expect(collapsedPillTop, lessThan(initialNudgeBottom + 60));
          expect(spySync.syncCalls, 0);

          // Scroll back to the top of the list cleanly if we scrolled past top.
          final scrollable = tester.state<ScrollableState>(
            find.descendant(
              of: verticalListFinder,
              matching: find.byType(Scrollable),
            ),
          );
          scrollable.position.jumpTo(0);
          await tester.pump();

          // 2. Pull down at offset 0 while panel is expanded -> reveals calendar WITHOUT triggering PTR.
          await tester.drag(verticalListFinder, const Offset(0, 320));
          await tester.pump();
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }

          final restoredPillTop = tester.getTopLeft(pillFinder).dy;
          expect(restoredPillTop, greaterThan(collapsedPillTop + 100));
          expect(spySync.syncCalls, 0);
          expect(
            find.byKey(const ValueKey<String>('expressive_refresh_badge')),
            findsNothing,
          );

          // 3. Pull down again now that header is already open -> triggers pull-to-refresh cleanly!
          await tester.fling(verticalListFinder, const Offset(0, 320), 800);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));

          expect(spySync.syncCalls, 1);
          expect(
            find.byKey(const ValueKey<String>('expressive_refresh_badge')),
            findsOneWidget,
          );

          syncCompleter.complete();
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('expressive_refresh_badge')),
            findsNothing,
          );
        },
      );

      testWidgets(
        'empty day swipe up expands panel and swipe down restores header without triggering pull-to-refresh',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(412, 820);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          mockPlatformHaptics();

          final spySync = _SpySyncController();
          final contactsRepo = _FakeContactsRepository();
          final today = DateTime(2026, 12, 14);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                selectedDateProvider.overrideWith((Ref ref) => today),
                authControllerProvider.overrideWith(_StubAuthController.new),
                syncControllerProvider.overrideWith(() => spySync),
                contactsControllerProvider.overrideWith(
                  () => _StubContactsController(contactsRepo),
                ),
                appUpdateControllerProvider.overrideWith(
                  _StubUpdateController.new,
                ),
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

          final pillFinder = find.byKey(
            const ValueKey<String>('agenda_expand_pill'),
          );
          final verticalListFinder = find.byWidgetPredicate(
            (Widget w) => w is ListView && w.scrollDirection == Axis.vertical,
          );
          final initialPillTop = tester.getTopLeft(pillFinder).dy;

          await tester.drag(verticalListFinder, const Offset(0, -320));
          await tester.pump();
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }

          final collapsedPillTop = tester.getTopLeft(pillFinder).dy;
          expect(collapsedPillTop, lessThan(initialPillTop - 100));
          expect(spySync.syncCalls, 0);

          await tester.drag(verticalListFinder, const Offset(0, 320));
          await tester.pump();
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }

          final restoredPillTop = tester.getTopLeft(pillFinder).dy;
          expect(restoredPillTop, greaterThan(collapsedPillTop + 100));
          expect(spySync.syncCalls, 0);
        },
      );
    },
  );
}
