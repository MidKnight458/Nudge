import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/network/connectivity_service.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/reminders/domain/reminder_template.dart';
import 'package:url_launcher/url_launcher.dart';

/// Persists and streams customizable WhatsApp templates from Drift SQLite,
/// synchronizing creations, edits, default selection, and deletions across
/// devices via Cloud Firestore.
class ReminderTemplatesRepository {
  ReminderTemplatesRepository(
    this._db, {
    FirestoreSyncDatasource? firestoreDatasource,
    String? Function()? currentUserId,
    Future<bool> Function()? isOnline,
  }) : _cloud = firestoreDatasource,
       _userIdProvider = currentUserId,
       _onlineCheck = isOnline;

  final AppDatabase _db;
  final FirestoreSyncDatasource? _cloud;
  final String? Function()? _userIdProvider;
  final Future<bool> Function()? _onlineCheck;

  Stream<List<ReminderTemplateEntity>> watchTemplates() {
    final query = _db.select(_db.reminderTemplates)
      ..where((t) => t.deleted.equals(false))
      ..orderBy([
        (t) => OrderingTerm.desc(t.isDefault),
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);

    return query.watch().map(
      (List<ReminderTemplate> rows) => rows
          .map(
            (ReminderTemplate row) => ReminderTemplateEntity(
              id: row.id,
              name: row.name,
              body: row.body,
              isDefault: row.isDefault,
              deleted: row.deleted,
              sortOrder: row.sortOrder,
              updatedAt: row.updatedAt.toLocal(),
            ),
          )
          .toList(growable: false),
    );
  }

  Future<ReminderTemplateEntity> createTemplate({
    required String name,
    required String body,
    bool isDefault = false,
  }) async {
    final cleanName = name.trim();
    final cleanBody = body.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('El nombre de la plantilla no puede quedar vacío.');
    }
    if (cleanBody.isEmpty) {
      throw ArgumentError('La plantilla no puede quedar vacía.');
    }

    final id = 'tpl_${DateTime.now().toUtc().microsecondsSinceEpoch}';
    final nowUtc = DateTime.now().toUtc();
    final allRows = await _db.select(_db.reminderTemplates).get();
    final maxOrder = allRows.fold<int>(
      0,
      (int prev, ReminderTemplate row) =>
          row.sortOrder > prev ? row.sortOrder : prev,
    );

    final updatedRows = <ReminderTemplate>[];
    await _db.transaction(() async {
      if (isDefault) {
        final previousDefaults = await (_db.select(
          _db.reminderTemplates,
        )..where((t) => t.isDefault.equals(true))).get();
        for (final prev in previousDefaults) {
          await (_db.update(
            _db.reminderTemplates,
          )..where((t) => t.id.equals(prev.id))).write(
            ReminderTemplatesCompanion(
              isDefault: const Value(false),
              updatedAt: Value(nowUtc),
            ),
          );
          final refreshed = await (_db.select(
            _db.reminderTemplates,
          )..where((t) => t.id.equals(prev.id))).getSingleOrNull();
          if (refreshed != null) {
            updatedRows.add(refreshed);
          }
        }
      }

      await _db
          .into(_db.reminderTemplates)
          .insert(
            ReminderTemplatesCompanion.insert(
              id: id,
              name: cleanName,
              body: cleanBody,
              isDefault: Value(isDefault),
              deleted: const Value(false),
              sortOrder: Value(maxOrder + 1),
              updatedAt: nowUtc,
            ),
          );

      final inserted = await (_db.select(
        _db.reminderTemplates,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (inserted != null) {
        updatedRows.add(inserted);
      }
    });

    for (final row in updatedRows) {
      await _pushTemplateToCloud(row);
    }

    return ReminderTemplateEntity(
      id: id,
      name: cleanName,
      body: cleanBody,
      isDefault: isDefault,
      sortOrder: maxOrder + 1,
      updatedAt: nowUtc.toLocal(),
    );
  }

  Future<ReminderTemplateEntity> duplicateTemplate(
    ReminderTemplateEntity source, {
    required String copySuffix,
  }) {
    return createTemplate(
      name: '${source.name} ($copySuffix)',
      body: source.body,
      isDefault: false,
    );
  }

  Future<void> saveTemplate({
    required String templateId,
    String? name,
    required String body,
    bool? isDefault,
  }) async {
    final trimmedBody = body.trim();
    if (trimmedBody.isEmpty) {
      throw ArgumentError('La plantilla no puede quedar vacía.');
    }
    final cleanName = name?.trim();
    if (name != null && (cleanName == null || cleanName.isEmpty)) {
      throw ArgumentError('El nombre de la plantilla no puede quedar vacío.');
    }

    final nowUtc = DateTime.now().toUtc();
    final rowsToPush = <ReminderTemplate>[];

    await _db.transaction(() async {
      if (isDefault == true) {
        final previousDefaults =
            await (_db.select(_db.reminderTemplates)..where(
                  (t) =>
                      t.isDefault.equals(true) & t.id.equals(templateId).not(),
                ))
                .get();
        for (final prev in previousDefaults) {
          await (_db.update(
            _db.reminderTemplates,
          )..where((t) => t.id.equals(prev.id))).write(
            ReminderTemplatesCompanion(
              isDefault: const Value(false),
              updatedAt: Value(nowUtc),
            ),
          );
          final refreshed = await (_db.select(
            _db.reminderTemplates,
          )..where((t) => t.id.equals(prev.id))).getSingleOrNull();
          if (refreshed != null) {
            rowsToPush.add(refreshed);
          }
        }
      }

      await (_db.update(
        _db.reminderTemplates,
      )..where((t) => t.id.equals(templateId))).write(
        ReminderTemplatesCompanion(
          name: cleanName != null ? Value(cleanName) : const Value.absent(),
          body: Value(trimmedBody),
          isDefault: isDefault != null
              ? Value(isDefault)
              : const Value.absent(),
          deleted: const Value(false),
          updatedAt: Value(nowUtc),
        ),
      );

      final row = await (_db.select(
        _db.reminderTemplates,
      )..where((t) => t.id.equals(templateId))).getSingleOrNull();
      if (row != null) {
        rowsToPush.add(row);
      }
    });

    for (final row in rowsToPush) {
      await _pushTemplateToCloud(row);
    }
  }

  Future<void> setDefaultTemplate(String templateId) async {
    final target =
        await (_db.select(_db.reminderTemplates)
              ..where((t) => t.id.equals(templateId) & t.deleted.equals(false)))
            .getSingleOrNull();
    if (target == null) {
      return;
    }
    await saveTemplate(
      templateId: target.id,
      name: target.name,
      body: target.body,
      isDefault: true,
    );
  }

  Future<void> deleteTemplate(String templateId) async {
    if (ReminderTemplateEngine.isBuiltInId(templateId)) {
      return;
    }
    final nowUtc = DateTime.now().toUtc();
    ReminderTemplate? promotedDefault;
    await _db.transaction(() async {
      final target = await (_db.select(
        _db.reminderTemplates,
      )..where((t) => t.id.equals(templateId))).getSingleOrNull();
      if (target == null) {
        return;
      }

      await (_db.update(
        _db.reminderTemplates,
      )..where((t) => t.id.equals(templateId))).write(
        ReminderTemplatesCompanion(
          deleted: const Value(true),
          isDefault: const Value(false),
          updatedAt: Value(nowUtc),
        ),
      );

      if (target.isDefault) {
        final fallback =
            await (_db.select(_db.reminderTemplates)
                  ..where((t) => t.deleted.equals(false))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])
                  ..limit(1))
                .getSingleOrNull();
        if (fallback != null) {
          await (_db.update(
            _db.reminderTemplates,
          )..where((t) => t.id.equals(fallback.id))).write(
            ReminderTemplatesCompanion(
              isDefault: const Value(true),
              updatedAt: Value(nowUtc),
            ),
          );
          promotedDefault = await (_db.select(
            _db.reminderTemplates,
          )..where((t) => t.id.equals(fallback.id))).getSingleOrNull();
        }
      }
    });

    await _pushDeleteToCloud(templateId, nowUtc);
    if (promotedDefault != null) {
      await _pushTemplateToCloud(promotedDefault!);
    }
  }

  Future<void> restoreDefault(String templateId) {
    return saveTemplate(
      templateId: templateId,
      name: ReminderTemplateEngine.defaultNameFor(templateId),
      body: ReminderTemplateEngine.defaultBodyFor(templateId),
    );
  }

  /// Applies incoming Cloud Firestore templates when newer than local copies.
  Future<void> applyCloudTemplates(
    List<CloudTemplateDocument> cloudTemplates, {
    String? expectedUserId,
  }) async {
    if (cloudTemplates.isEmpty) {
      return;
    }
    if (expectedUserId != null && _userIdProvider?.call() != expectedUserId) {
      return;
    }

    await _db.transaction(() async {
      for (final remote in cloudTemplates) {
        if (remote.id.isEmpty) {
          continue;
        }
        final cleanBody = remote.body.trim();
        if (!remote.deleted && cleanBody.isEmpty) {
          continue;
        }

        final local = await (_db.select(
          _db.reminderTemplates,
        )..where((t) => t.id.equals(remote.id))).getSingleOrNull();

        final remoteUtc = remote.updatedAt.toUtc();
        if (local == null) {
          await _db
              .into(_db.reminderTemplates)
              .insert(
                ReminderTemplatesCompanion.insert(
                  id: remote.id,
                  name: remote.name.isNotEmpty ? remote.name : remote.id,
                  body: cleanBody,
                  isDefault: Value(remote.deleted ? false : remote.isDefault),
                  deleted: Value(remote.deleted),
                  sortOrder: Value(remote.sortOrder),
                  updatedAt: remoteUtc,
                ),
                mode: InsertMode.insertOrReplace,
              );
          continue;
        }

        final localUtc = local.updatedAt.toUtc();
        if (remoteUtc.isAfter(localUtc)) {
          await (_db.update(
            _db.reminderTemplates,
          )..where((t) => t.id.equals(remote.id))).write(
            ReminderTemplatesCompanion(
              name: remote.name.isNotEmpty
                  ? Value(remote.name)
                  : const Value.absent(),
              body: cleanBody.isNotEmpty
                  ? Value(cleanBody)
                  : const Value.absent(),
              isDefault: Value(remote.deleted ? false : remote.isDefault),
              deleted: Value(remote.deleted),
              sortOrder: Value(remote.sortOrder),
              updatedAt: Value(remoteUtc),
            ),
          );
        }
      }

      // Ensure at least one active template remains default.
      final activeDefault =
          await (_db.select(_db.reminderTemplates)
                ..where(
                  (t) => t.deleted.equals(false) & t.isDefault.equals(true),
                )
                ..limit(1))
              .getSingleOrNull();
      if (activeDefault == null) {
        final fallback =
            await (_db.select(_db.reminderTemplates)
                  ..where((t) => t.deleted.equals(false))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])
                  ..limit(1))
                .getSingleOrNull();
        if (fallback != null) {
          await (_db.update(_db.reminderTemplates)
                ..where((t) => t.id.equals(fallback.id)))
              .write(const ReminderTemplatesCompanion(isDefault: Value(true)));
        }
      }
    });
  }

  /// Reconciles local templates with Firestore when signed in and online.
  Future<void> syncWithCloud() async {
    final firestore = _cloud;
    final uid = _userIdProvider?.call();
    if (firestore == null || uid == null || uid.isEmpty) {
      return;
    }
    final online = await (_onlineCheck?.call() ?? Future<bool>.value(true));
    if (!online) {
      return;
    }

    final remoteList = await firestore.fetchTemplates(uid);
    if (_userIdProvider?.call() != uid) {
      return;
    }
    final remoteById = <String, CloudTemplateDocument>{
      for (final item in remoteList) item.id: item,
    };

    await applyCloudTemplates(remoteList, expectedUserId: uid);
    if (_userIdProvider?.call() != uid) {
      return;
    }

    final localRows = await _db.select(_db.reminderTemplates).get();
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    for (final local in localRows) {
      final remote = remoteById[local.id];
      final localUtc = local.updatedAt.toUtc();
      final isCustomized =
          !ReminderTemplateEngine.isBuiltInId(local.id) ||
          local.body.trim() !=
              ReminderTemplateEngine.defaultBodyFor(local.id) ||
          local.deleted;

      final shouldUpload = remote == null
          ? isCustomized || localUtc.isAfter(epoch)
          : localUtc.isAfter(remote.updatedAt.toUtc()) &&
                (local.body.trim() != remote.body.trim() ||
                    local.name.trim() != remote.name.trim() ||
                    local.isDefault != remote.isDefault ||
                    local.deleted != remote.deleted);

      if (shouldUpload) {
        if (local.deleted) {
          await firestore.markTemplateDeleted(
            uid,
            templateId: local.id,
            deletedAt: localUtc,
          );
        } else {
          await firestore.upsertTemplate(
            uid,
            CloudTemplateDocument(
              id: local.id,
              name: local.name,
              body: local.body,
              isDefault: local.isDefault,
              deleted: false,
              sortOrder: local.sortOrder,
              updatedAt: localUtc,
            ),
          );
        }
      }
    }
  }

  Future<void> _pushTemplateToCloud(ReminderTemplate row) async {
    final firestore = _cloud;
    final uid = _userIdProvider?.call();
    if (firestore == null || uid == null || uid.isEmpty) {
      return;
    }
    final online = await (_onlineCheck?.call() ?? Future<bool>.value(true));
    if (!online) {
      return;
    }

    try {
      await firestore.upsertTemplate(
        uid,
        CloudTemplateDocument(
          id: row.id,
          name: row.name,
          body: row.body,
          isDefault: row.isDefault,
          deleted: row.deleted,
          sortOrder: row.sortOrder,
          updatedAt: row.updatedAt.toUtc(),
        ),
      );
    } catch (_) {
      // Next reconnect/sync will reconcile local template updatedAt against cloud.
    }
  }

  Future<void> _pushDeleteToCloud(String templateId, DateTime deletedAt) async {
    final firestore = _cloud;
    final uid = _userIdProvider?.call();
    if (firestore == null || uid == null || uid.isEmpty) {
      return;
    }
    final online = await (_onlineCheck?.call() ?? Future<bool>.value(true));
    if (!online) {
      return;
    }

    try {
      await firestore.markTemplateDeleted(
        uid,
        templateId: templateId,
        deletedAt: deletedAt,
      );
    } catch (_) {
      // Next reconnect/sync will reconcile deleted tombstone against cloud.
    }
  }
}

/// Builds and launches zero-API WhatsApp `wa.me` deep links.
class WhatsAppLauncherService {
  const WhatsAppLauncherService();

  /// Generates a valid `https://wa.me/<digits>?text=<encoded>` URI.
  static Uri buildWhatsAppUri({
    required String phoneE164Digits,
    required String message,
  }) {
    final cleanDigits = phoneE164Digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanDigits.length < 7 || cleanDigits.length > 15) {
      throw ArgumentError.value(
        phoneE164Digits,
        'phoneE164Digits',
        'El número E.164 no es válido para WhatsApp.',
      );
    }

    final encodedText = Uri.encodeComponent(message.trim());
    return Uri.parse('https://wa.me/$cleanDigits?text=$encodedText');
  }

  Future<bool> launchMessage({
    required String phoneE164Digits,
    required String message,
  }) async {
    final uri = buildWhatsAppUri(
      phoneE164Digits: phoneE164Digits,
      message: message,
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> sendAppointmentReminder({
    required AppointmentEntity appointment,
    required String templateBody,
    String workerName = '',
  }) {
    final rendered = ReminderTemplateEngine.renderForAppointment(
      templateBody: templateBody,
      appointment: appointment,
      workerName: workerName,
    );
    return launchMessage(
      phoneE164Digits: appointment.clientPhoneE164,
      message: rendered,
    );
  }
}

final reminderTemplatesRepositoryProvider =
    Provider<ReminderTemplatesRepository>((Ref ref) {
      return ReminderTemplatesRepository(
        ref.watch(appDatabaseProvider),
        firestoreDatasource: ref.watch(firestoreSyncDatasourceProvider),
        currentUserId: () => ref.read(authControllerProvider).user?.id,
        isOnline: () => ref.read(connectivityServiceProvider).isOnline,
      );
    });

final reminderTemplatesProvider = StreamProvider<List<ReminderTemplateEntity>>((
  Ref ref,
) {
  return ref.watch(reminderTemplatesRepositoryProvider).watchTemplates();
});

final defaultTemplateProvider = Provider<ReminderTemplateEntity?>((Ref ref) {
  final templates = ref.watch(reminderTemplatesProvider).valueOrNull;
  if (templates == null || templates.isEmpty) {
    return null;
  }
  return templates.where((t) => t.isDefault).firstOrNull ??
      templates
          .where((t) => t.id == AppConstants.tomorrowTemplateId)
          .firstOrNull ??
      templates.first;
});

final responseTemplateBodyProvider = Provider<String>((Ref ref) {
  final defaultTpl = ref.watch(defaultTemplateProvider);
  return defaultTpl?.body ?? AppConstants.defaultTomorrowReminderBody;
});

final tomorrowTemplateBodyProvider = Provider<String>((Ref ref) {
  return ref.watch(responseTemplateBodyProvider);
});

final confirmationTemplateBodyProvider = Provider<String>((Ref ref) {
  final templates = ref.watch(reminderTemplatesProvider).valueOrNull;
  if (templates == null || templates.isEmpty) {
    return AppConstants.defaultConfirmationBody;
  }
  return templates
          .where((t) => t.id == AppConstants.confirmationTemplateId)
          .firstOrNull
          ?.body ??
      ref.watch(responseTemplateBodyProvider);
});

final whatsappLauncherServiceProvider = Provider<WhatsAppLauncherService>((
  Ref ref,
) {
  return const WhatsAppLauncherService();
});
