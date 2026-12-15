import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/network/connectivity_service.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/domain/worker_attachment_entity.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Repository managing worker/agent attachments inside
/// `Nudge/<Agentes|Workers>/<WorkerName>/` on Google Drive + Cloud Firestore.
class WorkerAttachmentsRepository {
  WorkerAttachmentsRepository(
    this._db, {
    required FirestoreSyncDatasource firestoreDatasource,
    required GoogleDriveFilesDatasource driveDatasource,
    String? Function()? currentUserId,
    Future<bool> Function()? isOnline,
    Future<Directory> Function()? attachmentsDirectoryProvider,
    Future<String> Function()? workersFolderNameProvider,
  }) : _firestore = firestoreDatasource,
       _drive = driveDatasource,
       _userIdProvider = currentUserId,
       _onlineCheck = isOnline,
       _attachmentsDirProvider =
           attachmentsDirectoryProvider ?? _defaultAttachmentsDirectory,
       _workersFolderProvider = workersFolderNameProvider;

  final AppDatabase _db;
  final FirestoreSyncDatasource _firestore;
  final GoogleDriveFilesDatasource _drive;
  final String? Function()? _userIdProvider;
  final Future<bool> Function()? _onlineCheck;
  final Future<Directory> Function() _attachmentsDirProvider;
  final Future<String> Function()? _workersFolderProvider;
  final Set<String> _inFlightAttachmentSyncIds = <String>{};
  Future<void> _syncQueue = Future<void>.value();

  Future<T> _enqueueSync<T>(Future<T> Function() action) {
    final next = _syncQueue.then((_) => action());
    _syncQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  static Future<Directory> _defaultAttachmentsDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'nudge_worker_attachments'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<String> _resolveWorkersFolderName() async {
    final custom = await _workersFolderProvider?.call();
    final trimmed = custom?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      return trimmed;
    }
    return AppLocalizations.current.workerFolderLabel;
  }

  Future<DriveFolderDescriptor> _descriptorForWorker(
    WorkerProfile worker,
  ) async {
    return DriveFolderDescriptor(
      category: DriveEntityCategory.workers,
      categoryFolderName: await _resolveWorkersFolderName(),
      entitySyncId: worker.id,
      entityName: worker.name,
    );
  }

  Stream<List<WorkerAttachmentEntity>> watchAttachmentsForWorker(
    String workerId,
  ) {
    final query = _db.select(_db.workerAttachments)
      ..where(
        (a) =>
            a.workerId.equals(workerId) &
            a.syncStatus.equals(AppConstants.syncStatusPendingDelete).not(),
      )
      ..orderBy([
        (a) => OrderingTerm.desc(a.createdAt),
        (a) => OrderingTerm.desc(a.id),
      ]);

    return query.watch().map(
      (List<WorkerAttachment> rows) =>
          rows.map(_mapRow).toList(growable: false),
    );
  }

  Stream<Map<String, int>> watchAttachmentCountsByWorker() {
    final query = _db.select(_db.workerAttachments)
      ..where(
        (a) => a.syncStatus.equals(AppConstants.syncStatusPendingDelete).not(),
      );
    return query.watch().map((List<WorkerAttachment> rows) {
      final counts = <String, int>{};
      for (final row in rows) {
        counts[row.workerId] = (counts[row.workerId] ?? 0) + 1;
      }
      return Map<String, int>.unmodifiable(counts);
    });
  }

  Future<({WorkerAttachmentEntity attachment, String? warning})> addAttachment({
    required WorkerProfile worker,
    required File sourceFile,
    required String originalFileName,
    required String mimeType,
  }) async {
    final attachmentsDir = await _attachmentsDirProvider();
    final safeName = _sanitizeFileName(originalFileName);
    final syncId = generateAppointmentSyncId();
    final targetPath = p.join(attachmentsDir.path, '${syncId}_$safeName');
    if (!p.isWithin(attachmentsDir.path, targetPath)) {
      throw ArgumentError(AppLocalizations.current.invalidFileNameError);
    }

    final copiedFile = await sourceFile.copy(targetPath);
    final sizeBytes = await copiedFile.length();
    final now = _truncateUtcSeconds(DateTime.now());

    _inFlightAttachmentSyncIds.add(syncId);
    late final int insertedId;
    String? warning;
    try {
      insertedId = await _db
          .into(_db.workerAttachments)
          .insert(
            WorkerAttachmentsCompanion.insert(
              syncId: syncId,
              workerId: worker.id,
              fileName: safeName,
              mimeType: mimeType,
              sizeBytes: Value(sizeBytes),
              localPath: Value(copiedFile.path),
              syncStatus: const Value(AppConstants.syncStatusPendingCreate),
              createdAt: now,
              lastModified: now,
            ),
          );

      final uid = _userIdProvider?.call();
      final online = await (_onlineCheck?.call() ?? Future<bool>.value(false));

      if (uid != null && uid.isNotEmpty && online) {
        try {
          final driveFileId = await _drive.uploadFile(
            file: copiedFile,
            fileName: safeName,
            mimeType: mimeType,
            folder: await _descriptorForWorker(worker),
            attachmentSyncId: syncId,
            requestScopeIfNeeded: true,
          );
          await (_db.update(
            _db.workerAttachments,
          )..where((a) => a.id.equals(insertedId))).write(
            WorkerAttachmentsCompanion(
              driveFileId: Value(driveFileId),
              lastModified: Value(now),
            ),
          );
          await _firestore.upsertWorkerAttachment(
            uid,
            CloudWorkerAttachmentDocument(
              syncId: syncId,
              workerId: worker.id,
              fileName: safeName,
              mimeType: mimeType,
              sizeBytes: sizeBytes,
              driveFileId: driveFileId,
              deleted: false,
              createdAt: now,
              lastModified: now,
            ),
          );
          await (_db.update(
            _db.workerAttachments,
          )..where((a) => a.id.equals(insertedId))).write(
            WorkerAttachmentsCompanion(
              driveFileId: Value(driveFileId),
              syncStatus: const Value(AppConstants.syncStatusSynced),
              lastModified: Value(now),
            ),
          );
        } on DriveSyncUnavailableException catch (error) {
          warning = error.message;
        } catch (_) {
          warning = AppLocalizations.current.attachmentSavedLocallyPendingSync;
        }
      }
    } finally {
      _inFlightAttachmentSyncIds.remove(syncId);
    }

    final row = await (_db.select(
      _db.workerAttachments,
    )..where((a) => a.id.equals(insertedId))).getSingle();
    return (attachment: _mapRow(row), warning: warning);
  }

  Future<File> ensureLocalAttachmentFile(
    WorkerAttachmentEntity attachment,
  ) async {
    final attachmentsDir = await _attachmentsDirProvider();
    final currentPath = attachment.localPath;
    if (currentPath != null && p.isWithin(attachmentsDir.path, currentPath)) {
      final existing = File(currentPath);
      if (await existing.exists()) {
        return existing;
      }
    }

    final driveId = attachment.driveFileId;
    if (driveId == null || driveId.isEmpty) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.attachmentNotUploadedYet,
      );
    }

    final safeName = _sanitizeFileName(attachment.fileName);
    final isGoogleExport =
        GoogleDriveFilesDatasourceImpl.isExportableGoogleDocMime(
          attachment.mimeType,
        );
    final resolvedFileName =
        (isGoogleExport && !safeName.toLowerCase().endsWith('.pdf'))
        ? '$safeName.pdf'
        : safeName;
    final destinationPath = p.join(
      attachmentsDir.path,
      '${attachment.syncId}_$resolvedFileName',
    );
    if (!p.isWithin(attachmentsDir.path, destinationPath)) {
      throw ArgumentError(AppLocalizations.current.invalidDestinationPathError);
    }

    try {
      final downloaded = await _drive.downloadFile(
        driveFileId: driveId,
        destination: File(destinationPath),
        mimeType: attachment.mimeType,
        requestScopeIfNeeded: true,
      );

      await (_db.update(_db.workerAttachments)
            ..where((a) => a.id.equals(attachment.id)))
          .write(WorkerAttachmentsCompanion(localPath: Value(downloaded.path)));
      return downloaded;
    } on DriveSyncUnavailableException {
      final exists = await _drive.fileExistsAndNotTrashed(
        driveId,
        requestScopeIfNeeded: false,
      );
      if (exists == false) {
        final uid = _userIdProvider?.call();
        final now = _truncateUtcSeconds(DateTime.now());
        await _deleteLocalFileSafely(attachment.localPath);
        await (_db.delete(
          _db.workerAttachments,
        )..where((a) => a.id.equals(attachment.id))).go();
        if (uid != null && uid.isNotEmpty) {
          try {
            await _firestore.markWorkerAttachmentDeleted(
              uid,
              syncId: attachment.syncId,
              deletedAt: now,
              driveFileId: driveId,
            );
          } catch (_) {}
        }
        throw DriveSyncUnavailableException(
          AppLocalizations.current.driveFileNotFound404,
        );
      }
      rethrow;
    }
  }

  Future<void> deleteAttachment(WorkerAttachmentEntity attachment) async {
    await _deleteLocalFileSafely(attachment.localPath);
    final now = _truncateUtcSeconds(DateTime.now());

    if (attachment.syncStatus == AppointmentSyncStatus.pendingCreate &&
        (attachment.driveFileId == null || attachment.driveFileId!.isEmpty)) {
      await (_db.delete(
        _db.workerAttachments,
      )..where((a) => a.id.equals(attachment.id))).go();
      return;
    }

    await (_db.update(
      _db.workerAttachments,
    )..where((a) => a.id.equals(attachment.id))).write(
      WorkerAttachmentsCompanion(
        syncStatus: const Value(AppConstants.syncStatusPendingDelete),
        lastModified: Value(now),
      ),
    );

    final uid = _userIdProvider?.call();
    final online = await (_onlineCheck?.call() ?? Future<bool>.value(false));
    if (uid == null || uid.isEmpty || !online) {
      return;
    }

    try {
      if (attachment.driveFileId != null &&
          attachment.driveFileId!.isNotEmpty) {
        try {
          await _drive.deleteFile(attachment.driveFileId!);
        } catch (_) {}
      }
      await _firestore.markWorkerAttachmentDeleted(
        uid,
        syncId: attachment.syncId,
        deletedAt: now,
        driveFileId: attachment.driveFileId,
      );
      await (_db.delete(
        _db.workerAttachments,
      )..where((a) => a.id.equals(attachment.id))).go();
    } catch (_) {
      // Remains queued as pending_delete until reconnect.
    }
  }

  Future<void> deleteAttachmentsForWorker(String workerId) async {
    final rows = await (_db.select(
      _db.workerAttachments,
    )..where((a) => a.workerId.equals(workerId))).get();
    for (final row in rows) {
      await deleteAttachment(_mapRow(row));
    }
  }

  Future<String> ensureDriveFolderForWorker(
    WorkerProfile worker, {
    bool requestScopeIfNeeded = true,
  }) async {
    return _drive.ensureEntityFolder(
      await _descriptorForWorker(worker),
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
  }

  Future<int> syncDriveForWorker(
    WorkerProfile worker, {
    bool requestScopeIfNeeded = true,
  }) {
    return _enqueueSync(() async {
      final uid = _userIdProvider?.call();
      final online = await (_onlineCheck?.call() ?? Future<bool>.value(false));
      if (!online) {
        throw const SocketException('Offline');
      }

      final descriptor = await _descriptorForWorker(worker);
      final folderId = await _drive.ensureEntityFolder(
        descriptor,
        requestScopeIfNeeded: requestScopeIfNeeded,
      );
      final tombstonedDriveIds = <String>{};
      if (uid != null && uid.isNotEmpty) {
        final cloudDocs = await _firestore.fetchWorkerAttachments(uid);
        if (_userIdProvider?.call() != uid) {
          return 0;
        }
        for (final doc in cloudDocs) {
          if (doc.deleted &&
              doc.driveFileId != null &&
              doc.driveFileId!.isNotEmpty) {
            tombstonedDriveIds.add(doc.driveFileId!);
          }
        }
      }

      return _syncFilesInWorkerFolder(
        uid: uid,
        worker: worker,
        folderId: folderId,
        tombstonedDriveIds: tombstonedDriveIds,
        requestScopeIfNeeded: requestScopeIfNeeded,
      );
    });
  }

  Future<void> applyCloudAttachments(
    List<CloudWorkerAttachmentDocument> documents, {
    String? expectedUserId,
  }) async {
    if (documents.isEmpty) {
      return;
    }
    if (expectedUserId != null && _userIdProvider?.call() != expectedUserId) {
      return;
    }

    final toDeletePaths = <String>[];
    await _db.transaction(() async {
      for (final doc in documents) {
        if (doc.syncId.isEmpty) {
          continue;
        }

        final existing =
            await (_db.select(_db.workerAttachments)
                  ..where((a) => a.syncId.equals(doc.syncId))
                  ..limit(1))
                .getSingleOrNull();

        if (doc.deleted) {
          if (existing != null) {
            if (existing.localPath != null) {
              toDeletePaths.add(existing.localPath!);
            }
            await (_db.delete(
              _db.workerAttachments,
            )..where((a) => a.id.equals(existing.id))).go();
          }
          continue;
        }

        if (doc.workerId.isEmpty || doc.fileName.trim().isEmpty) {
          continue;
        }

        final modifiedUtc = _truncateUtcSeconds(doc.lastModified);
        final createdUtc = _truncateUtcSeconds(doc.createdAt);

        if (existing != null) {
          if (existing.syncStatus != AppConstants.syncStatusSynced &&
              _secondsAfter(existing.lastModified, modifiedUtc)) {
            continue;
          }
          final sameData =
              existing.workerId == doc.workerId &&
              existing.fileName == doc.fileName &&
              existing.mimeType == doc.mimeType &&
              existing.sizeBytes == doc.sizeBytes &&
              existing.driveFileId == doc.driveFileId &&
              existing.syncStatus == AppConstants.syncStatusSynced;
          if (sameData) {
            continue;
          }

          await (_db.update(
            _db.workerAttachments,
          )..where((a) => a.id.equals(existing.id))).write(
            WorkerAttachmentsCompanion(
              workerId: Value(doc.workerId),
              fileName: Value(doc.fileName),
              mimeType: Value(doc.mimeType),
              sizeBytes: Value(doc.sizeBytes),
              driveFileId: Value(doc.driveFileId),
              syncStatus: const Value(AppConstants.syncStatusSynced),
              lastModified: Value(modifiedUtc),
            ),
          );
        } else {
          await _db
              .into(_db.workerAttachments)
              .insert(
                WorkerAttachmentsCompanion.insert(
                  syncId: doc.syncId,
                  workerId: doc.workerId,
                  fileName: doc.fileName,
                  mimeType: doc.mimeType,
                  sizeBytes: Value(doc.sizeBytes),
                  driveFileId: Value(doc.driveFileId),
                  syncStatus: const Value(AppConstants.syncStatusSynced),
                  createdAt: createdUtc,
                  lastModified: modifiedUtc,
                ),
              );
        }
      }
    });

    for (final path in toDeletePaths) {
      await _deleteLocalFileSafely(path);
    }
  }

  /// Synchronizes pending worker attachments with Firestore & Drive, discovers
  /// manually placed files inside `Nudge/<Workers>/<WorkerName>/`, and
  /// reconciles files deleted in Drive.
  Future<int> syncWithCloud({
    required List<WorkerProfile> workers,
    bool requestScopeIfNeeded = false,
  }) {
    return _enqueueSync(
      () => _syncWithCloudImpl(
        workers: workers,
        requestScopeIfNeeded: requestScopeIfNeeded,
      ),
    );
  }

  Future<int> _syncWithCloudImpl({
    required List<WorkerProfile> workers,
    bool requestScopeIfNeeded = false,
  }) async {
    final uid = _userIdProvider?.call();
    if (uid == null || uid.isEmpty) {
      return 0;
    }
    final online = await (_onlineCheck?.call() ?? Future<bool>.value(false));
    if (!online) {
      return 0;
    }

    final workerById = <String, WorkerProfile>{
      for (final w in workers) w.id: w,
    };
    final allAttachments = await _db.select(_db.workerAttachments).get();
    for (final att in allAttachments) {
      if (att.syncStatus == AppConstants.syncStatusPendingDelete) {
        if (att.driveFileId != null && att.driveFileId!.isNotEmpty) {
          try {
            await _drive.deleteFile(att.driveFileId!);
          } catch (_) {}
        }
        await _firestore.markWorkerAttachmentDeleted(
          uid,
          syncId: att.syncId,
          deletedAt: att.lastModified,
          driveFileId: att.driveFileId,
        );
        await _deleteLocalFileSafely(att.localPath);
        await (_db.delete(
          _db.workerAttachments,
        )..where((a) => a.id.equals(att.id))).go();
        continue;
      }

      if (att.syncStatus == AppConstants.syncStatusPendingCreate ||
          att.syncStatus == AppConstants.syncStatusPendingUpdate) {
        if (_inFlightAttachmentSyncIds.contains(att.syncId)) {
          continue;
        }
        _inFlightAttachmentSyncIds.add(att.syncId);
        try {
          final fresh =
              await (_db.select(_db.workerAttachments)
                    ..where((a) => a.id.equals(att.id))
                    ..limit(1))
                  .getSingleOrNull();
          if (fresh == null ||
              fresh.syncStatus == AppConstants.syncStatusSynced ||
              fresh.syncStatus == AppConstants.syncStatusPendingDelete) {
            continue;
          }
          final worker = workerById[fresh.workerId];
          var driveFileId = fresh.driveFileId;
          if ((driveFileId == null || driveFileId.isEmpty) &&
              fresh.localPath != null &&
              worker != null) {
            final file = File(fresh.localPath!);
            if (await file.exists()) {
              try {
                driveFileId = await _drive.uploadFile(
                  file: file,
                  fileName: fresh.fileName,
                  mimeType: fresh.mimeType,
                  folder: await _descriptorForWorker(worker),
                  attachmentSyncId: fresh.syncId,
                  requestScopeIfNeeded: requestScopeIfNeeded,
                );
                await (_db.update(
                  _db.workerAttachments,
                )..where((a) => a.id.equals(fresh.id))).write(
                  WorkerAttachmentsCompanion(driveFileId: Value(driveFileId)),
                );
              } catch (_) {
                continue;
              }
            }
          }

          await _firestore.upsertWorkerAttachment(
            uid,
            CloudWorkerAttachmentDocument(
              syncId: fresh.syncId,
              workerId: fresh.workerId,
              fileName: fresh.fileName,
              mimeType: fresh.mimeType,
              sizeBytes: fresh.sizeBytes,
              driveFileId: driveFileId,
              deleted: false,
              createdAt: fresh.createdAt,
              lastModified: fresh.lastModified,
            ),
          );
          await (_db.update(
            _db.workerAttachments,
          )..where((a) => a.id.equals(fresh.id))).write(
            WorkerAttachmentsCompanion(
              driveFileId: Value(driveFileId),
              syncStatus: const Value(AppConstants.syncStatusSynced),
            ),
          );
        } finally {
          _inFlightAttachmentSyncIds.remove(att.syncId);
        }
      }
    }

    final refreshedCloudAttachments = await _firestore.fetchWorkerAttachments(
      uid,
    );
    if (_userIdProvider?.call() != uid) {
      return 0;
    }
    await applyCloudAttachments(refreshedCloudAttachments, expectedUserId: uid);

    final tombstonedDriveIds = <String>{
      for (final doc in refreshedCloudAttachments)
        if (doc.deleted &&
            doc.driveFileId != null &&
            doc.driveFileId!.isNotEmpty)
          doc.driveFileId!,
    };

    var discovered = 0;
    if (workers.isNotEmpty) {
      try {
        discovered += await _discoverRemoteWorkerFiles(
          uid: uid,
          workers: workers,
          tombstonedDriveIds: tombstonedDriveIds,
          requestScopeIfNeeded: requestScopeIfNeeded,
        );
      } catch (_) {
        // Non-fatal: manual Drive discovery must never break Firestore sync.
      }
    }
    return discovered;
  }

  Future<int> _discoverRemoteWorkerFiles({
    required String uid,
    required List<WorkerProfile> workers,
    required Set<String> tombstonedDriveIds,
    required bool requestScopeIfNeeded,
  }) async {
    final subfolders = await _drive.listCategorySubfolders(
      category: DriveEntityCategory.workers,
      categoryFolderName: await _resolveWorkersFolderName(),
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (_userIdProvider?.call() != uid) {
      return 0;
    }

    final workerById = <String, WorkerProfile>{
      for (final w in workers) w.id: w,
    };
    final workersByNormName = <String, List<WorkerProfile>>{};
    for (final w in workers) {
      final norm = TextNormalizer.normalizeForSearch(
        GoogleDriveFilesDatasourceImpl.sanitizeFolderName(w.name),
      );
      if (norm.isNotEmpty) {
        workersByNormName.putIfAbsent(norm, () => <WorkerProfile>[]).add(w);
      }
    }

    final visitedWorkerIds = <String>{};
    var changes = 0;
    for (final subfolder in subfolders) {
      if (_userIdProvider?.call() != uid) {
        return changes;
      }
      WorkerProfile? matched;
      final tagId = subfolder.entitySyncId;
      if (tagId != null && tagId.isNotEmpty) {
        matched = workerById[tagId];
      }
      if (matched == null) {
        final normFolder = TextNormalizer.normalizeForSearch(
          GoogleDriveFilesDatasourceImpl.sanitizeFolderName(subfolder.name),
        );
        final candidates = workersByNormName[normFolder];
        if (candidates != null && candidates.length == 1) {
          matched = candidates.single;
        }
      }
      if (matched == null) {
        continue;
      }
      visitedWorkerIds.add(matched.id);
      changes += await _syncFilesInWorkerFolder(
        uid: uid,
        worker: matched,
        folderId: subfolder.id,
        tombstonedDriveIds: tombstonedDriveIds,
        requestScopeIfNeeded: requestScopeIfNeeded,
      );
    }

    if (_userIdProvider?.call() != uid) {
      return changes;
    }

    final remainingAttachments = await _db.select(_db.workerAttachments).get();
    final now = _truncateUtcSeconds(DateTime.now());
    for (final row in remainingAttachments) {
      if (_userIdProvider?.call() != uid) {
        return changes;
      }
      final driveId = row.driveFileId;
      if (!workerById.containsKey(row.workerId) ||
          visitedWorkerIds.contains(row.workerId) ||
          row.syncStatus != AppConstants.syncStatusSynced ||
          driveId == null ||
          driveId.isEmpty ||
          _inFlightAttachmentSyncIds.contains(row.syncId)) {
        continue;
      }
      final exists = await _drive.fileExistsAndNotTrashed(
        driveId,
        requestScopeIfNeeded: requestScopeIfNeeded,
      );
      if (exists == false) {
        await _deleteLocalFileSafely(row.localPath);
        await (_db.delete(
          _db.workerAttachments,
        )..where((a) => a.id.equals(row.id))).go();
        try {
          await _firestore.markWorkerAttachmentDeleted(
            uid,
            syncId: row.syncId,
            deletedAt: now,
            driveFileId: driveId,
          );
        } catch (_) {}
        changes++;
      }
    }
    return changes;
  }

  Future<int> _syncFilesInWorkerFolder({
    required String? uid,
    required WorkerProfile worker,
    required String folderId,
    required Set<String> tombstonedDriveIds,
    required bool requestScopeIfNeeded,
  }) async {
    final remoteFiles = await _drive.listFilesInFolder(
      folderId,
      requestScopeIfNeeded: requestScopeIfNeeded,
    );

    final localAll = await _db.select(_db.workerAttachments).get();
    final localByDriveId = <String, WorkerAttachment>{};
    final localBySyncId = <String, WorkerAttachment>{};
    final localPendingDeleteDriveIds = <String>{};
    for (final row in localAll) {
      localBySyncId[row.syncId] = row;
      final dId = row.driveFileId;
      if (dId != null && dId.isNotEmpty) {
        localByDriveId[dId] = row;
        if (row.syncStatus == AppConstants.syncStatusPendingDelete) {
          localPendingDeleteDriveIds.add(dId);
        }
      }
    }

    var syncedCount = 0;
    for (final remote in remoteFiles) {
      if (uid != null && _userIdProvider?.call() != uid) {
        return syncedCount;
      }
      if (tombstonedDriveIds.contains(remote.id) ||
          localPendingDeleteDriveIds.contains(remote.id)) {
        continue;
      }

      final safeName = _sanitizeFileName(remote.name);
      final createdUtc = _truncateUtcSeconds(
        remote.createdAt ?? DateTime.now(),
      );
      final modifiedUtc = _truncateUtcSeconds(
        remote.modifiedAt ?? remote.createdAt ?? DateTime.now(),
      );
      final existing = localByDriveId[remote.id];
      final taggedSyncId = remote.attachmentSyncId?.trim();
      if (existing == null && taggedSyncId != null && taggedSyncId.isNotEmpty) {
        final bySync = localBySyncId[taggedSyncId];
        if (bySync != null) {
          if (bySync.syncStatus == AppConstants.syncStatusPendingDelete) {
            continue;
          }
          if (bySync.driveFileId == null || bySync.driveFileId!.isEmpty) {
            await (_db.update(
              _db.workerAttachments,
            )..where((a) => a.id.equals(bySync.id))).write(
              WorkerAttachmentsCompanion(
                driveFileId: Value(remote.id),
                lastModified: Value(modifiedUtc),
              ),
            );
          }
          continue;
        }
      }

      if (existing == null) {
        final syncId = 'drive-${remote.id}';
        final alreadyBySyncId = localBySyncId[syncId];
        if (alreadyBySyncId != null) {
          continue;
        }
        await _db
            .into(_db.workerAttachments)
            .insert(
              WorkerAttachmentsCompanion.insert(
                syncId: syncId,
                workerId: worker.id,
                fileName: safeName,
                mimeType: remote.mimeType,
                sizeBytes: Value(remote.sizeBytes),
                driveFileId: Value(remote.id),
                syncStatus: const Value(AppConstants.syncStatusSynced),
                createdAt: createdUtc,
                lastModified: modifiedUtc,
              ),
            );
        if (uid != null && uid.isNotEmpty) {
          try {
            await _firestore.upsertWorkerAttachment(
              uid,
              CloudWorkerAttachmentDocument(
                syncId: syncId,
                workerId: worker.id,
                fileName: safeName,
                mimeType: remote.mimeType,
                sizeBytes: remote.sizeBytes,
                driveFileId: remote.id,
                deleted: false,
                createdAt: createdUtc,
                lastModified: modifiedUtc,
              ),
            );
          } catch (_) {}
        }
        syncedCount++;
      } else if (existing.syncStatus == AppConstants.syncStatusSynced &&
          (existing.fileName != safeName ||
              existing.mimeType != remote.mimeType ||
              existing.sizeBytes != remote.sizeBytes)) {
        await (_db.update(
          _db.workerAttachments,
        )..where((a) => a.id.equals(existing.id))).write(
          WorkerAttachmentsCompanion(
            fileName: Value(safeName),
            mimeType: Value(remote.mimeType),
            sizeBytes: Value(remote.sizeBytes),
            lastModified: Value(modifiedUtc),
          ),
        );
        if (uid != null && uid.isNotEmpty) {
          try {
            await _firestore.upsertWorkerAttachment(
              uid,
              CloudWorkerAttachmentDocument(
                syncId: existing.syncId,
                workerId: existing.workerId,
                fileName: safeName,
                mimeType: remote.mimeType,
                sizeBytes: remote.sizeBytes,
                driveFileId: existing.driveFileId,
                deleted: false,
                createdAt: existing.createdAt,
                lastModified: modifiedUtc,
              ),
            );
          } catch (_) {}
        }
        syncedCount++;
      }
    }

    final remoteIds = <String>{for (final r in remoteFiles) r.id};
    final now = _truncateUtcSeconds(DateTime.now());
    for (final row in localAll) {
      if (uid != null && _userIdProvider?.call() != uid) {
        return syncedCount;
      }
      if (row.workerId != worker.id) {
        continue;
      }
      final driveId = row.driveFileId;
      if (row.syncStatus != AppConstants.syncStatusSynced ||
          driveId == null ||
          driveId.isEmpty ||
          _inFlightAttachmentSyncIds.contains(row.syncId) ||
          remoteIds.contains(driveId)) {
        continue;
      }
      final exists = await _drive.fileExistsAndNotTrashed(
        driveId,
        requestScopeIfNeeded: requestScopeIfNeeded,
      );
      if (exists == false) {
        await _deleteLocalFileSafely(row.localPath);
        await (_db.delete(
          _db.workerAttachments,
        )..where((a) => a.id.equals(row.id))).go();
        if (uid != null && uid.isNotEmpty) {
          try {
            await _firestore.markWorkerAttachmentDeleted(
              uid,
              syncId: row.syncId,
              deletedAt: now,
              driveFileId: driveId,
            );
          } catch (_) {}
        }
        syncedCount++;
      }
    }
    return syncedCount;
  }

  Future<void> clearLocalAttachmentFiles() async {
    try {
      final dir = await _attachmentsDirProvider();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  WorkerAttachmentEntity _mapRow(WorkerAttachment row) {
    return WorkerAttachmentEntity(
      id: row.id,
      syncId: row.syncId,
      workerId: row.workerId,
      fileName: row.fileName,
      mimeType: row.mimeType,
      sizeBytes: row.sizeBytes,
      localPath: row.localPath,
      driveFileId: row.driveFileId,
      syncStatus: AppointmentSyncStatus.fromDbValue(row.syncStatus),
      createdAt: row.createdAt.toLocal(),
      lastModified: row.lastModified.toLocal(),
    );
  }

  Future<void> _deleteLocalFileSafely(String? path) async {
    if (path == null || path.isEmpty) {
      return;
    }
    try {
      final attachmentsDir = await _attachmentsDirProvider();
      if (!p.isWithin(attachmentsDir.path, path)) {
        return;
      }
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  String _sanitizeFileName(String raw) {
    final base = p.basename(raw.trim());
    final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      return 'archivo';
    }
    return cleaned.length > 80
        ? cleaned.substring(cleaned.length - 80)
        : cleaned;
  }

  DateTime _truncateUtcSeconds(DateTime value) {
    final utc = value.toUtc();
    return DateTime.fromMillisecondsSinceEpoch(
      (utc.millisecondsSinceEpoch ~/ 1000) * 1000,
      isUtc: true,
    );
  }

  bool _secondsAfter(DateTime a, DateTime b) {
    return (a.toUtc().millisecondsSinceEpoch ~/ 1000) >
        (b.toUtc().millisecondsSinceEpoch ~/ 1000);
  }
}

final workerAttachmentsRepositoryProvider =
    Provider<WorkerAttachmentsRepository>((Ref ref) {
      return WorkerAttachmentsRepository(
        ref.watch(appDatabaseProvider),
        firestoreDatasource: ref.watch(firestoreSyncDatasourceProvider),
        driveDatasource: ref.watch(googleDriveFilesDatasourceProvider),
        currentUserId: () => ref.read(authControllerProvider).user?.id,
        isOnline: () => ref.read(connectivityServiceProvider).isOnline,
        workersFolderNameProvider: () async =>
            AppLocalizations.current.workerFolderLabel,
      );
    });

final workerAttachmentsProvider =
    StreamProvider.family<List<WorkerAttachmentEntity>, String>((
      Ref ref,
      String workerId,
    ) {
      return ref
          .watch(workerAttachmentsRepositoryProvider)
          .watchAttachmentsForWorker(workerId);
    });

final workerAttachmentCountsProvider = StreamProvider<Map<String, int>>((
  Ref ref,
) {
  return ref
      .watch(workerAttachmentsRepositoryProvider)
      .watchAttachmentCountsByWorker();
});
