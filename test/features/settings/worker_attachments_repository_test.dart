import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

class _FakeWorkerDriveDatasource implements GoogleDriveFilesDatasource {
  final Map<String, Uint8List> _files = <String, Uint8List>{};
  final Map<String, String> _foldersByKey = <String, String>{};
  final Map<String, DriveRemoteSubfolder> _subfoldersById =
      <String, DriveRemoteSubfolder>{};
  final Map<String, DriveEntityCategory> _categoryByFolderId =
      <String, DriveEntityCategory>{};
  final Map<String, List<DriveRemoteFile>> _filesByFolderId =
      <String, List<DriveRemoteFile>>{};
  DriveFolderDescriptor? lastUploadedFolder;
  int uploadCalls = 0;
  Completer<void>? pendingUploadCompleter;
  int _counter = 1;
  int _folderCounter = 1;

  @override
  void clearFolderCache() {}

  @override
  Future<String> ensureRootFolder({bool requestScopeIfNeeded = false}) async =>
      'drive_root_nudge';

  @override
  Future<String> ensureEntityFolder(
    DriveFolderDescriptor folder, {
    bool requestScopeIfNeeded = false,
  }) async {
    final key = '${folder.category.name}|${folder.entitySyncId}';
    final existing = _foldersByKey[key];
    if (existing != null) {
      return existing;
    }
    final id = 'wfolder_${_folderCounter++}';
    _foldersByKey[key] = id;
    _categoryByFolderId[id] = folder.category;
    _subfoldersById[id] = DriveRemoteSubfolder(
      id: id,
      name: GoogleDriveFilesDatasourceImpl.sanitizeFolderName(
        folder.entityName,
      ),
      entitySyncId: folder.entitySyncId,
    );
    _filesByFolderId.putIfAbsent(id, () => <DriveRemoteFile>[]);
    return id;
  }

  String addManualFile({
    required String workerFolderName,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/pdf',
  }) {
    String? folderId;
    final normTarget = TextNormalizer.normalizeForSearch(workerFolderName);
    for (final entry in _subfoldersById.entries) {
      if (_categoryByFolderId[entry.key] == DriveEntityCategory.workers &&
          TextNormalizer.normalizeForSearch(entry.value.name) == normTarget) {
        folderId = entry.key;
        break;
      }
    }
    if (folderId == null) {
      folderId = 'wfolder_${_folderCounter++}';
      _categoryByFolderId[folderId] = DriveEntityCategory.workers;
      _subfoldersById[folderId] = DriveRemoteSubfolder(
        id: folderId,
        name: workerFolderName,
      );
      _filesByFolderId[folderId] = <DriveRemoteFile>[];
    }

    final driveId = 'w_manual_${_counter++}';
    _files[driveId] = bytes;
    _filesByFolderId[folderId]!.add(
      DriveRemoteFile(
        id: driveId,
        name: fileName,
        mimeType: mimeType,
        sizeBytes: bytes.length,
        createdAt: DateTime.now().toUtc(),
        modifiedAt: DateTime.now().toUtc(),
      ),
    );
    return driveId;
  }

  @override
  Future<List<DriveRemoteSubfolder>> listCategorySubfolders({
    required DriveEntityCategory category,
    required String categoryFolderName,
    bool requestScopeIfNeeded = false,
  }) async {
    return _subfoldersById.entries
        .where((e) => _categoryByFolderId[e.key] == category)
        .map((e) => e.value)
        .toList(growable: false);
  }

  @override
  Future<List<DriveRemoteFile>> listFilesInFolder(
    String folderId, {
    bool requestScopeIfNeeded = false,
  }) async {
    return List<DriveRemoteFile>.of(
      _filesByFolderId[folderId] ?? const <DriveRemoteFile>[],
    );
  }

  @override
  Future<String> uploadFile({
    required File file,
    required String fileName,
    required String mimeType,
    DriveFolderDescriptor? folder,
    String? attachmentSyncId,
    bool requestScopeIfNeeded = false,
  }) async {
    uploadCalls++;
    lastUploadedFolder = folder;
    if (pendingUploadCompleter != null &&
        !pendingUploadCompleter!.isCompleted) {
      await pendingUploadCompleter!.future;
    }
    final cleanSyncId = attachmentSyncId?.trim();
    if (folder != null) {
      final folderId = await ensureEntityFolder(folder);
      if (cleanSyncId != null && cleanSyncId.isNotEmpty) {
        final existing =
            (_filesByFolderId[folderId] ?? const <DriveRemoteFile>[])
                .where((DriveRemoteFile f) => f.attachmentSyncId == cleanSyncId)
                .firstOrNull;
        if (existing != null) {
          return existing.id;
        }
      }
      final id = 'w_drive_${_counter++}';
      final bytes = await file.readAsBytes();
      _files[id] = bytes;
      _filesByFolderId[folderId]!.add(
        DriveRemoteFile(
          id: id,
          name: fileName,
          mimeType: mimeType,
          sizeBytes: bytes.length,
          createdAt: DateTime.now().toUtc(),
          modifiedAt: DateTime.now().toUtc(),
          attachmentSyncId: cleanSyncId,
        ),
      );
      return id;
    }
    final id = 'w_drive_${_counter++}';
    final bytes = await file.readAsBytes();
    _files[id] = bytes;
    return id;
  }

  @override
  Future<bool?> fileExistsAndNotTrashed(
    String driveFileId, {
    bool requestScopeIfNeeded = false,
  }) async => _files.containsKey(driveFileId.trim());

  @override
  Future<File> downloadFile({
    required String driveFileId,
    required File destination,
    String? mimeType,
    bool requestScopeIfNeeded = true,
  }) async {
    final bytes = _files[driveFileId];
    if (bytes == null) {
      throw const DriveSyncUnavailableException('No encontrado.');
    }
    await destination.parent.create(recursive: true);
    await destination.writeAsBytes(bytes);
    return destination;
  }

  @override
  Future<void> deleteFile(String driveFileId) async {
    _files.remove(driveFileId);
    for (final list in _filesByFolderId.values) {
      list.removeWhere((DriveRemoteFile f) => f.id == driveFileId);
    }
  }
}

class _FakeWorkerCloudFirestore implements FirestoreSyncDatasource {
  CloudSettingsDocument? storedSettings;
  final Map<String, CloudWorkerAttachmentDocument> workerAttachments =
      <String, CloudWorkerAttachmentDocument>{};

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
  Future<void> markTemplateDeleted(
    String userId, {
    required String templateId,
    required DateTime deletedAt,
  }) async {}

  @override
  Stream<CloudSettingsDocument?> watchSettings(String userId) =>
      const Stream<CloudSettingsDocument?>.empty();

  @override
  Future<List<CloudWorkerAttachmentDocument>> fetchWorkerAttachments(
    String userId,
  ) async => workerAttachments.values.toList(growable: false);

  @override
  Stream<List<CloudWorkerAttachmentDocument>> watchWorkerAttachments(
    String userId,
  ) => const Stream<List<CloudWorkerAttachmentDocument>>.empty();

  @override
  Future<void> upsertWorkerAttachment(
    String userId,
    CloudWorkerAttachmentDocument document,
  ) async {
    workerAttachments[document.syncId] = document;
  }

  @override
  Future<void> markWorkerAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  }) async {
    final prev = workerAttachments[syncId];
    workerAttachments[syncId] = CloudWorkerAttachmentDocument(
      syncId: syncId,
      workerId: prev?.workerId ?? '',
      fileName: prev?.fileName ?? '',
      mimeType: prev?.mimeType ?? 'application/pdf',
      sizeBytes: prev?.sizeBytes ?? 0,
      driveFileId: driveFileId ?? prev?.driveFileId,
      deleted: true,
      createdAt:
          prev?.createdAt ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      lastModified: deletedAt.toUtc(),
    );
  }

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
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Worker profile notes & WorkerAttachmentsRepository', () {
    test('syncs worker notes and Drive subfolder files across devices, discovers manual uploads, and clears on account switch', () async {
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      final firestore = _FakeWorkerCloudFirestore();
      final drive = _FakeWorkerDriveDatasource();
      final tempDirA = await Directory.systemTemp.createTemp('nudge_wa_a_');
      final tempDirB = await Directory.systemTemp.createTemp('nudge_wa_b_');
      final sourceDir = await Directory.systemTemp.createTemp('nudge_wa_s_');

      try {
        final settingsA = SettingsRepository(
          dbA,
          firestoreDatasource: firestore,
          currentUserId: () => 'uid_workers',
          isOnline: () async => true,
        );
        final settingsB = SettingsRepository(
          dbB,
          firestoreDatasource: firestore,
          currentUserId: () => 'uid_workers',
          isOnline: () async => true,
        );
        final workerRepoA = WorkerAttachmentsRepository(
          dbA,
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_workers',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirA,
          workersFolderNameProvider: () async => 'Agentes',
        );
        final workerRepoB = WorkerAttachmentsRepository(
          dbB,
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_workers',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirB,
          workersFolderNameProvider: () async => 'Agentes',
        );

        const workerAna = WorkerProfile(
          id: 'w_ana',
          name: 'Dra. Ana',
          colorId: '7',
          notes: 'Solo atiende lunes y miércoles',
        );
        await settingsA.saveMultiWorkerSettings(
          enabled: true,
          workers: const <WorkerProfile>[workerAna],
        );

        // Simulate manual file uploaded into Drive under Nudge/Agentes/Dra. Ana/.
        final manualDriveId = drive.addManualFile(
          workerFolderName: 'Dra. Ana',
          fileName: 'Cedula profesional.pdf',
          bytes: Uint8List.fromList(<int>[7, 8, 9]),
        );

        final pdfFile = File('${sourceDir.path}/comision.pdf');
        await pdfFile.writeAsBytes(Uint8List.fromList(<int>[1, 2, 3]));
        final added = await workerRepoA.addAttachment(
          worker: workerAna,
          sourceFile: pdfFile,
          originalFileName: 'comision.pdf',
          mimeType: 'application/pdf',
        );
        expect(added.warning, isNull);
        expect(drive.lastUploadedFolder?.category, DriveEntityCategory.workers);
        expect(drive.lastUploadedFolder?.categoryFolderName, 'Agentes');
        expect(drive.lastUploadedFolder?.entitySyncId, 'w_ana');

        final discovered = await workerRepoA.syncWithCloud(
          workers: const <WorkerProfile>[workerAna],
        );
        expect(discovered, 1);

        final countsA = await workerRepoA.watchAttachmentCountsByWorker().first;
        expect(countsA['w_ana'], 2);

        // Second device receives both worker notes and attachments (including manual Drive file).
        await settingsB.syncWithCloud();
        final prefsB = await settingsB.getPreferences();
        expect(prefsB.workers.single.notes, 'Solo atiende lunes y miércoles');

        await workerRepoB.syncWithCloud(workers: prefsB.workers);
        final attachmentsB = await workerRepoB
            .watchAttachmentsForWorker('w_ana')
            .first;
        expect(attachmentsB, hasLength(2));
        final manualAttB = attachmentsB.firstWhere(
          (a) => a.driveFileId == manualDriveId,
        );
        final downloaded = await workerRepoB.ensureLocalAttachmentFile(
          manualAttB,
        );
        expect(
          await downloaded.readAsBytes(),
          Uint8List.fromList(<int>[7, 8, 9]),
        );

        // Account switch clears local worker attachments cleanly.
        await LocalAppointmentsDatasource(dbA).clearAllLocalUserData();
        expect(
          await workerRepoA.watchAttachmentsForWorker('w_ana').first,
          isEmpty,
        );
      } finally {
        await dbA.close();
        await dbB.close();
        if (await tempDirA.exists()) await tempDirA.delete(recursive: true);
        if (await tempDirB.exists()) await tempDirB.delete(recursive: true);
        if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
      }
    });

    test('deduplicates concurrent worker uploads and reconciles Drive deletions across devices', () async {
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      final firestore = _FakeWorkerCloudFirestore();
      final drive = _FakeWorkerDriveDatasource();
      final tempDirA = await Directory.systemTemp.createTemp('nudge_wdup_a_');
      final tempDirB = await Directory.systemTemp.createTemp('nudge_wdup_b_');
      final sourceDir = await Directory.systemTemp.createTemp('nudge_wdup_s_');

      try {
        final repoA = WorkerAttachmentsRepository(
          dbA,
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_wdup',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirA,
          workersFolderNameProvider: () async => 'Agentes',
        );
        final repoB = WorkerAttachmentsRepository(
          dbB,
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_wdup',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirB,
          workersFolderNameProvider: () async => 'Agentes',
        );

        const worker = WorkerProfile(
          id: 'w1',
          name: 'Dr. Marcos',
          colorId: '2',
        );
        final src = File('${sourceDir.path}/contrato.pdf');
        await src.writeAsBytes(Uint8List.fromList(<int>[10, 20, 30]));

        final gate = Completer<void>();
        drive.pendingUploadCompleter = gate;
        final addFuture = repoA.addAttachment(
          worker: worker,
          sourceFile: src,
          originalFileName: 'contrato.pdf',
          mimeType: 'application/pdf',
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final syncFuture = repoA.syncWithCloud(
          workers: const <WorkerProfile>[worker],
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        gate.complete();
        drive.pendingUploadCompleter = null;

        final added = await addFuture;
        await syncFuture;
        expect(added.warning, isNull);
        expect(drive.uploadCalls, 1);

        await repoB.syncWithCloud(workers: const <WorkerProfile>[worker]);
        expect(await repoB.watchAttachmentsForWorker('w1').first, hasLength(1));

        // External deletion in Drive removes the attachment on A and B.
        await drive.deleteFile(added.attachment.driveFileId!);
        final deletedChanges = await repoA.syncDriveForWorker(worker);
        expect(deletedChanges, 1);
        expect(await repoA.watchAttachmentsForWorker('w1').first, isEmpty);

        await repoB.syncWithCloud(workers: const <WorkerProfile>[worker]);
        expect(await repoB.watchAttachmentsForWorker('w1').first, isEmpty);
      } finally {
        await dbA.close();
        await dbB.close();
        if (await tempDirA.exists()) await tempDirA.delete(recursive: true);
        if (await tempDirB.exists()) await tempDirB.delete(recursive: true);
        if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
      }
    });
  });
}
