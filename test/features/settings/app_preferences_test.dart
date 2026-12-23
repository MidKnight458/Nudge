import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

class _InMemorySettingsFirestore implements FirestoreSyncDatasource {
  CloudSettingsDocument? storedSettings;

  @override
  Future<CloudSettingsDocument?> fetchSettings(String userId) async =>
      storedSettings;

  @override
  Future<void> upsertSettings(
    String userId,
    CloudSettingsDocument document,
  ) async {
    storedSettings = document;
  }

  @override
  Stream<CloudSettingsDocument?> watchSettings(String userId) =>
      const Stream<CloudSettingsDocument?>.empty();

  @override
  Future<List<CloudAppointmentDocument>> fetchAppointments(
    String userId,
  ) async => const <CloudAppointmentDocument>[];

  @override
  Stream<List<CloudAppointmentDocument>> watchAppointments(String userId) =>
      const Stream<List<CloudAppointmentDocument>>.empty();

  @override
  Future<void> upsertAppointment(
    String userId,
    CloudAppointmentDocument document,
  ) async {}

  @override
  Future<void> markAppointmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? googleCalendarEventId,
  }) async {}

  @override
  Future<void> markTemplateDeleted(
    String userId, {
    required String templateId,
    required DateTime deletedAt,
  }) async {}

  @override
  Future<List<CloudTemplateDocument>> fetchTemplates(String userId) async =>
      const <CloudTemplateDocument>[];

  @override
  Stream<List<CloudTemplateDocument>> watchTemplates(String userId) =>
      const Stream<List<CloudTemplateDocument>>.empty();

  @override
  Future<void> upsertTemplate(
    String userId,
    CloudTemplateDocument document,
  ) async {}

  @override
  Future<List<CloudClientDocument>> fetchClients(String userId) async =>
      const <CloudClientDocument>[];

  @override
  Stream<List<CloudClientDocument>> watchClients(String userId) =>
      const Stream<List<CloudClientDocument>>.empty();

  @override
  Future<void> upsertClient(
    String userId,
    CloudClientDocument document,
  ) async {}

  @override
  Future<void> markClientDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
  }) async {}

  @override
  Future<List<CloudAttachmentDocument>> fetchClientAttachments(
    String userId,
  ) async => const <CloudAttachmentDocument>[];

  @override
  Stream<List<CloudAttachmentDocument>> watchClientAttachments(String userId) =>
      const Stream<List<CloudAttachmentDocument>>.empty();

  @override
  Future<void> upsertClientAttachment(
    String userId,
    CloudAttachmentDocument document,
  ) async {}

  @override
  Future<void> markClientAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  }) async {}

  @override
  Future<List<CloudWorkerAttachmentDocument>> fetchWorkerAttachments(
    String userId,
  ) async => const <CloudWorkerAttachmentDocument>[];

  @override
  Stream<List<CloudWorkerAttachmentDocument>> watchWorkerAttachments(
    String userId,
  ) => const Stream<List<CloudWorkerAttachmentDocument>>.empty();

  @override
  Future<void> upsertWorkerAttachment(
    String userId,
    CloudWorkerAttachmentDocument document,
  ) async {}

  @override
  Future<void> markWorkerAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  }) async {}
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('ScheduleConfig', () {
    test('generateSlots creates sorted 30-minute intervals like 16:30, 17:00, 17:30', () {
      final slots = ScheduleConfig.generateSlots(
        startMinutes: 16 * 60 + 30,
        endMinutes: 17 * 60 + 30,
        intervalMinutes: 30,
      );

      expect(slots, <int>[990, 1020, 1050]);
      expect(slots.map(ScheduleConfig.formatMinutesOfDay).toList(), <String>[
        '16:30',
        '17:00',
        '17:30',
      ]);
    });

    test(
      'availableSlotsForDay hides occupied slot 16:30 leaving 17:00 and 17:30',
      () {
        const config = ScheduleConfig(
          defaultSlotDurationMinutes: 30,
          slotMinutesFromMidnight: <int>[990, 1020, 1050],
        );
        final day = DateTime(2026, 12, 1);
        final taken = AppointmentEntity(
          id: 7,
          syncId: 'appt-1',
          clientId: 1,
          clientName: 'Paciente',
          clientRawPhone: '5512345678',
          clientPhoneE164: '5215512345678',
          title: 'Terapia',
          startTime: DateTime(2026, 12, 1, 16, 30),
          endTime: DateTime(2026, 12, 1, 17, 0),
          reminderSent: false,
          syncStatus: AppointmentSyncStatus.synced,
          lastModified: DateTime(2026, 12, 1, 9, 0),
        );

        final remaining = config.availableSlotsForDay(
          day: day,
          dayAppointments: <AppointmentEntity>[taken],
        );
        expect(remaining, <int>[1020, 1050]);

        // When editing appointment id 7, its own 16:30 slot remains selectable.
        final whileEditing = config.availableSlotsForDay(
          day: day,
          dayAppointments: <AppointmentEntity>[taken],
          excludeAppointmentId: 7,
        );
        expect(whileEditing, <int>[990, 1020, 1050]);
      },
    );

    test('multi-worker mode blocks overlapping slots only on the same worker and allows overlap across different workers', () {
      const config = ScheduleConfig(
        defaultSlotDurationMinutes: 30,
        slotMinutesFromMidnight: <int>[990, 1020, 1050],
      );
      final day = DateTime(2026, 12, 1);
      final workerATaken = AppointmentEntity(
        id: 1,
        syncId: 'appt-w1',
        workerId: 'worker_a',
        clientId: 1,
        clientName: 'Cliente A',
        clientRawPhone: '5511111111',
        clientPhoneE164: '5215511111111',
        title: 'Corte',
        startTime: DateTime(2026, 12, 1, 16, 30),
        endTime: DateTime(2026, 12, 1, 17, 0),
        reminderSent: false,
        syncStatus: AppointmentSyncStatus.synced,
        lastModified: DateTime(2026, 12, 1, 9, 0),
      );

      // Worker A sees 16:30 occupied, leaving 17:00 and 17:30.
      expect(
        config.availableSlotsForDay(
          day: day,
          dayAppointments: <AppointmentEntity>[workerATaken],
          multiWorkerEnabled: true,
          workerId: 'worker_a',
        ),
        <int>[1020, 1050],
      );

      // Worker B sees all slots (including 16:30!) available.
      expect(
        config.availableSlotsForDay(
          day: day,
          dayAppointments: <AppointmentEntity>[workerATaken],
          multiWorkerEnabled: true,
          workerId: 'worker_b',
        ),
        <int>[990, 1020, 1050],
      );

      // Direct custom-time conflict checker.
      final sameWorkerConflict = ScheduleConfig.findConflictingAppointment(
        startTime: DateTime(2026, 12, 1, 16, 45),
        endTime: DateTime(2026, 12, 1, 17, 15),
        dayAppointments: <AppointmentEntity>[workerATaken],
        multiWorkerEnabled: true,
        workerId: 'worker_a',
      );
      expect(sameWorkerConflict?.id, 1);

      final otherWorkerConflict = ScheduleConfig.findConflictingAppointment(
        startTime: DateTime(2026, 12, 1, 16, 45),
        endTime: DateTime(2026, 12, 1, 17, 15),
        dayAppointments: <AppointmentEntity>[workerATaken],
        multiWorkerEnabled: true,
        workerId: 'worker_b',
      );
      expect(otherWorkerConflict, isNull);

      // Editing the same appointment excludes itself from conflict check.
      final editingSelf = ScheduleConfig.findConflictingAppointment(
        startTime: DateTime(2026, 12, 1, 16, 30),
        endTime: DateTime(2026, 12, 1, 17, 0),
        dayAppointments: <AppointmentEntity>[workerATaken],
        excludeAppointmentId: 1,
        multiWorkerEnabled: true,
        workerId: 'worker_a',
      );
      expect(editingSelf, isNull);
    });
  });

  group('NonWorkingPeriod & WorkerColorPalette', () {
    test('normalizes single days and ranges and checks date membership', () {
      final range = NonWorkingPeriod.fromDates(
        id: 'vac_1',
        label: 'Vacaciones de invierno',
        // Intentionally inverted to verify normalization.
        start: DateTime(2026, 12, 28, 18, 0),
        end: DateTime(2026, 12, 20, 8, 0),
      );
      expect(range.startDate, '2026-12-20');
      expect(range.endDate, '2026-12-28');
      expect(range.isSingleDay, isFalse);
      expect(range.containsDate(DateTime(2026, 12, 19)), isFalse);
      expect(range.containsDate(DateTime(2026, 12, 20)), isTrue);
      expect(range.containsDate(DateTime(2026, 12, 24)), isTrue);
      expect(range.containsDate(DateTime(2026, 12, 28)), isTrue);
      expect(range.containsDate(DateTime(2026, 12, 29)), isFalse);

      final single = NonWorkingPeriod.fromDates(
        id: 'hol_1',
        label: 'Año nuevo',
        start: DateTime(2027, 1, 1),
        end: DateTime(2027, 1, 1),
      );
      expect(single.isSingleDay, isTrue);
      expect(single.containsDate(DateTime(2027, 1, 1)), isTrue);
      expect(single.containsDate(DateTime(2027, 1, 2)), isFalse);

      final decoded = NonWorkingPeriod.decodeList(
        NonWorkingPeriod.encodeList(<NonWorkingPeriod>[single, range]),
      );
      expect(decoded, <NonWorkingPeriod>[range, single]);
    });

    test('assigns distinct Google Calendar color IDs across all 11 palette options', () {
      expect(WorkerColorPalette.options.length, 11);
      final used = <String>[];
      for (var i = 0; i < 11; i++) {
        final next = WorkerColorPalette.nextUnusedColorId(used);
        expect(WorkerColorPalette.isValidColorId(next), isTrue);
        expect(used, isNot(contains(next)));
        used.add(next);
      }
      // 12th wraps cleanly back to the start of the palette.
      expect(
        WorkerColorPalette.nextUnusedColorId(used),
        WorkerColorPalette.options.first.colorId,
      );
    });
  });

  group('SettingsRepository sync', () {
    test('persists custom labels, services, schedule, non-working periods, and multi-worker settings across devices', () async {
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      final cloud = _InMemorySettingsFirestore();

      try {
        final repoA = SettingsRepository(
          dbA,
          firestoreDatasource: cloud,
          currentUserId: () => 'uid_1',
          isOnline: () async => true,
        );
        final repoB = SettingsRepository(
          dbB,
          firestoreDatasource: cloud,
          currentUserId: () => 'uid_1',
          isOnline: () async => true,
        );

        await repoA.saveClientLabels(plural: 'Pacientes', singular: 'Paciente');
        await repoA.saveServices(const <CustomServiceItem>[
          CustomServiceItem(
            id: 'svc_1',
            name: 'Terapia física',
            durationMinutes: 45,
          ),
        ]);
        await repoA.saveSchedule(
          const ScheduleConfig(
            defaultSlotDurationMinutes: 30,
            slotMinutesFromMidnight: <int>[990, 1020, 1050],
          ),
        );
        await repoA.saveNonWorkingPeriods(<NonWorkingPeriod>[
          NonWorkingPeriod.fromDates(
            id: 'vac_1',
            label: 'Vacaciones',
            start: DateTime(2026, 12, 24),
            end: DateTime(2026, 12, 26),
          ),
        ]);
        await repoA.saveMultiWorkerSettings(
          enabled: true,
          workers: const <WorkerProfile>[
            WorkerProfile(id: 'w1', name: 'Dra. Ana', colorId: '7'),
            WorkerProfile(id: 'w2', name: 'Dr. Luis', colorId: '2'),
          ],
        );

        // Fresh Device B runs initial sync: must pull all Device A settings.
        await repoB.syncWithCloud();

        final prefsB = await repoB.getPreferences();
        expect(prefsB.clientLabelPlural, 'Pacientes');
        expect(prefsB.clientLabelSingular, 'Paciente');
        expect(prefsB.services.single.name, 'Terapia física');
        expect(prefsB.services.single.durationMinutes, 45);
        expect(prefsB.schedule.slotMinutesFromMidnight, <int>[990, 1020, 1050]);
        expect(prefsB.nonWorkingPeriods.single.label, 'Vacaciones');
        expect(prefsB.isNonWorkingDay(DateTime(2026, 12, 25)), isTrue);
        expect(prefsB.multiWorkerEnabled, isTrue);
        expect(prefsB.isMultiWorkerActive, isTrue);
        expect(prefsB.workers.length, 2);
        expect(prefsB.workerById('w1')?.name, 'Dra. Ana');
        expect(prefsB.workerById('w2')?.colorId, '2');
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });
  });

  group('AppDatabase v3 -> v4 migration', () {
    test(
      'upgrades existing v3 SQLite tables cleanly without losing rows',
      () async {
        final executor = NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('''
            CREATE TABLE clients (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              sync_id TEXT NOT NULL UNIQUE,
              google_contact_id TEXT UNIQUE,
              name TEXT NOT NULL,
              raw_phone TEXT NOT NULL,
              phone_e164 TEXT NOT NULL,
              general_notes TEXT,
              sync_status TEXT NOT NULL DEFAULT 'synced',
              last_modified INTEGER NOT NULL
            );
          ''');
            rawDb.execute('''
            CREATE TABLE appointments (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              sync_id TEXT NOT NULL UNIQUE,
              google_calendar_event_id TEXT UNIQUE,
              client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
              title TEXT NOT NULL,
              notes TEXT,
              start_time INTEGER NOT NULL,
              end_time INTEGER NOT NULL,
              reminder_sent INTEGER NOT NULL DEFAULT 0,
              sync_status TEXT NOT NULL DEFAULT 'synced',
              last_modified INTEGER NOT NULL
            );
          ''');
            rawDb.execute('''
            CREATE TABLE client_attachments (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              sync_id TEXT NOT NULL UNIQUE,
              client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
              file_name TEXT NOT NULL,
              mime_type TEXT NOT NULL,
              size_bytes INTEGER NOT NULL DEFAULT 0,
              local_path TEXT,
              drive_file_id TEXT,
              sync_status TEXT NOT NULL DEFAULT 'pending_create',
              created_at INTEGER NOT NULL,
              last_modified INTEGER NOT NULL
            );
          ''');
            rawDb.execute('''
            CREATE TABLE app_settings (
              id INTEGER PRIMARY KEY DEFAULT 1,
              client_label_plural TEXT NOT NULL DEFAULT 'Clientes',
              client_label_singular TEXT NOT NULL DEFAULT 'Cliente',
              services_json TEXT NOT NULL DEFAULT '[]',
              schedule_json TEXT NOT NULL DEFAULT '{}',
              updated_at INTEGER NOT NULL
            );
          ''');
            rawDb.execute('''
            CREATE TABLE sync_metadata (
              id INTEGER PRIMARY KEY DEFAULT 1,
              sync_token TEXT,
              last_sync_timestamp INTEGER,
              last_account_uid TEXT
            );
          ''');
            rawDb.execute('''
            CREATE TABLE reminder_templates (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              body TEXT NOT NULL,
              updated_at INTEGER NOT NULL
            );
          ''');
            rawDb.execute('''
            INSERT INTO clients (id, sync_id, name, raw_phone, phone_e164, last_modified)
            VALUES (1, 'phone-5215512345678', 'Cliente Legado', '5512345678', '5215512345678', 1700000000);
          ''');
            rawDb.execute('''
            INSERT INTO appointments (id, sync_id, client_id, title, start_time, end_time, reminder_sent, sync_status, last_modified)
            VALUES (10, 'legacy-sync-10', 1, 'Consulta v3', 1765000000, 1765001800, 1, 'synced', 1700000000);
          ''');
            rawDb.execute('''
            INSERT INTO app_settings (id, client_label_plural, client_label_singular, services_json, schedule_json, updated_at)
            VALUES (1, 'Pacientes', 'Paciente', '[]', '{}', 1700000000);
          ''');
            rawDb.execute('''
            INSERT INTO sync_metadata (id, last_account_uid) VALUES (1, 'uid_legacy');
          ''');
            rawDb.execute('''
            INSERT INTO reminder_templates (id, name, body, updated_at)
            VALUES ('${AppConstants.tomorrowTemplateId}', 'Confirmación', 'Hola {cliente}', 1700000000);
          ''');
            rawDb.execute('PRAGMA user_version = 3;');
          },
        );

        final db = AppDatabase(executor);
        try {
          final settingsRepo = SettingsRepository(db);
          final localAppts = LocalAppointmentsDatasource(db);

          final prefs = await settingsRepo.getPreferences();
          expect(prefs.clientLabelPlural, 'Pacientes');
          expect(prefs.nonWorkingPeriods, isEmpty);
          expect(prefs.multiWorkerEnabled, isFalse);
          expect(prefs.workers, isEmpty);

          final appts = await localAppts.getAllActiveAppointments();
          expect(appts.length, 1);
          expect(appts.single.syncId, 'legacy-sync-10');
          expect(appts.single.workerId, isNull);
          expect(appts.single.clientName, 'Cliente Legado');

          // Verify writing new v4 columns works cleanly post-upgrade.
          await settingsRepo.saveMultiWorkerSettings(
            enabled: true,
            workers: const <WorkerProfile>[
              WorkerProfile(id: 'w1', name: 'Especialista 1', colorId: '6'),
            ],
          );
          final created = await localAppts.createAppointmentOffline(
            AppointmentInput(
              clientName: 'Nuevo Cliente',
              clientRawPhone: '5599887766',
              clientPhoneE164: '5215599887766',
              workerId: 'w1',
              title: 'Consulta v4',
              startTime: DateTime(2026, 12, 15, 10, 0),
              endTime: DateTime(2026, 12, 15, 10, 30),
            ),
          );
          expect(created.workerId, 'w1');
        } finally {
          await db.close();
        }
      },
    );
  });

  group('AppDatabase v4 -> v5 onboarding migration & persistence', () {
    test('upgrades v4 database with onboardingCompleted = true while fresh v5 starts false and account clear preserves it', () async {
      final upgradedExecutor = NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('''
              CREATE TABLE clients (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_contact_id TEXT UNIQUE,
                name TEXT NOT NULL,
                raw_phone TEXT NOT NULL,
                phone_e164 TEXT NOT NULL,
                general_notes TEXT,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE appointments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_calendar_event_id TEXT UNIQUE,
                worker_id TEXT,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                notes TEXT,
                start_time INTEGER NOT NULL,
                end_time INTEGER NOT NULL,
                reminder_sent INTEGER NOT NULL DEFAULT 0,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE client_attachments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                file_name TEXT NOT NULL,
                mime_type TEXT NOT NULL,
                size_bytes INTEGER NOT NULL DEFAULT 0,
                local_path TEXT,
                drive_file_id TEXT,
                sync_status TEXT NOT NULL DEFAULT 'pending_create',
                created_at INTEGER NOT NULL,
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE app_settings (
                id INTEGER PRIMARY KEY DEFAULT 1,
                client_label_plural TEXT NOT NULL DEFAULT 'Clientes',
                client_label_singular TEXT NOT NULL DEFAULT 'Cliente',
                services_json TEXT NOT NULL DEFAULT '[]',
                schedule_json TEXT NOT NULL DEFAULT '{}',
                non_working_periods_json TEXT NOT NULL DEFAULT '[]',
                multi_worker_enabled INTEGER NOT NULL DEFAULT 0,
                workers_json TEXT NOT NULL DEFAULT '[]',
                updated_at INTEGER NOT NULL
              );
              CREATE TABLE sync_metadata (
                id INTEGER PRIMARY KEY DEFAULT 1,
                sync_token TEXT,
                last_sync_timestamp INTEGER,
                last_account_uid TEXT
              );
              CREATE TABLE reminder_templates (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                body TEXT NOT NULL,
                updated_at INTEGER NOT NULL
              );
              INSERT INTO sync_metadata (id, last_account_uid) VALUES (1, 'uid_v4');
              PRAGMA user_version = 4;
            ''');
        },
      );

      final upgradedDb = AppDatabase(upgradedExecutor);
      final freshDb = AppDatabase(NativeDatabase.memory());
      try {
        final upgradedLocal = LocalAppointmentsDatasource(upgradedDb);
        final freshLocal = LocalAppointmentsDatasource(freshDb);

        // Existing v4 user skips onboarding automatically.
        expect(await upgradedLocal.isOnboardingCompleted(), isTrue);
        // Fresh install starts on onboarding until completed.
        expect(await freshLocal.isOnboardingCompleted(), isFalse);
        await freshLocal.setOnboardingCompleted(true);
        expect(await freshLocal.isOnboardingCompleted(), isTrue);

        // Switching accounts clears data without resetting onboardingCompleted.
        await freshLocal.clearAllLocalUserData();
        expect(await freshLocal.isOnboardingCompleted(), isTrue);
      } finally {
        await upgradedDb.close();
        await freshDb.close();
      }
    });
  });

  group('AppDatabase v5 -> v6 worker attachments migration', () {
    test('upgrades v5 database to v6 creating worker_attachments without losing rows', () async {
      final upgradedExecutor = NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('''
              CREATE TABLE clients (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_contact_id TEXT UNIQUE,
                name TEXT NOT NULL,
                raw_phone TEXT NOT NULL,
                phone_e164 TEXT NOT NULL,
                general_notes TEXT,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE appointments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_calendar_event_id TEXT UNIQUE,
                worker_id TEXT,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                notes TEXT,
                start_time INTEGER NOT NULL,
                end_time INTEGER NOT NULL,
                reminder_sent INTEGER NOT NULL DEFAULT 0,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE client_attachments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                file_name TEXT NOT NULL,
                mime_type TEXT NOT NULL,
                size_bytes INTEGER NOT NULL DEFAULT 0,
                local_path TEXT,
                drive_file_id TEXT,
                sync_status TEXT NOT NULL DEFAULT 'pending_create',
                created_at INTEGER NOT NULL,
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE app_settings (
                id INTEGER PRIMARY KEY DEFAULT 1,
                client_label_plural TEXT NOT NULL DEFAULT 'Clientes',
                client_label_singular TEXT NOT NULL DEFAULT 'Cliente',
                services_json TEXT NOT NULL DEFAULT '[]',
                schedule_json TEXT NOT NULL DEFAULT '{}',
                non_working_periods_json TEXT NOT NULL DEFAULT '[]',
                multi_worker_enabled INTEGER NOT NULL DEFAULT 0,
                workers_json TEXT NOT NULL DEFAULT '[]',
                updated_at INTEGER NOT NULL
              );
              CREATE TABLE sync_metadata (
                id INTEGER PRIMARY KEY DEFAULT 1,
                sync_token TEXT,
                last_sync_timestamp INTEGER,
                last_account_uid TEXT,
                onboarding_completed INTEGER NOT NULL DEFAULT 1
              );
              CREATE TABLE reminder_templates (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                body TEXT NOT NULL,
                updated_at INTEGER NOT NULL
              );
              INSERT INTO sync_metadata (id, last_account_uid, onboarding_completed)
              VALUES (1, 'uid_v5', 1);
              PRAGMA user_version = 5;
            ''');
        },
      );

      final db = AppDatabase(upgradedExecutor);
      try {
        final local = LocalAppointmentsDatasource(db);
        expect(await local.isOnboardingCompleted(), isTrue);

        final now = DateTime.utc(2026, 12, 7, 12, 0);
        await db
            .into(db.workerAttachments)
            .insert(
              WorkerAttachmentsCompanion.insert(
                syncId: 'wa-1',
                workerId: 'w1',
                fileName: 'horario.pdf',
                mimeType: 'application/pdf',
                createdAt: now,
                lastModified: now,
              ),
            );
        final rows = await db.select(db.workerAttachments).get();
        expect(rows, hasLength(1));
        expect(rows.single.workerId, 'w1');
      } finally {
        await db.close();
      }
    });
  });

  group('AppDatabase v6 -> v7 auto-updates migration & persistence', () {
    test('upgrades v6 database with autoDownloadUpdates = false and preserves it across account switches', () async {
      final upgradedExecutor = NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('''
              CREATE TABLE clients (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_contact_id TEXT UNIQUE,
                name TEXT NOT NULL,
                raw_phone TEXT NOT NULL,
                phone_e164 TEXT NOT NULL,
                general_notes TEXT,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE appointments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_calendar_event_id TEXT UNIQUE,
                worker_id TEXT,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                notes TEXT,
                start_time INTEGER NOT NULL,
                end_time INTEGER NOT NULL,
                reminder_sent INTEGER NOT NULL DEFAULT 0,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE client_attachments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                file_name TEXT NOT NULL,
                mime_type TEXT NOT NULL,
                size_bytes INTEGER NOT NULL DEFAULT 0,
                local_path TEXT,
                drive_file_id TEXT,
                sync_status TEXT NOT NULL DEFAULT 'pending_create',
                created_at INTEGER NOT NULL,
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE worker_attachments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                worker_id TEXT NOT NULL,
                file_name TEXT NOT NULL,
                mime_type TEXT NOT NULL,
                size_bytes INTEGER NOT NULL DEFAULT 0,
                local_path TEXT,
                drive_file_id TEXT,
                sync_status TEXT NOT NULL DEFAULT 'pending_create',
                created_at INTEGER NOT NULL,
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE app_settings (
                id INTEGER PRIMARY KEY DEFAULT 1,
                client_label_plural TEXT NOT NULL DEFAULT 'Clientes',
                client_label_singular TEXT NOT NULL DEFAULT 'Cliente',
                services_json TEXT NOT NULL DEFAULT '[]',
                schedule_json TEXT NOT NULL DEFAULT '{}',
                non_working_periods_json TEXT NOT NULL DEFAULT '[]',
                multi_worker_enabled INTEGER NOT NULL DEFAULT 0,
                workers_json TEXT NOT NULL DEFAULT '[]',
                updated_at INTEGER NOT NULL
              );
              CREATE TABLE sync_metadata (
                id INTEGER PRIMARY KEY DEFAULT 1,
                sync_token TEXT,
                last_sync_timestamp INTEGER,
                last_account_uid TEXT,
                onboarding_completed INTEGER NOT NULL DEFAULT 1
              );
              CREATE TABLE reminder_templates (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                body TEXT NOT NULL,
                updated_at INTEGER NOT NULL
              );
              INSERT INTO sync_metadata (id, last_account_uid, onboarding_completed)
              VALUES (1, 'uid_v6', 1);
              PRAGMA user_version = 6;
            ''');
        },
      );

      final upgradedDb = AppDatabase(upgradedExecutor);
      final freshDb = AppDatabase(NativeDatabase.memory());
      try {
        final upgradedLocal = LocalAppointmentsDatasource(upgradedDb);
        final freshLocal = LocalAppointmentsDatasource(freshDb);

        expect(await upgradedLocal.isOnboardingCompleted(), isTrue);
        expect(await upgradedLocal.isAutoDownloadUpdatesEnabled(), isFalse);
        expect(await freshLocal.isAutoDownloadUpdatesEnabled(), isFalse);

        await upgradedLocal.setAutoDownloadUpdates(true);
        expect(await upgradedLocal.isAutoDownloadUpdatesEnabled(), isTrue);

        // Switching Google accounts clears user-scoped data while preserving auto-updates.
        await upgradedLocal.clearAllLocalUserData();
        expect(await upgradedLocal.isAutoDownloadUpdatesEnabled(), isTrue);
        expect(await upgradedLocal.isOnboardingCompleted(), isTrue);
      } finally {
        await upgradedDb.close();
        await freshDb.close();
      }
    });
  });

  group('AppDatabase v8 -> v9 appearance migration & persistence', () {
    test('upgrades v8 database with appearance defaults and preserves custom theme + AMOLED across account switches', () async {
      final v8Executor = NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('''
              CREATE TABLE clients (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_contact_id TEXT UNIQUE,
                name TEXT NOT NULL,
                raw_phone TEXT NOT NULL,
                phone_e164 TEXT NOT NULL,
                general_notes TEXT,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE appointments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                google_calendar_event_id TEXT UNIQUE,
                worker_id TEXT,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                notes TEXT,
                start_time INTEGER NOT NULL,
                end_time INTEGER NOT NULL,
                reminder_sent INTEGER NOT NULL DEFAULT 0,
                sync_status TEXT NOT NULL DEFAULT 'synced',
                created_at INTEGER,
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE client_attachments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
                file_name TEXT NOT NULL,
                mime_type TEXT NOT NULL,
                size_bytes INTEGER NOT NULL DEFAULT 0,
                local_path TEXT,
                drive_file_id TEXT,
                sync_status TEXT NOT NULL DEFAULT 'pending_create',
                created_at INTEGER NOT NULL,
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE worker_attachments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sync_id TEXT NOT NULL UNIQUE,
                worker_id TEXT NOT NULL,
                file_name TEXT NOT NULL,
                mime_type TEXT NOT NULL,
                size_bytes INTEGER NOT NULL DEFAULT 0,
                local_path TEXT,
                drive_file_id TEXT,
                sync_status TEXT NOT NULL DEFAULT 'pending_create',
                created_at INTEGER NOT NULL,
                last_modified INTEGER NOT NULL
              );
              CREATE TABLE app_settings (
                id INTEGER PRIMARY KEY DEFAULT 1,
                client_label_plural TEXT NOT NULL DEFAULT 'Clientes',
                client_label_singular TEXT NOT NULL DEFAULT 'Cliente',
                services_json TEXT NOT NULL DEFAULT '[]',
                schedule_json TEXT NOT NULL DEFAULT '{}',
                non_working_periods_json TEXT NOT NULL DEFAULT '[]',
                multi_worker_enabled INTEGER NOT NULL DEFAULT 0,
                workers_json TEXT NOT NULL DEFAULT '[]',
                updated_at INTEGER NOT NULL
              );
              CREATE TABLE sync_metadata (
                id INTEGER PRIMARY KEY DEFAULT 1,
                sync_token TEXT,
                last_sync_timestamp INTEGER,
                last_account_uid TEXT,
                onboarding_completed INTEGER NOT NULL DEFAULT 1,
                auto_download_updates INTEGER NOT NULL DEFAULT 1
              );
              CREATE TABLE reminder_templates (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                body TEXT NOT NULL,
                updated_at INTEGER NOT NULL
              );
              INSERT INTO sync_metadata (
                id, last_account_uid, onboarding_completed, auto_download_updates
              ) VALUES (1, 'uid_v8', 1, 1);
              PRAGMA user_version = 8;
            ''');
        },
      );

      final upgradedDb = AppDatabase(v8Executor);
      try {
        final local = LocalAppointmentsDatasource(upgradedDb);

        expect(
          await local.getAppearancePreferences(),
          const AppearancePreferences(),
        );
        expect(await local.isOnboardingCompleted(), isTrue);
        expect(await local.isAutoDownloadUpdatesEnabled(), isTrue);

        const customized = AppearancePreferences(
          themeMode: ThemeMode.dark,
          useDynamicColor: false,
          seedColorValue: 0xFF059669,
          useAmoledBlack: true,
        );
        await local.saveAppearancePreferences(customized);
        expect(await local.getAppearancePreferences(), customized);

        await local.clearAllLocalUserData();
        expect(await local.getAppearancePreferences(), customized);
        expect(await local.isOnboardingCompleted(), isTrue);
        expect(await local.isAutoDownloadUpdatesEnabled(), isTrue);
      } finally {
        await upgradedDb.close();
      }
    });
  });
}
