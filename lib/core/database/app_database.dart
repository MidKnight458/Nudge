import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Local client record backed by device Google Contacts or manual entry.
class Clients extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get syncId => text().unique()();
  TextColumn get googleContactId => text().nullable().unique()();
  TextColumn get name => text()();
  TextColumn get rawPhone => text()();
  TextColumn get phoneE164 => text()();
  TextColumn get generalNotes => text().nullable()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant(AppConstants.syncStatusSynced))();
  DateTimeColumn get lastModified => dateTime()();
}

/// Offline-first appointment record synchronized with Firestore and Google Calendar.
class Appointments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get syncId => text().unique()();
  TextColumn get googleCalendarEventId => text().nullable().unique()();
  TextColumn get workerId => text().nullable()();
  IntColumn get clientId =>
      integer().references(Clients, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime()();
  BoolColumn get reminderSent => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus =>
      text().withDefault(const Constant(AppConstants.syncStatusSynced))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get lastModified => dateTime()();
}

/// File attachment (image or PDF) associated with a [Clients] row and
/// synchronized via Google Drive + Cloud Firestore metadata.
class ClientAttachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get syncId => text().unique()();
  IntColumn get clientId =>
      integer().references(Clients, #id, onDelete: KeyAction.cascade)();
  TextColumn get fileName => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  TextColumn get localPath => text().nullable()();
  TextColumn get driveFileId => text().nullable()();
  TextColumn get syncStatus => text().withDefault(
    const Constant(AppConstants.syncStatusPendingCreate),
  )();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get lastModified => dateTime()();
}

/// File attachment (image or PDF) associated with a worker/agent profile
/// and synchronized via Google Drive + Cloud Firestore metadata.
class WorkerAttachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get syncId => text().unique()();
  TextColumn get workerId => text()();
  TextColumn get fileName => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  TextColumn get localPath => text().nullable()();
  TextColumn get driveFileId => text().nullable()();
  TextColumn get syncStatus => text().withDefault(
    const Constant(AppConstants.syncStatusPendingCreate),
  )();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get lastModified => dateTime()();
}

/// Singleton settings row storing custom client labels, services, and schedule.
@DataClassName('AppSettingsRecord')
class AppSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get clientLabelPlural => text().withDefault(
    const Constant(AppConstants.defaultClientLabelPlural),
  )();
  TextColumn get clientLabelSingular => text().withDefault(
    const Constant(AppConstants.defaultClientLabelSingular),
  )();
  TextColumn get servicesJson => text().withDefault(const Constant('[]'))();
  TextColumn get scheduleJson => text().withDefault(const Constant('{}'))();
  TextColumn get nonWorkingPeriodsJson =>
      text().withDefault(const Constant('[]'))();
  BoolColumn get multiWorkerEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get workersJson => text().withDefault(const Constant('[]'))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Singleton metadata row storing sync timestamps and last active Firebase UID.
@DataClassName('SyncMetadataRecord')
class SyncMetadata extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get syncToken => text().nullable()();
  DateTimeColumn get lastSyncTimestamp => dateTime().nullable()();
  TextColumn get lastAccountUid => text().nullable()();
  BoolColumn get onboardingCompleted =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get autoDownloadUpdates =>
      boolean().withDefault(const Constant(false))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  BoolColumn get useDynamicColor =>
      boolean().withDefault(const Constant(true))();
  IntColumn get themeSeedColor => integer().withDefault(
    const Constant(AppConstants.fallbackSeedColorValue),
  )();
  BoolColumn get useAmoledBlack =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get biometricLockEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get biometricConfirmationMode =>
      text().withDefault(const Constant('instant'))();
  IntColumn get biometricLockTimeoutSeconds =>
      integer().withDefault(const Constant(0))();
  BoolColumn get hideWidgetDetailsWhenLocked =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get supporterBadgeEnabled =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Editable WhatsApp message templates stored locally.
class ReminderTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get body => text()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Application Drift database with offline-first persistence.
@DriftDatabase(
  tables: [
    Clients,
    Appointments,
    SyncMetadata,
    ReminderTemplates,
    ClientAttachments,
    WorkerAttachments,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await customStatement(
          'ALTER TABLE appointments ADD COLUMN sync_id TEXT',
        );
        await customStatement('''
          UPDATE appointments
          SET sync_id = CASE
            WHEN google_calendar_event_id IS NOT NULL
              AND length(trim(google_calendar_event_id)) > 0
              THEN 'gcal-' || replace(google_calendar_event_id, '/', '_')
            ELSE 'legacy-' || lower(hex(randomblob(8)))
          END
          WHERE sync_id IS NULL
        ''');
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_appointments_sync_id '
          'ON appointments (sync_id)',
        );
      }

      if (from < 3) {
        await customStatement('ALTER TABLE clients ADD COLUMN sync_id TEXT');
        await customStatement(
          'ALTER TABLE clients ADD COLUMN general_notes TEXT',
        );
        await customStatement(
          "ALTER TABLE clients ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'synced'",
        );
        await customStatement(
          'ALTER TABLE clients ADD COLUMN last_modified INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement('''
          UPDATE clients
          SET sync_id = CASE
            WHEN length(trim(phone_e164)) > 0
              AND id = (
                SELECT MIN(c2.id)
                FROM clients c2
                WHERE c2.phone_e164 = clients.phone_e164
              )
              THEN 'phone-' || phone_e164
            ELSE 'client-' || lower(hex(randomblob(8)))
          END
          WHERE sync_id IS NULL
        ''');
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_clients_sync_id '
          'ON clients (sync_id)',
        );
        await customStatement(
          'ALTER TABLE sync_metadata ADD COLUMN last_account_uid TEXT',
        );
        await m.createTable(clientAttachments);
        await m.createTable(appSettings);
        await customStatement('''
          UPDATE reminder_templates
          SET name = '${AppConstants.tomorrowTemplateName}'
          WHERE id = '${AppConstants.tomorrowTemplateId}'
        ''');
        await customStatement('''
          DELETE FROM reminder_templates
          WHERE id = '${AppConstants.confirmationTemplateId}'
        ''');
      }

      if (from < 4) {
        await _addColumnIfMissing('appointments', 'worker_id', 'TEXT');
        await _addColumnIfMissing(
          'app_settings',
          'non_working_periods_json',
          "TEXT NOT NULL DEFAULT '[]'",
        );
        await _addColumnIfMissing(
          'app_settings',
          'multi_worker_enabled',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _addColumnIfMissing(
          'app_settings',
          'workers_json',
          "TEXT NOT NULL DEFAULT '[]'",
        );
      }

      if (from < 5) {
        await _addColumnIfMissing(
          'sync_metadata',
          'onboarding_completed',
          'INTEGER NOT NULL DEFAULT 1',
        );
      }

      if (from < 6) {
        await m.createTable(workerAttachments);
      }

      if (from < 7) {
        await _addColumnIfMissing(
          'sync_metadata',
          'auto_download_updates',
          'INTEGER NOT NULL DEFAULT 0',
        );
      }

      if (from < 8) {
        await _addColumnIfMissing('appointments', 'created_at', 'INTEGER');
        await customStatement(
          'UPDATE appointments SET created_at = last_modified WHERE created_at IS NULL',
        );
      }

      if (from < 9) {
        await _addColumnIfMissing(
          'sync_metadata',
          'theme_mode',
          "TEXT NOT NULL DEFAULT 'system'",
        );
        await _addColumnIfMissing(
          'sync_metadata',
          'use_dynamic_color',
          'INTEGER NOT NULL DEFAULT 1',
        );
        await _addColumnIfMissing(
          'sync_metadata',
          'theme_seed_color',
          'INTEGER NOT NULL DEFAULT ${AppConstants.fallbackSeedColorValue}',
        );
        await _addColumnIfMissing(
          'sync_metadata',
          'use_amoled_black',
          'INTEGER NOT NULL DEFAULT 0',
        );
      }

      if (from < 10) {
        await _addColumnIfMissing(
          'sync_metadata',
          'biometric_lock_enabled',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _addColumnIfMissing(
          'sync_metadata',
          'biometric_confirmation_mode',
          "TEXT NOT NULL DEFAULT 'instant'",
        );
        await _addColumnIfMissing(
          'sync_metadata',
          'biometric_lock_timeout_seconds',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _addColumnIfMissing(
          'sync_metadata',
          'hide_widget_details_when_locked',
          'INTEGER NOT NULL DEFAULT 1',
        );
        await _addColumnIfMissing(
          'sync_metadata',
          'supporter_badge_enabled',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _addColumnIfMissing(
          'reminder_templates',
          'is_default',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _addColumnIfMissing(
          'reminder_templates',
          'deleted',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _addColumnIfMissing(
          'reminder_templates',
          'sort_order',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement(
          "UPDATE reminder_templates SET is_default = 1 "
          "WHERE id = '${AppConstants.tomorrowTemplateId}'",
        );
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await _seedDefaults();
    },
  );

  Future<void> _addColumnIfMissing(
    String table,
    String column,
    String definition,
  ) async {
    final rows = await customSelect('PRAGMA table_info($table)').get();
    final exists = rows.any(
      (QueryRow row) => row.read<String>('name') == column,
    );
    if (!exists) {
      await customStatement(
        'ALTER TABLE $table ADD COLUMN $column $definition',
      );
    }
  }

  Future<void> _seedDefaults() async {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    await into(syncMetadata).insert(
      const SyncMetadataCompanion(id: Value(1)),
      mode: InsertMode.insertOrIgnore,
    );

    await into(appSettings).insert(
      AppSettingsCompanion.insert(updatedAt: epoch),
      mode: InsertMode.insertOrIgnore,
    );

    final builtIns =
        <({String id, String name, String body, bool isDefault, int order})>[
          (
            id: AppConstants.tomorrowTemplateId,
            name: AppConstants.tomorrowTemplateName,
            body: AppConstants.defaultTomorrowReminderBody,
            isDefault: true,
            order: 0,
          ),
          (
            id: AppConstants.confirmationTemplateId,
            name: AppConstants.confirmationTemplateName,
            body: AppConstants.defaultConfirmationBody,
            isDefault: false,
            order: 1,
          ),
          (
            id: AppConstants.rescheduleTemplateId,
            name: AppConstants.rescheduleTemplateName,
            body: AppConstants.defaultRescheduleBody,
            isDefault: false,
            order: 2,
          ),
          (
            id: AppConstants.followUpTemplateId,
            name: AppConstants.followUpTemplateName,
            body: AppConstants.defaultFollowUpBody,
            isDefault: false,
            order: 3,
          ),
          (
            id: AppConstants.thanksTemplateId,
            name: AppConstants.thanksTemplateName,
            body: AppConstants.defaultThanksBody,
            isDefault: false,
            order: 4,
          ),
          (
            id: AppConstants.cancellationPolicyTemplateId,
            name: AppConstants.cancellationPolicyTemplateName,
            body: AppConstants.defaultCancellationPolicyBody,
            isDefault: false,
            order: 5,
          ),
        ];

    for (final item in builtIns) {
      await into(reminderTemplates).insert(
        ReminderTemplatesCompanion.insert(
          id: item.id,
          name: item.name,
          body: item.body,
          isDefault: Value(item.isDefault),
          sortOrder: Value(item.order),
          updatedAt: epoch,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }

    final existingDefault =
        await (select(reminderTemplates)
              ..where((t) => t.isDefault.equals(true) & t.deleted.equals(false))
              ..limit(1))
            .getSingleOrNull();
    if (existingDefault == null) {
      await (update(reminderTemplates)
            ..where((t) => t.id.equals(AppConstants.tomorrowTemplateId)))
          .write(const ReminderTemplatesCompanion(isDefault: Value(true)));
    }
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'nudge.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

/// Provides a singleton [AppDatabase] scoped to the Riverpod container.
final appDatabaseProvider = Provider<AppDatabase>((Ref ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
