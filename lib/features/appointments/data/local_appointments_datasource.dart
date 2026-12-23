import 'package:drift/drift.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/security/domain/security_preferences.dart';

/// Result returned when applying a batch of Cloud Firestore appointment documents.
class CloudApplyResult {
  const CloudApplyResult({required this.upserted, required this.deleted});

  final int upserted;
  final int deleted;

  int get totalChanges => upserted + deleted;
}

/// Drift/SQLite local data source for clients, appointments, and sync metadata.
class LocalAppointmentsDatasource {
  LocalAppointmentsDatasource(this._db);

  final AppDatabase _db;

  /// Watches non-deleted appointments overlapping `[startInclusive, endExclusive)`.
  Stream<List<AppointmentEntity>> watchAppointmentsInRange(
    DateTime startInclusive,
    DateTime endExclusive,
  ) {
    final query = _baseJoinedQuery()
      ..where(
        _db.appointments.syncStatus
                .equals(AppConstants.syncStatusPendingDelete)
                .not() &
            _db.appointments.startTime.isBiggerOrEqualValue(startInclusive) &
            _db.appointments.startTime.isSmallerThanValue(endExclusive),
      )
      ..orderBy([
        OrderingTerm.asc(_db.appointments.startTime),
        OrderingTerm.asc(_db.appointments.id),
      ]);

    return query.watch().map(
      (List<TypedResult> rows) =>
          rows.map(_mapJoinedRow).toList(growable: false),
    );
  }

  /// Watches unique local calendar dates within `[startInclusive, endExclusive)`
  /// that contain at least one active appointment.
  Stream<Set<DateTime>> watchAppointmentDatesInRange(
    DateTime startInclusive,
    DateTime endExclusive,
  ) {
    return watchAppointmentsInRange(startInclusive, endExclusive).map((
      List<AppointmentEntity> items,
    ) {
      return items.map((AppointmentEntity item) {
        final local = item.startTime.toLocal();
        return DateTime(local.year, local.month, local.day);
      }).toSet();
    });
  }

  /// Watches the count of appointments awaiting synchronization.
  Stream<int> watchPendingSyncCount() {
    final countExp = _db.appointments.id.count();
    final query = _db.selectOnly(_db.appointments)
      ..addColumns([countExp])
      ..where(
        _db.appointments.syncStatus.equals(AppConstants.syncStatusSynced).not(),
      );

    return query.watchSingle().map(
      (TypedResult row) => row.read(countExp) ?? 0,
    );
  }

  Future<Client?> getClientById(int clientId) {
    return (_db.select(_db.clients)
          ..where((c) => c.id.equals(clientId))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> markClientSynced(int clientId) async {
    await (_db.update(_db.clients)..where((c) => c.id.equals(clientId))).write(
      const ClientsCompanion(syncStatus: Value(AppConstants.syncStatusSynced)),
    );
  }

  bool _sameNormalizedName(String a, String b) {
    final normA = TextNormalizer.normalizeForSearch(a);
    final normB = TextNormalizer.normalizeForSearch(b);
    return normA.isNotEmpty && normB.isNotEmpty && normA == normB;
  }

  Future<bool> _isGoogleContactIdTakenByOther(
    String googleContactId, {
    int? excludeClientId,
  }) async {
    final holder =
        await (_db.select(_db.clients)
              ..where((c) => c.googleContactId.equals(googleContactId))
              ..limit(1))
            .getSingleOrNull();
    return holder != null && holder.id != excludeClientId;
  }

  /// Finds or inserts a client record without merging distinct people sharing
  /// the same phone number.
  Future<int> upsertClient({
    int? existingClientId,
    String? syncId,
    required String name,
    required String rawPhone,
    required String phoneE164,
    String? googleContactId,
    bool markAsSynced = false,
    DateTime? remoteLastModified,
  }) async {
    final cleanSyncId = syncId?.trim().isEmpty == true ? null : syncId?.trim();
    var cleanContactId = googleContactId?.trim().isEmpty == true
        ? null
        : googleContactId?.trim();
    final cleanName = name.trim();
    final cleanRawPhone = rawPhone.trim();
    final cleanE164 = phoneE164.trim();
    final now = _truncateUtcSeconds(DateTime.now());

    Client? existing;
    if (existingClientId != null) {
      existing = await getClientById(existingClientId);
    }

    if (existing == null && cleanSyncId != null) {
      existing =
          await (_db.select(_db.clients)
                ..where((c) => c.syncId.equals(cleanSyncId))
                ..limit(1))
              .getSingleOrNull();
    }

    if (existing == null && cleanContactId != null) {
      final candidate =
          await (_db.select(_db.clients)
                ..where((c) => c.googleContactId.equals(cleanContactId!))
                ..limit(1))
              .getSingleOrNull();
      if (candidate != null) {
        if (cleanName.isEmpty ||
            _sameNormalizedName(candidate.name, cleanName)) {
          existing = candidate;
        } else {
          // Another client owns this device Google Contact ID under a different name.
          cleanContactId = null;
        }
      }
    }

    if (existing == null) {
      final candidates = await (_db.select(
        _db.clients,
      )..where((c) => c.phoneE164.equals(cleanE164))).get();
      final activeCandidates = candidates
          .where((c) => c.syncStatus != AppConstants.syncStatusPendingDelete)
          .toList(growable: false);
      final pool = activeCandidates.isNotEmpty ? activeCandidates : candidates;

      if (cleanName.isNotEmpty) {
        for (final row in pool) {
          if (_sameNormalizedName(row.name, cleanName)) {
            existing = row;
            break;
          }
        }
      } else if (cleanE164.isNotEmpty && pool.length == 1) {
        existing = pool.single;
      }
    }

    if (existing != null) {
      if (markAsSynced &&
          remoteLastModified != null &&
          (existing.syncStatus != AppConstants.syncStatusSynced ||
              _secondsAfter(existing.lastModified, remoteLastModified))) {
        return existing.id;
      }

      final resolvedRawPhone = cleanRawPhone.isNotEmpty
          ? cleanRawPhone
          : existing.rawPhone;
      final resolvedE164 = cleanE164.isNotEmpty
          ? cleanE164
          : existing.phoneE164;
      final resolvedName = cleanName.isNotEmpty ? cleanName : existing.name;
      var resolvedContactId = cleanContactId ?? existing.googleContactId;
      if (resolvedContactId != null &&
          resolvedContactId != existing.googleContactId &&
          await _isGoogleContactIdTakenByOther(
            resolvedContactId,
            excludeClientId: existing.id,
          )) {
        resolvedContactId = existing.googleContactId;
      }

      final changed =
          resolvedRawPhone != existing.rawPhone ||
          resolvedE164 != existing.phoneE164 ||
          resolvedName != existing.name ||
          resolvedContactId != existing.googleContactId ||
          existing.syncStatus == AppConstants.syncStatusPendingDelete;

      if (changed) {
        final nextStatus = markAsSynced
            ? AppConstants.syncStatusSynced
            : (existing.syncStatus == AppConstants.syncStatusPendingCreate
                  ? AppConstants.syncStatusPendingCreate
                  : AppConstants.syncStatusPendingUpdate);
        await (_db.update(
          _db.clients,
        )..where((c) => c.id.equals(existing!.id))).write(
          ClientsCompanion(
            googleContactId: Value(resolvedContactId),
            name: Value(resolvedName),
            rawPhone: Value(resolvedRawPhone),
            phoneE164: Value(resolvedE164),
            syncStatus: Value(nextStatus),
            lastModified: Value(now),
          ),
        );
      }
      return existing.id;
    }

    var resolvedNewSyncId = cleanSyncId;
    if (resolvedNewSyncId != null) {
      final taken =
          await (_db.select(_db.clients)
                ..where((c) => c.syncId.equals(resolvedNewSyncId!))
                ..limit(1))
              .getSingleOrNull();
      if (taken != null) {
        resolvedNewSyncId = null;
      }
    }
    resolvedNewSyncId ??= 'client-${generateAppointmentSyncId()}';

    var safeContactId = cleanContactId;
    if (safeContactId != null &&
        await _isGoogleContactIdTakenByOther(safeContactId)) {
      safeContactId = null;
    }

    return _db
        .into(_db.clients)
        .insert(
          ClientsCompanion.insert(
            syncId: resolvedNewSyncId,
            googleContactId: Value(safeContactId),
            name: cleanName.isNotEmpty ? cleanName : 'Cliente',
            rawPhone: cleanRawPhone,
            phoneE164: cleanE164,
            syncStatus: Value(
              markAsSynced
                  ? AppConstants.syncStatusSynced
                  : AppConstants.syncStatusPendingCreate,
            ),
            lastModified: now,
          ),
        );
  }

  /// Inserts a new local appointment queued as `pending_create`.
  ///
  /// Appointments scheduled strictly before [now] (in local time) are
  /// automatically marked as confirmed (`reminderSent = true`) unless
  /// [AppointmentInput.reminderSent] specifies otherwise.
  Future<AppointmentEntity> createAppointmentOffline(
    AppointmentInput input, {
    DateTime? now,
  }) async {
    return _db.transaction(() async {
      final clientId = await upsertClient(
        existingClientId: input.clientId,
        syncId: input.clientSyncId,
        name: input.clientName,
        rawPhone: input.clientRawPhone,
        phoneE164: input.clientPhoneE164,
        googleContactId: input.clientGoogleContactId,
      );

      final timestampNow = _truncateUtcSeconds(DateTime.now());
      final referenceNow = (now ?? DateTime.now()).toLocal();
      final autoConfirmed =
          input.reminderSent ??
          input.startTime.toLocal().isBefore(referenceNow);
      final cleanNotes = input.notes?.trim();
      final insertedId = await _db
          .into(_db.appointments)
          .insert(
            AppointmentsCompanion.insert(
              syncId: generateAppointmentSyncId(),
              workerId: Value(_nullIfEmpty(input.workerId)),
              clientId: clientId,
              title: input.title.trim(),
              notes: Value(
                (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
              ),
              startTime: _truncateUtcSeconds(input.startTime),
              endTime: _truncateUtcSeconds(input.endTime),
              reminderSent: Value(autoConfirmed),
              syncStatus: const Value(AppConstants.syncStatusPendingCreate),
              createdAt: Value(timestampNow),
              lastModified: timestampNow,
            ),
          );

      return (await getAppointmentById(insertedId))!;
    });
  }

  /// Updates an existing appointment locally and marks its next sync status.
  Future<AppointmentEntity> updateAppointmentOffline(
    AppointmentEntity existing,
    AppointmentInput input,
  ) async {
    return _db.transaction(() async {
      final clientId = await upsertClient(
        existingClientId: input.clientId,
        syncId: input.clientSyncId,
        name: input.clientName,
        rawPhone: input.clientRawPhone,
        phoneE164: input.clientPhoneE164,
        googleContactId: input.clientGoogleContactId,
      );

      final nextSyncStatus =
          existing.syncStatus == AppointmentSyncStatus.pendingCreate
          ? AppConstants.syncStatusPendingCreate
          : AppConstants.syncStatusPendingUpdate;

      final cleanNotes = input.notes?.trim();
      final now = _truncateUtcSeconds(DateTime.now());

      await (_db.update(
        _db.appointments,
      )..where((a) => a.id.equals(existing.id))).write(
        AppointmentsCompanion(
          workerId: Value(_nullIfEmpty(input.workerId)),
          clientId: Value(clientId),
          title: Value(input.title.trim()),
          notes: Value(
            (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
          ),
          startTime: Value(_truncateUtcSeconds(input.startTime)),
          endTime: Value(_truncateUtcSeconds(input.endTime)),
          syncStatus: Value(nextSyncStatus),
          createdAt: existing.createdAt == null
              ? Value(_truncateUtcSeconds(existing.lastModified))
              : const Value.absent(),
          lastModified: Value(now),
        ),
      );

      return (await getAppointmentById(existing.id))!;
    });
  }

  /// Marks a synced/uploaded appointment as `pending_delete`, or purges a
  /// purely local `pending_create` row that has never reached Firestore.
  Future<bool> markAppointmentDeletedOffline(int appointmentId) async {
    final row =
        await (_db.select(_db.appointments)
              ..where((a) => a.id.equals(appointmentId))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) {
      return false;
    }

    if (row.syncStatus == AppConstants.syncStatusPendingCreate &&
        (row.googleCalendarEventId == null ||
            row.googleCalendarEventId!.isEmpty)) {
      await (_db.delete(
        _db.appointments,
      )..where((a) => a.id.equals(appointmentId))).go();
      return false;
    }

    await (_db.update(
      _db.appointments,
    )..where((a) => a.id.equals(appointmentId))).write(
      AppointmentsCompanion(
        syncStatus: const Value(AppConstants.syncStatusPendingDelete),
        lastModified: Value(_truncateUtcSeconds(DateTime.now())),
      ),
    );
    return true;
  }

  /// Permanently removes a local appointment row after remote deletion.
  Future<void> purgeAppointmentById(int appointmentId) async {
    await (_db.delete(
      _db.appointments,
    )..where((a) => a.id.equals(appointmentId))).go();
  }

  /// Removes a local appointment matching [googleCalendarEventId].
  Future<bool> deleteByGoogleEventId(String googleCalendarEventId) async {
    final deletedCount =
        await (_db.delete(_db.appointments)..where(
              (a) => a.googleCalendarEventId.equals(googleCalendarEventId),
            ))
            .go();
    return deletedCount > 0;
  }

  /// Updates the `reminderSent` flag on a local appointment and queues sync.
  Future<AppointmentEntity?> markReminderSent(
    int appointmentId, {
    bool sent = true,
  }) async {
    final row =
        await (_db.select(_db.appointments)
              ..where((a) => a.id.equals(appointmentId))
              ..limit(1))
            .getSingleOrNull();
    if (row == null || row.syncStatus == AppConstants.syncStatusPendingDelete) {
      return null;
    }

    final nextSyncStatus =
        row.syncStatus == AppConstants.syncStatusPendingCreate
        ? AppConstants.syncStatusPendingCreate
        : AppConstants.syncStatusPendingUpdate;

    await (_db.update(
      _db.appointments,
    )..where((a) => a.id.equals(appointmentId))).write(
      AppointmentsCompanion(
        reminderSent: Value(sent),
        syncStatus: Value(nextSyncStatus),
        createdAt: row.createdAt == null
            ? Value(_truncateUtcSeconds(row.lastModified))
            : const Value.absent(),
        lastModified: Value(_truncateUtcSeconds(DateTime.now())),
      ),
    );
    return getAppointmentById(appointmentId);
  }

  /// Returns all appointments whose `syncStatus` is not `'synced'`.
  Future<List<AppointmentEntity>> getPendingSyncAppointments() async {
    final query = _baseJoinedQuery()
      ..where(
        _db.appointments.syncStatus.equals(AppConstants.syncStatusSynced).not(),
      )
      ..orderBy([OrderingTerm.asc(_db.appointments.id)]);

    final rows = await query.get();
    return rows.map(_mapJoinedRow).toList(growable: false);
  }

  /// Returns all non-deleted appointments stored locally.
  Future<List<AppointmentEntity>> getAllActiveAppointments() async {
    final query = _baseJoinedQuery()
      ..where(
        _db.appointments.syncStatus
            .equals(AppConstants.syncStatusPendingDelete)
            .not(),
      )
      ..orderBy([OrderingTerm.asc(_db.appointments.id)]);

    final rows = await query.get();
    return rows.map(_mapJoinedRow).toList(growable: false);
  }

  /// Marks an appointment as synchronized and updates its metadata.
  Future<AppointmentEntity?> markAppointmentSynced({
    required int appointmentId,
    String? googleCalendarEventId,
    bool clearGoogleCalendarEventId = false,
    DateTime? lastModified,
  }) async {
    await (_db.update(
      _db.appointments,
    )..where((a) => a.id.equals(appointmentId))).write(
      AppointmentsCompanion(
        googleCalendarEventId: clearGoogleCalendarEventId
            ? const Value(null)
            : (googleCalendarEventId != null
                  ? Value(googleCalendarEventId)
                  : const Value.absent()),
        syncStatus: const Value(AppConstants.syncStatusSynced),
        lastModified: Value(
          _truncateUtcSeconds(lastModified ?? DateTime.now()),
        ),
      ),
    );
    return getAppointmentById(appointmentId);
  }

  /// Merges a Cloud Firestore snapshot into Drift without duplicating rows.
  Future<CloudApplyResult> applyCloudAppointments(
    List<CloudAppointmentDocument> documents,
  ) async {
    if (documents.isEmpty) {
      return const CloudApplyResult(upserted: 0, deleted: 0);
    }

    return _db.transaction(() async {
      var upserted = 0;
      var deleted = 0;

      for (final doc in documents) {
        if (doc.syncId.isEmpty) {
          continue;
        }

        var existing =
            await (_db.select(_db.appointments)
                  ..where((a) => a.syncId.equals(doc.syncId))
                  ..limit(1))
                .getSingleOrNull();

        if (existing == null &&
            doc.googleCalendarEventId != null &&
            doc.googleCalendarEventId!.isNotEmpty) {
          existing =
              await (_db.select(_db.appointments)
                    ..where(
                      (a) => a.googleCalendarEventId.equals(
                        doc.googleCalendarEventId!,
                      ),
                    )
                    ..limit(1))
                  .getSingleOrNull();
        }

        if (doc.deleted) {
          if (existing != null) {
            final keepLocalPending =
                (existing.syncStatus == AppConstants.syncStatusPendingCreate ||
                    existing.syncStatus ==
                        AppConstants.syncStatusPendingUpdate) &&
                _secondsAfter(existing.lastModified, doc.lastModified);
            if (!keepLocalPending) {
              await (_db.delete(
                _db.appointments,
              )..where((a) => a.id.equals(existing!.id))).go();
              deleted++;
            }
          }
          continue;
        }

        if (doc.title.trim().isEmpty && doc.clientName.trim().isEmpty) {
          continue;
        }

        final startUtc = _truncateUtcSeconds(doc.startTime);
        final endUtc = _truncateUtcSeconds(doc.endTime);
        final modifiedUtc = _truncateUtcSeconds(doc.lastModified);
        final remoteCreatedUtc = doc.createdAt != null
            ? _truncateUtcSeconds(doc.createdAt!)
            : null;
        final remoteNotes = _nullIfEmpty(doc.notes);
        final remoteWorkerId = _nullIfEmpty(doc.workerId);

        // Guard against unique `googleCalendarEventId` constraint collisions if
        // another local record with a different `syncId` already holds this ID.
        final current = existing;
        var effectiveCalendarId = doc.googleCalendarEventId;
        if (effectiveCalendarId != null && effectiveCalendarId.isNotEmpty) {
          final targetCalendarId = effectiveCalendarId;
          final holder =
              await (_db.select(_db.appointments)
                    ..where(
                      (a) => a.googleCalendarEventId.equals(targetCalendarId),
                    )
                    ..limit(1))
                  .getSingleOrNull();
          if (holder != null && (current == null || holder.id != current.id)) {
            effectiveCalendarId = null;
          }
        }

        if (current != null) {
          if (current.syncStatus != AppConstants.syncStatusSynced &&
              _secondsAfter(current.lastModified, modifiedUtc)) {
            continue;
          }

          final clientId = await upsertClient(
            syncId: doc.clientSyncId,
            name: doc.clientName.isNotEmpty ? doc.clientName : 'Cliente',
            rawPhone: doc.clientRawPhone,
            phoneE164: doc.clientPhoneE164,
            googleContactId: doc.clientGoogleContactId,
            markAsSynced: true,
            remoteLastModified: modifiedUtc,
          );

          final effectiveCreatedAt =
              remoteCreatedUtc ?? current.createdAt ?? modifiedUtc;
          final cleanTitle = doc.title.trim();
          final sameCreatedAt =
              current.createdAt != null &&
              _sameUnixSecond(current.createdAt!, effectiveCreatedAt);
          final sameData =
              current.syncId == doc.syncId &&
              current.googleCalendarEventId == effectiveCalendarId &&
              current.workerId == remoteWorkerId &&
              current.clientId == clientId &&
              current.title == cleanTitle &&
              current.notes == remoteNotes &&
              _sameUnixSecond(current.startTime, startUtc) &&
              _sameUnixSecond(current.endTime, endUtc) &&
              current.reminderSent == doc.reminderSent &&
              current.syncStatus == AppConstants.syncStatusSynced &&
              sameCreatedAt;

          if (sameData) {
            continue;
          }

          await (_db.update(
            _db.appointments,
          )..where((a) => a.id.equals(current.id))).write(
            AppointmentsCompanion(
              syncId: Value(doc.syncId),
              googleCalendarEventId: Value(effectiveCalendarId),
              workerId: Value(remoteWorkerId),
              clientId: Value(clientId),
              title: Value(cleanTitle),
              notes: Value(remoteNotes),
              startTime: Value(startUtc),
              endTime: Value(endUtc),
              reminderSent: Value(doc.reminderSent),
              syncStatus: const Value(AppConstants.syncStatusSynced),
              createdAt: Value(effectiveCreatedAt),
              lastModified: Value(modifiedUtc),
            ),
          );
          upserted++;
        } else {
          final clientId = await upsertClient(
            syncId: doc.clientSyncId,
            name: doc.clientName.isNotEmpty ? doc.clientName : 'Cliente',
            rawPhone: doc.clientRawPhone,
            phoneE164: doc.clientPhoneE164,
            googleContactId: doc.clientGoogleContactId,
            markAsSynced: true,
            remoteLastModified: modifiedUtc,
          );

          await _db
              .into(_db.appointments)
              .insert(
                AppointmentsCompanion.insert(
                  syncId: doc.syncId,
                  googleCalendarEventId: Value(effectiveCalendarId),
                  workerId: Value(remoteWorkerId),
                  clientId: clientId,
                  title: doc.title.trim(),
                  notes: Value(remoteNotes),
                  startTime: startUtc,
                  endTime: endUtc,
                  reminderSent: Value(doc.reminderSent),
                  syncStatus: const Value(AppConstants.syncStatusSynced),
                  createdAt: Value(remoteCreatedUtc ?? modifiedUtc),
                  lastModified: modifiedUtc,
                ),
              );
          upserted++;
        }
      }

      return CloudApplyResult(upserted: upserted, deleted: deleted);
    });
  }

  /// Inserts or updates a local appointment from a remote Google Calendar event.
  Future<bool> upsertFromRemoteEvent({
    required String googleEventId,
    required String? summary,
    required String? description,
    required DateTime startTime,
    required DateTime endTime,
    DateTime? createdAt,
  }) async {
    return _db.transaction(() async {
      final existing =
          await (_db.select(_db.appointments)
                ..where((a) => a.googleCalendarEventId.equals(googleEventId))
                ..limit(1))
              .getSingleOrNull();

      if (existing != null &&
          (existing.syncStatus == AppConstants.syncStatusPendingUpdate ||
              existing.syncStatus == AppConstants.syncStatusPendingDelete)) {
        return false;
      }

      final decoded = CalendarEventMetadataCodec.decodeEvent(
        summary: summary,
        description: description,
      );

      final clientId = await upsertClient(
        name: decoded.clientName,
        rawPhone: decoded.clientPhoneE164,
        phoneE164: decoded.clientPhoneE164,
      );

      final now = DateTime.now().toUtc();
      final decodedWorkerId = _nullIfEmpty(decoded.workerId);
      if (existing != null) {
        await (_db.update(
          _db.appointments,
        )..where((a) => a.id.equals(existing.id))).write(
          AppointmentsCompanion(
            workerId: Value(decodedWorkerId ?? existing.workerId),
            clientId: Value(clientId),
            title: Value(decoded.title),
            notes: Value(decoded.notes),
            startTime: Value(startTime.toUtc()),
            endTime: Value(endTime.toUtc()),
            syncStatus: const Value(AppConstants.syncStatusSynced),
            createdAt: existing.createdAt == null && createdAt != null
                ? Value(_truncateUtcSeconds(createdAt))
                : const Value.absent(),
            lastModified: Value(now),
          ),
        );
      } else {
        await _db
            .into(_db.appointments)
            .insert(
              AppointmentsCompanion.insert(
                syncId: 'gcal-${googleEventId.replaceAll('/', '_')}',
                googleCalendarEventId: Value(googleEventId),
                workerId: Value(decodedWorkerId),
                clientId: clientId,
                title: decoded.title,
                notes: Value(decoded.notes),
                startTime: _truncateUtcSeconds(startTime),
                endTime: _truncateUtcSeconds(endTime),
                reminderSent: const Value(false),
                syncStatus: const Value(AppConstants.syncStatusSynced),
                createdAt: Value(_truncateUtcSeconds(createdAt ?? now)),
                lastModified: _truncateUtcSeconds(now),
              ),
            );
      }
      return true;
    });
  }

  Future<AppointmentEntity?> getAppointmentById(int id) async {
    final query = _baseJoinedQuery()
      ..where(_db.appointments.id.equals(id))
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row == null ? null : _mapJoinedRow(row);
  }

  Future<SyncMetadataRecord> getSyncMetadata() async {
    final row =
        await (_db.select(_db.syncMetadata)
              ..where((m) => m.id.equals(1))
              ..limit(1))
            .getSingleOrNull();
    if (row != null) {
      return row;
    }
    await _db
        .into(_db.syncMetadata)
        .insert(
          const SyncMetadataCompanion(id: Value(1)),
          mode: InsertMode.insertOrIgnore,
        );
    return (_db.select(
      _db.syncMetadata,
    )..where((m) => m.id.equals(1))).getSingle();
  }

  Future<void> saveSyncMetadata({
    String? syncToken,
    DateTime? lastSyncTimestamp,
  }) async {
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion(
            id: const Value(1),
            syncToken: Value(syncToken),
            lastSyncTimestamp: Value(lastSyncTimestamp?.toUtc()),
          ),
        );
  }

  Future<void> clearSyncToken({bool clearTimestamp = false}) async {
    await (_db.update(_db.syncMetadata)..where((m) => m.id.equals(1))).write(
      SyncMetadataCompanion(
        syncToken: const Value(null),
        lastSyncTimestamp: clearTimestamp
            ? const Value(null)
            : const Value.absent(),
      ),
    );
  }

  JoinedSelectStatement<HasResultSet, dynamic> _baseJoinedQuery() {
    return _db.select(_db.appointments).join([
      innerJoin(
        _db.clients,
        _db.clients.id.equalsExp(_db.appointments.clientId),
      ),
    ]);
  }

  AppointmentEntity _mapJoinedRow(TypedResult row) {
    final appointment = row.readTable(_db.appointments);
    final client = row.readTable(_db.clients);

    return AppointmentEntity(
      id: appointment.id,
      syncId: appointment.syncId,
      googleCalendarEventId: appointment.googleCalendarEventId,
      workerId: appointment.workerId,
      clientId: client.id,
      clientSyncId: client.syncId,
      clientName: client.name,
      clientRawPhone: client.rawPhone,
      clientPhoneE164: client.phoneE164,
      clientGoogleContactId: client.googleContactId,
      title: appointment.title,
      notes: appointment.notes,
      startTime: appointment.startTime.toLocal(),
      endTime: appointment.endTime.toLocal(),
      reminderSent: appointment.reminderSent,
      syncStatus: AppointmentSyncStatus.fromDbValue(appointment.syncStatus),
      createdAt: appointment.createdAt?.toLocal(),
      lastModified: appointment.lastModified.toLocal(),
    );
  }

  DateTime _truncateUtcSeconds(DateTime value) {
    final utc = value.toUtc();
    return DateTime.fromMillisecondsSinceEpoch(
      (utc.millisecondsSinceEpoch ~/ 1000) * 1000,
      isUtc: true,
    );
  }

  bool _sameUnixSecond(DateTime a, DateTime b) {
    return (a.toUtc().millisecondsSinceEpoch ~/ 1000) ==
        (b.toUtc().millisecondsSinceEpoch ~/ 1000);
  }

  bool _secondsAfter(DateTime a, DateTime b) {
    return (a.toUtc().millisecondsSinceEpoch ~/ 1000) >
        (b.toUtc().millisecondsSinceEpoch ~/ 1000);
  }

  String? _nullIfEmpty(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  /// Watches all active (non-deleted) appointments ordered newest first.
  Stream<List<AppointmentEntity>> watchAllActiveAppointments() {
    final query = _baseJoinedQuery()
      ..where(
        _db.appointments.syncStatus
            .equals(AppConstants.syncStatusPendingDelete)
            .not(),
      )
      ..orderBy([
        OrderingTerm.desc(_db.appointments.startTime),
        OrderingTerm.desc(_db.appointments.id),
      ]);

    return query.watch().map(
      (List<TypedResult> rows) =>
          rows.map(_mapJoinedRow).toList(growable: false),
    );
  }

  /// Watches all appointments for the earliest future day strictly after [afterDay].
  Stream<({DateTime? date, List<AppointmentEntity> appointments})>
  watchNextUpcomingDayAppointments(
    DateTime afterDay, {
    String? workerId,
    Set<String>? validWorkerIds,
  }) {
    final localAfter = afterDay.toLocal();
    final nextDayStart = DateTime(
      localAfter.year,
      localAfter.month,
      localAfter.day + 1,
    );
    final cleanWorkerId = workerId?.trim();
    final filterUnassigned =
        cleanWorkerId == AppConstants.unassignedWorkerFilterId;
    final query = _baseJoinedQuery()
      ..where(
        _db.appointments.syncStatus
                .equals(AppConstants.syncStatusPendingDelete)
                .not() &
            _db.appointments.startTime.isBiggerOrEqualValue(nextDayStart) &
            (!filterUnassigned &&
                    cleanWorkerId != null &&
                    cleanWorkerId.isNotEmpty
                ? _db.appointments.workerId.equals(cleanWorkerId)
                : const Constant(true)),
      )
      ..orderBy([
        OrderingTerm.asc(_db.appointments.startTime),
        OrderingTerm.asc(_db.appointments.id),
      ]);

    return query.watch().map((List<TypedResult> rows) {
      if (rows.isEmpty) {
        return (date: null, appointments: const <AppointmentEntity>[]);
      }
      var items = rows.map(_mapJoinedRow).toList(growable: false);
      if (filterUnassigned) {
        items = items
            .where((AppointmentEntity appt) {
              final wId = appt.workerId?.trim();
              if (wId == null || wId.isEmpty) {
                return true;
              }
              return validWorkerIds != null && !validWorkerIds.contains(wId);
            })
            .toList(growable: false);
        if (items.isEmpty) {
          return (date: null, appointments: const <AppointmentEntity>[]);
        }
      }
      final firstLocal = items.first.startTime.toLocal();
      final targetDate = DateTime(
        firstLocal.year,
        firstLocal.month,
        firstLocal.day,
      );
      final matching = items
          .where((AppointmentEntity appt) {
            final dt = appt.startTime.toLocal();
            return dt.year == targetDate.year &&
                dt.month == targetDate.month &&
                dt.day == targetDate.day;
          })
          .toList(growable: false);
      return (date: targetDate, appointments: matching);
    });
  }

  /// Watches whether the initial onboarding flow has been completed.
  Stream<bool> watchOnboardingCompleted() {
    final query = _db.select(_db.syncMetadata)
      ..where((m) => m.id.equals(1))
      ..limit(1);
    return query.watchSingleOrNull().map(
      (SyncMetadataRecord? row) => row?.onboardingCompleted ?? false,
    );
  }

  /// Returns whether the initial onboarding flow has been completed.
  Future<bool> isOnboardingCompleted() async {
    final metadata = await getSyncMetadata();
    return metadata.onboardingCompleted;
  }

  /// Persists whether the user has completed initial onboarding.
  Future<void> setOnboardingCompleted(bool completed) async {
    await getSyncMetadata();
    await (_db.update(_db.syncMetadata)..where((m) => m.id.equals(1))).write(
      SyncMetadataCompanion(onboardingCompleted: Value(completed)),
    );
  }

  /// Watches whether automatic background APK updates are enabled.
  Stream<bool> watchAutoDownloadUpdates() {
    final query = _db.select(_db.syncMetadata)
      ..where((m) => m.id.equals(1))
      ..limit(1);
    return query.watchSingleOrNull().map(
      (SyncMetadataRecord? row) => row?.autoDownloadUpdates ?? false,
    );
  }

  /// Returns whether automatic background APK updates are enabled.
  Future<bool> isAutoDownloadUpdatesEnabled() async {
    final metadata = await getSyncMetadata();
    return metadata.autoDownloadUpdates;
  }

  /// Persists whether automatic background APK updates are enabled.
  Future<void> setAutoDownloadUpdates(bool enabled) async {
    await getSyncMetadata();
    await (_db.update(_db.syncMetadata)..where((m) => m.id.equals(1))).write(
      SyncMetadataCompanion(autoDownloadUpdates: Value(enabled)),
    );
  }

  /// Reads device-local appearance preferences stored in `SyncMetadata`.
  Future<AppearancePreferences> getAppearancePreferences() async {
    final metadata = await getSyncMetadata();
    return _mapAppearance(metadata);
  }

  /// Persists device-local appearance preferences in `SyncMetadata`.
  Future<void> saveAppearancePreferences(AppearancePreferences prefs) async {
    await getSyncMetadata();
    await (_db.update(_db.syncMetadata)..where((m) => m.id.equals(1))).write(
      SyncMetadataCompanion(
        themeMode: Value(prefs.themeModeDbValue),
        useDynamicColor: Value(prefs.useDynamicColor),
        themeSeedColor: Value(prefs.seedColorValue),
        useAmoledBlack: Value(prefs.useAmoledBlack),
      ),
    );
  }

  AppearancePreferences _mapAppearance(SyncMetadataRecord? row) {
    if (row == null) {
      return const AppearancePreferences();
    }
    return AppearancePreferences(
      themeMode: AppearancePreferences.parseThemeMode(row.themeMode),
      useDynamicColor: row.useDynamicColor,
      seedColorValue: row.themeSeedColor,
      useAmoledBlack: row.useAmoledBlack,
    );
  }

  Future<String?> getLastAccountUid() async {
    final metadata = await getSyncMetadata();
    return metadata.lastAccountUid;
  }

  Future<void> setLastAccountUid(String? uid) async {
    await getSyncMetadata();
    await (_db.update(_db.syncMetadata)..where((m) => m.id.equals(1))).write(
      SyncMetadataCompanion(lastAccountUid: Value(uid)),
    );
  }

  /// Reads device-local security & supporter preferences stored in `SyncMetadata`.
  Future<SecurityPreferences> getSecurityPreferences() async {
    final metadata = await getSyncMetadata();
    return _mapSecurity(metadata);
  }

  /// Persists device-local security & supporter preferences in `SyncMetadata`.
  Future<void> saveSecurityPreferences(SecurityPreferences prefs) async {
    await getSyncMetadata();
    await (_db.update(_db.syncMetadata)..where((m) => m.id.equals(1))).write(
      SyncMetadataCompanion(
        biometricLockEnabled: Value(prefs.biometricLockEnabled),
        biometricConfirmationMode: Value(prefs.confirmationMode.dbValue),
        biometricLockTimeoutSeconds: Value(prefs.lockTimeoutSeconds),
        hideWidgetDetailsWhenLocked: Value(prefs.hideWidgetDetailsWhenLocked),
        supporterBadgeEnabled: Value(prefs.supporterBadgeEnabled),
      ),
    );
  }

  SecurityPreferences _mapSecurity(SyncMetadataRecord? row) {
    if (row == null) {
      return const SecurityPreferences();
    }
    return SecurityPreferences(
      biometricLockEnabled: row.biometricLockEnabled,
      confirmationMode: BiometricConfirmationMode.parse(
        row.biometricConfirmationMode,
      ),
      lockTimeoutSeconds: row.biometricLockTimeoutSeconds,
      hideWidgetDetailsWhenLocked: row.hideWidgetDetailsWhenLocked,
      supporterBadgeEnabled: row.supporterBadgeEnabled,
    );
  }

  /// Clears user-scoped SQLite tables when switching to a different Google UID,
  /// preserving [SyncMetadata.onboardingCompleted],
  /// [SyncMetadata.autoDownloadUpdates], device appearance settings, biometric
  /// lock configuration, and supporter badge state across account changes.
  Future<void> clearAllLocalUserData() async {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    await _db.transaction(() async {
      final metadata =
          await (_db.select(_db.syncMetadata)
                ..where((m) => m.id.equals(1))
                ..limit(1))
              .getSingleOrNull();
      final preserveOnboarding = metadata?.onboardingCompleted ?? false;
      final preserveAutoUpdates = metadata?.autoDownloadUpdates ?? false;
      final preserveAppearance = _mapAppearance(metadata);
      final preserveSecurity = _mapSecurity(metadata);

      await _db.delete(_db.clientAttachments).go();
      await _db.delete(_db.workerAttachments).go();
      await _db.delete(_db.appointments).go();
      await _db.delete(_db.clients).go();
      await _db.delete(_db.appSettings).go();
      await _db.delete(_db.reminderTemplates).go();
      await _db
          .into(_db.syncMetadata)
          .insertOnConflictUpdate(
            SyncMetadataCompanion(
              id: const Value(1),
              syncToken: const Value(null),
              lastSyncTimestamp: const Value(null),
              lastAccountUid: const Value(null),
              onboardingCompleted: Value(preserveOnboarding),
              autoDownloadUpdates: Value(preserveAutoUpdates),
              themeMode: Value(preserveAppearance.themeModeDbValue),
              useDynamicColor: Value(preserveAppearance.useDynamicColor),
              themeSeedColor: Value(preserveAppearance.seedColorValue),
              useAmoledBlack: Value(preserveAppearance.useAmoledBlack),
              biometricLockEnabled: Value(
                preserveSecurity.biometricLockEnabled,
              ),
              biometricConfirmationMode: Value(
                preserveSecurity.confirmationMode.dbValue,
              ),
              biometricLockTimeoutSeconds: Value(
                preserveSecurity.lockTimeoutSeconds,
              ),
              hideWidgetDetailsWhenLocked: Value(
                preserveSecurity.hideWidgetDetailsWhenLocked,
              ),
              supporterBadgeEnabled: Value(
                preserveSecurity.supporterBadgeEnabled,
              ),
            ),
          );
      await _db
          .into(_db.appSettings)
          .insert(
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
        await _db
            .into(_db.reminderTemplates)
            .insert(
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
    });
  }
}
