import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';

class _InMemoryGoogleDriveDatasource implements GoogleDriveFilesDatasource {
  final Map<String, Uint8List> _files = <String, Uint8List>{};
  final Map<String, String> _foldersByKey = <String, String>{};
  final Map<String, DriveRemoteSubfolder> _subfoldersById =
      <String, DriveRemoteSubfolder>{};
  final Map<String, DriveEntityCategory> _categoryByFolderId =
      <String, DriveEntityCategory>{};
  final Map<String, String> _categoryNameByFolderId = <String, String>{};
  final Map<String, List<DriveRemoteFile>> _filesByFolderId =
      <String, List<DriveRemoteFile>>{};
  DriveFolderDescriptor? lastUploadedFolder;
  int uploadCalls = 0;
  Completer<void>? pendingUploadCompleter;
  bool forceNullExistence = false;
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
    final key =
        '${folder.category.name}|${folder.categoryFolderName}|${folder.entitySyncId}';
    final existing = _foldersByKey[key];
    if (existing != null) {
      return existing;
    }
    final id = 'folder_${_folderCounter++}';
    _foldersByKey[key] = id;
    _categoryByFolderId[id] = folder.category;
    _categoryNameByFolderId[id] = folder.categoryFolderName;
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
    required String categoryFolderName,
    required String entityFolderName,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/pdf',
  }) {
    String? folderId;
    final normCategory = TextNormalizer.normalizeForSearch(categoryFolderName);
    final normTarget = TextNormalizer.normalizeForSearch(entityFolderName);
    for (final entry in _subfoldersById.entries) {
      final catName = _categoryNameByFolderId[entry.key] ?? '';
      if (_categoryByFolderId[entry.key] == DriveEntityCategory.clients &&
          TextNormalizer.normalizeForSearch(catName) == normCategory &&
          TextNormalizer.normalizeForSearch(entry.value.name) == normTarget) {
        folderId = entry.key;
        break;
      }
    }
    if (folderId == null) {
      folderId = 'folder_${_folderCounter++}';
      _categoryByFolderId[folderId] = DriveEntityCategory.clients;
      _categoryNameByFolderId[folderId] = categoryFolderName;
      _subfoldersById[folderId] = DriveRemoteSubfolder(
        id: folderId,
        name: entityFolderName,
      );
      _filesByFolderId[folderId] = <DriveRemoteFile>[];
    }

    final driveId = 'manual_${_counter++}';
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
    final normCat = TextNormalizer.normalizeForSearch(categoryFolderName);
    return _subfoldersById.entries
        .where(
          (e) =>
              _categoryByFolderId[e.key] == category &&
              TextNormalizer.normalizeForSearch(
                    _categoryNameByFolderId[e.key] ?? '',
                  ) ==
                  normCat,
        )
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

  void deleteSubfolderFromDrive(String categoryFolderName, String entityName) {
    final normCat = TextNormalizer.normalizeForSearch(categoryFolderName);
    final normTarget = TextNormalizer.normalizeForSearch(entityName);
    final idsToRemove = <String>[];
    for (final entry in _subfoldersById.entries) {
      final catName = _categoryNameByFolderId[entry.key] ?? '';
      if (TextNormalizer.normalizeForSearch(catName) == normCat &&
          TextNormalizer.normalizeForSearch(entry.value.name) == normTarget) {
        idsToRemove.add(entry.key);
      }
    }
    for (final folderId in idsToRemove) {
      final removedFiles =
          _filesByFolderId.remove(folderId) ?? const <DriveRemoteFile>[];
      for (final f in removedFiles) {
        _files.remove(f.id);
      }
      _subfoldersById.remove(folderId);
      _categoryByFolderId.remove(folderId);
      _categoryNameByFolderId.remove(folderId);
      _foldersByKey.removeWhere((_, String val) => val == folderId);
    }
  }

  String addRootLegacyFile({
    required String fileName,
    required Uint8List bytes,
  }) {
    final driveId = 'legacy_${_counter++}';
    _files[driveId] = bytes;
    return driveId;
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
      final id = 'drive_${_counter++}';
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
    final id = 'drive_${_counter++}';
    final bytes = await file.readAsBytes();
    _files[id] = bytes;
    return id;
  }

  @override
  Future<bool?> fileExistsAndNotTrashed(
    String driveFileId, {
    bool requestScopeIfNeeded = false,
  }) async {
    if (forceNullExistence) {
      return null;
    }
    return _files.containsKey(driveFileId.trim());
  }

  @override
  Future<File> downloadFile({
    required String driveFileId,
    required File destination,
    String? mimeType,
    bool requestScopeIfNeeded = true,
  }) async {
    final bytes = _files[driveFileId];
    if (bytes == null) {
      throw const DriveSyncUnavailableException('No encontrado en Drive fake.');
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

class _InMemoryClientsFirestore implements FirestoreSyncDatasource {
  final Map<String, CloudClientDocument> _clients =
      <String, CloudClientDocument>{};
  final Map<String, CloudAttachmentDocument> _attachments =
      <String, CloudAttachmentDocument>{};
  bool failNextAttachmentUpsert = false;

  @override
  Future<List<CloudClientDocument>> fetchClients(String userId) async =>
      _clients.values.toList(growable: false);

  @override
  Stream<List<CloudClientDocument>> watchClients(String userId) =>
      const Stream<List<CloudClientDocument>>.empty();

  @override
  Future<void> upsertClient(String userId, CloudClientDocument document) async {
    _clients[document.syncId] = document;
  }

  @override
  Future<void> markClientDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
  }) async {
    final prev = _clients[syncId];
    _clients[syncId] = CloudClientDocument(
      syncId: syncId,
      googleContactId: prev?.googleContactId,
      name: prev?.name ?? '',
      rawPhone: prev?.rawPhone ?? '',
      phoneE164: prev?.phoneE164 ?? '',
      generalNotes: prev?.generalNotes,
      deleted: true,
      lastModified: deletedAt.toUtc(),
    );
  }

  @override
  Future<void> markTemplateDeleted(
    String userId, {
    required String templateId,
    required DateTime deletedAt,
  }) async {}

  @override
  Future<List<CloudAttachmentDocument>> fetchClientAttachments(
    String userId,
  ) async => _attachments.values.toList(growable: false);

  @override
  Stream<List<CloudAttachmentDocument>> watchClientAttachments(String userId) =>
      const Stream<List<CloudAttachmentDocument>>.empty();

  @override
  Future<void> upsertClientAttachment(
    String userId,
    CloudAttachmentDocument document,
  ) async {
    if (failNextAttachmentUpsert) {
      failNextAttachmentUpsert = false;
      throw StateError('Transient Firestore error');
    }
    _attachments[document.syncId] = document;
  }

  @override
  Future<void> markClientAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  }) async {
    final prev = _attachments[syncId];
    _attachments[syncId] = CloudAttachmentDocument(
      syncId: syncId,
      clientSyncId: prev?.clientSyncId ?? '',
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
  Future<CloudSettingsDocument?> fetchSettings(String userId) async => null;

  @override
  Stream<CloudSettingsDocument?> watchSettings(String userId) =>
      const Stream<CloudSettingsDocument?>.empty();

  @override
  Future<void> upsertSettings(
    String userId,
    CloudSettingsDocument document,
  ) async {}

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

  group('ClientsRepository notes & Drive attachments', () {
    test(
      'syncs general notes and PDF/photo attachments across two devices',
      () async {
        final dbA = AppDatabase(NativeDatabase.memory());
        final dbB = AppDatabase(NativeDatabase.memory());
        final firestore = _InMemoryClientsFirestore();
        final drive = _InMemoryGoogleDriveDatasource();
        final tempDirA = await Directory.systemTemp.createTemp('nudge_test_a_');
        final tempDirB = await Directory.systemTemp.createTemp('nudge_test_b_');
        final sourceDir = await Directory.systemTemp.createTemp('nudge_src_');

        try {
          final repoA = ClientsRepository(
            dbA,
            localAppointmentsDatasource: LocalAppointmentsDatasource(dbA),
            firestoreDatasource: firestore,
            driveDatasource: drive,
            currentUserId: () => 'uid_1',
            isOnline: () async => true,
            attachmentsDirectoryProvider: () async => tempDirA,
          );
          final repoB = ClientsRepository(
            dbB,
            localAppointmentsDatasource: LocalAppointmentsDatasource(dbB),
            firestoreDatasource: firestore,
            driveDatasource: drive,
            currentUserId: () => 'uid_1',
            isOnline: () async => true,
            attachmentsDirectoryProvider: () async => tempDirB,
          );

          final clientA = await repoA.createOrUpdateClient(
            name: 'Paciente Laura',
            rawPhone: '5512345678',
            phoneE164: '5215512345678',
          );
          await repoA.updateGeneralNotes(clientA.id, 'Alergia a penicilina');

          final pdfFile = File('${sourceDir.path}/expediente.pdf');
          await pdfFile.writeAsBytes(Uint8List.fromList(<int>[1, 2, 3, 4]));

          final added = await repoA.addAttachment(
            client: clientA,
            sourceFile: pdfFile,
            originalFileName: '../expediente.pdf',
            mimeType: 'application/pdf',
          );
          expect(added.warning, isNull);
          expect(added.attachment.fileName, 'expediente.pdf');
          expect(added.attachment.driveFileId, isNotNull);

          await repoB.syncWithCloud();

          final clientsB = await repoB.watchClients().first;
          expect(clientsB, hasLength(1));
          expect(clientsB.single.generalNotes, 'Alergia a penicilina');
          expect(clientsB.single.attachmentCount, 1);

          final attachmentsB = await repoB
              .watchAttachmentsForClient(clientsB.single.id)
              .first;
          expect(attachmentsB, hasLength(1));
          expect(attachmentsB.single.localPath, isNull);

          final downloaded = await repoB.ensureLocalAttachmentFile(
            attachmentsB.single,
          );
          expect(await downloaded.exists(), isTrue);
          expect(
            await downloaded.readAsBytes(),
            Uint8List.fromList(<int>[1, 2, 3, 4]),
          );

          await repoB.deleteAttachment(attachmentsB.single);
          await repoA.syncWithCloud();
          expect(
            await repoA.watchAttachmentsForClient(clientA.id).first,
            isEmpty,
          );
        } finally {
          await dbA.close();
          await dbB.close();
          if (await tempDirA.exists()) await tempDirA.delete(recursive: true);
          if (await tempDirB.exists()) await tempDirB.delete(recursive: true);
          if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
        }
      },
    );

    test('keeps two distinct clients sharing one phone number isolated across devices and renames', () async {
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      final firestore = _InMemoryClientsFirestore();
      final drive = _InMemoryGoogleDriveDatasource();
      final tempDirA = await Directory.systemTemp.createTemp('nudge_shared_a_');
      final tempDirB = await Directory.systemTemp.createTemp('nudge_shared_b_');

      try {
        final repoA = ClientsRepository(
          dbA,
          localAppointmentsDatasource: LocalAppointmentsDatasource(dbA),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_shared',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirA,
        );
        final repoB = ClientsRepository(
          dbB,
          localAppointmentsDatasource: LocalAppointmentsDatasource(dbB),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_shared',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirB,
        );

        final sofia = await repoA.createOrUpdateClient(
          name: 'Sofía Hernández',
          rawPhone: '461 123 4567',
          phoneE164: '524611234567',
          googleContactId: 'gcontact_family',
        );
        final mateo = await repoA.createOrUpdateClient(
          name: 'Mateo Hernández',
          rawPhone: '461 123 4567',
          phoneE164: '524611234567',
          googleContactId: 'gcontact_family',
        );

        expect(sofia.id, isNot(mateo.id));
        expect(sofia.syncId, isNot(mateo.syncId));

        await repoA.updateGeneralNotes(sofia.id, 'Paciente pediátrica');
        await repoA.updateGeneralNotes(mateo.id, 'Control dental');

        await repoA.createOrUpdateClient(
          existingClientId: mateo.id,
          name: 'Mateo H. López',
          rawPhone: '461 123 4567',
          phoneE164: '524611234567',
          googleContactId: 'gcontact_family',
        );

        await repoA.syncWithCloud();
        await repoB.syncWithCloud();

        final clientsA = await repoA.watchClients().first;
        final clientsB = await repoB.watchClients().first;
        expect(clientsA, hasLength(2));
        expect(clientsB, hasLength(2));

        final sofiaB = clientsB.firstWhere((c) => c.syncId == sofia.syncId);
        final mateoB = clientsB.firstWhere((c) => c.syncId == mateo.syncId);
        expect(sofiaB.name, 'Sofía Hernández');
        expect(sofiaB.generalNotes, 'Paciente pediátrica');
        expect(mateoB.name, 'Mateo H. López');
        expect(mateoB.generalNotes, 'Control dental');
        expect(sofiaB.phoneE164, '524611234567');
        expect(mateoB.phoneE164, '524611234567');
      } finally {
        await dbA.close();
        await dbB.close();
        if (await tempDirA.exists()) await tempDirA.delete(recursive: true);
        if (await tempDirB.exists()) await tempDirB.delete(recursive: true);
      }
    });

    test('organizes uploads into client subfolders, discovers manual Drive files, and honors tombstones', () async {
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      final firestore = _InMemoryClientsFirestore();
      final drive = _InMemoryGoogleDriveDatasource();
      final tempDirA = await Directory.systemTemp.createTemp('nudge_drv_a_');
      final tempDirB = await Directory.systemTemp.createTemp('nudge_drv_b_');
      final sourceDir = await Directory.systemTemp.createTemp('nudge_drv_s_');

      try {
        final repoA = ClientsRepository(
          dbA,
          localAppointmentsDatasource: LocalAppointmentsDatasource(dbA),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_1',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirA,
          clientsFolderNameProvider: () async => 'Pacientes',
        );
        final repoB = ClientsRepository(
          dbB,
          localAppointmentsDatasource: LocalAppointmentsDatasource(dbB),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_1',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirB,
          clientsFolderNameProvider: () async => 'Pacientes',
        );

        final clientA = await repoA.createOrUpdateClient(
          name: 'Camila / Reyes',
          rawPhone: '5511122233',
          phoneE164: '5215511122233',
        );

        final src = File('${sourceDir.path}/historia.pdf');
        await src.writeAsBytes(Uint8List.fromList(<int>[10, 20, 30]));
        final uploaded = await repoA.addAttachment(
          client: clientA,
          sourceFile: src,
          originalFileName: 'historia.pdf',
          mimeType: 'application/pdf',
        );
        expect(uploaded.warning, isNull);
        expect(drive.lastUploadedFolder?.categoryFolderName, 'Pacientes');
        expect(drive.lastUploadedFolder?.entitySyncId, clientA.syncId);
        expect(drive.lastUploadedFolder?.entityName, 'Camila / Reyes');

        // User manually drops a file into Drive under Nudge/Pacientes/Camila Reyes/
        final manualDriveId = drive.addManualFile(
          categoryFolderName: 'Pacientes',
          entityFolderName: 'Camila Reyes',
          fileName: 'radiografia_manual.pdf',
          bytes: Uint8List.fromList(<int>[99, 98, 97, 96]),
        );

        final discovered = await repoA.syncWithCloud();
        expect(discovered, 1);

        final listA = await repoA.watchAttachmentsForClient(clientA.id).first;
        expect(
          listA.map((a) => a.fileName),
          containsAll(<String>['historia.pdf', 'radiografia_manual.pdf']),
        );
        final manualA = listA.firstWhere(
          (a) => a.fileName == 'radiografia_manual.pdf',
        );
        expect(manualA.driveFileId, manualDriveId);

        // Second device receives it via Firestore + downloads bytes on demand.
        await repoB.syncWithCloud();
        final clientsB = await repoB.watchClients().first;
        final listB = await repoB
            .watchAttachmentsForClient(clientsB.single.id)
            .first;
        final manualB = listB.firstWhere(
          (a) => a.fileName == 'radiografia_manual.pdf',
        );
        final localCopy = await repoB.ensureLocalAttachmentFile(manualB);
        expect(await localCopy.readAsBytes(), <int>[99, 98, 97, 96]);

        // Simulate user deleting the manually-uploaded attachment while a copy
        // could still be reported by Drive: tombstone prevents resurrection.
        await repoA.deleteAttachment(manualA);
        final tombstone = firestore._attachments[manualA.syncId];
        expect(tombstone?.deleted, isTrue);
        expect(tombstone?.driveFileId, manualDriveId);

        final rediscovered = await repoA.syncWithCloud();
        expect(rediscovered, 0);
        final afterDeleteA = await repoA
            .watchAttachmentsForClient(clientA.id)
            .first;
        expect(
          afterDeleteA.any((a) => a.driveFileId == manualDriveId),
          isFalse,
        );
      } finally {
        await dbA.close();
        await dbB.close();
        if (await tempDirA.exists()) await tempDirA.delete(recursive: true);
        if (await tempDirB.exists()) await tempDirB.delete(recursive: true);
        if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
      }
    });

    test('mergeDuplicateClients moves appointments, files, notes, and googleContactId cleanly and relinks deleted IDs', () async {
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      final firestore = _InMemoryClientsFirestore();
      final drive = _InMemoryGoogleDriveDatasource();
      final tempDirA = await Directory.systemTemp.createTemp('nudge_mrg_a_');
      final tempDirB = await Directory.systemTemp.createTemp('nudge_mrg_b_');
      final sourceDir = await Directory.systemTemp.createTemp('nudge_mrg_s_');

      try {
        final localA = LocalAppointmentsDatasource(dbA);
        final repoA = ClientsRepository(
          dbA,
          localAppointmentsDatasource: localA,
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_merge',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirA,
        );
        final repoB = ClientsRepository(
          dbB,
          localAppointmentsDatasource: LocalAppointmentsDatasource(dbB),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_merge',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirB,
        );

        final keepClient = await repoA.createOrUpdateClient(
          name: 'María Pérez',
          rawPhone: '461 111 2233',
          phoneE164: '524611112233',
        );
        await repoA.updateGeneralNotes(keepClient.id, 'Primera nota');

        // Create duplicate row manually in DB to test merging duplicate records.
        final dupId = await dbA
            .into(dbA.clients)
            .insert(
              ClientsCompanion.insert(
                syncId: 'dup_sync_1',
                googleContactId: const Value('gcontact_maria_new'),
                name: 'Maria Perez',
                rawPhone: '+52 1 461 111 2233',
                phoneE164: '5214611112233',
                generalNotes: const Value('Segunda nota'),
                lastModified: DateTime.now().toUtc(),
              ),
            );
        final dupClient = (await repoA.watchClientById(dupId).first)!;

        // Attach a file and an appointment to the duplicate client.
        final file = File('${sourceDir.path}/analisis.pdf');
        await file.writeAsBytes(Uint8List.fromList(<int>[7, 8, 9]));
        await repoA.addAttachment(
          client: dupClient,
          sourceFile: file,
          originalFileName: 'analisis.pdf',
          mimeType: 'application/pdf',
        );
        await dbA
            .into(dbA.appointments)
            .insert(
              AppointmentsCompanion.insert(
                syncId: 'appt_dup_1',
                clientId: dupId,
                title: 'Seguimiento',
                startTime: DateTime(2026, 12, 10, 11, 0).toUtc(),
                endTime: DateTime(2026, 12, 10, 11, 30).toUtc(),
                lastModified: DateTime.now().toUtc(),
              ),
            );

        final merged = await repoA.mergeDuplicateClients(
          keepClientId: keepClient.id,
          duplicateClientIds: <int>[dupId],
        );
        expect(merged, isNotNull);
        expect(merged!.googleContactId, 'gcontact_maria_new');
        expect(merged.generalNotes, 'Primera nota\n\nSegunda nota');
        expect(merged.appointmentCount, 1);
        expect(merged.attachmentCount, 1);

        final remainingClients = await repoA.watchClients().first;
        expect(remainingClients, hasLength(1));
        expect(firestore._clients['dup_sync_1']?.deleted, isTrue);

        // Second device receives merged client and moved attachment cleanly.
        await repoB.syncWithCloud();
        final clientsB = await repoB.watchClients().first;
        expect(clientsB, hasLength(1));
        expect(clientsB.single.googleContactId, 'gcontact_maria_new');
        expect(clientsB.single.attachmentCount, 1);

        // Simulate cleaning duplicate Google contact ID in device Contacts.
        await repoA.relinkGoogleContactId(
          deletedContactId: 'gcontact_maria_new',
          keptContactId: 'gcontact_maria_kept',
        );
        final relinked = (await repoA.watchClientById(keepClient.id).first)!;
        expect(relinked.googleContactId, 'gcontact_maria_kept');
      } finally {
        await dbA.close();
        await dbB.close();
        if (await tempDirA.exists()) await tempDirA.delete(recursive: true);
        if (await tempDirB.exists()) await tempDirB.delete(recursive: true);
        if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
      }
    });

    test('prevents duplicate Drive uploads across concurrent addAttachment + syncWithCloud and Firestore retries', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final firestore = _InMemoryClientsFirestore();
      final drive = _InMemoryGoogleDriveDatasource();
      final tempDir = await Directory.systemTemp.createTemp('nudge_dup_drv_');
      final sourceDir = await Directory.systemTemp.createTemp('nudge_dup_src_');

      try {
        final repo = ClientsRepository(
          db,
          localAppointmentsDatasource: LocalAppointmentsDatasource(db),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_dup',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDir,
          clientsFolderNameProvider: () async => 'Pacientes',
        );
        final client = await repo.createOrUpdateClient(
          name: 'Valeria Gómez',
          rawPhone: '461 555 1212',
          phoneE164: '524615551212',
        );

        final src1 = File('${sourceDir.path}/estudio1.pdf');
        await src1.writeAsBytes(Uint8List.fromList(<int>[1, 2, 3, 4]));

        // 1. Hold Drive upload in-flight while concurrent syncWithCloud runs.
        final gate = Completer<void>();
        drive.pendingUploadCompleter = gate;

        final addFuture = repo.addAttachment(
          client: client,
          sourceFile: src1,
          originalFileName: 'estudio1.pdf',
          mimeType: 'application/pdf',
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final syncFuture = repo.syncWithCloud();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        gate.complete();
        drive.pendingUploadCompleter = null;
        final added = await addFuture;
        await syncFuture;

        expect(added.warning, isNull);
        expect(drive.uploadCalls, 1);
        final rowsAfterConcurrent = await repo
            .watchAttachmentsForClient(client.id)
            .first;
        expect(rowsAfterConcurrent, hasLength(1));

        // 2. Fail Firestore once after Drive upload succeeds; next syncWithCloud must NOT re-upload.
        final src2 = File('${sourceDir.path}/estudio2.pdf');
        await src2.writeAsBytes(Uint8List.fromList(<int>[5, 6, 7, 8]));
        firestore.failNextAttachmentUpsert = true;
        final partial = await repo.addAttachment(
          client: client,
          sourceFile: src2,
          originalFileName: 'estudio2.pdf',
          mimeType: 'application/pdf',
        );
        expect(partial.warning, isNotNull);
        expect(drive.uploadCalls, 2);

        await repo.syncWithCloud();
        expect(drive.uploadCalls, 2);

        final allRows = await repo.watchAttachmentsForClient(client.id).first;
        expect(allRows, hasLength(2));
        expect(allRows.every((a) => a.isSyncedToDrive), isTrue);
        final folderId = await drive.ensureEntityFolder(
          DriveFolderDescriptor(
            category: DriveEntityCategory.clients,
            categoryFolderName: 'Pacientes',
            entitySyncId: client.syncId,
            entityName: client.name,
          ),
        );
        final filesInDrive = await drive.listFilesInFolder(folderId);
        expect(filesInDrive, hasLength(2));
      } finally {
        await db.close();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
        if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
      }
    });

    test('removes local & cloud attachments when deleted from Drive (single file, empty folder, and deleted subfolder) while preserving unknown/legacy files', () async {
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      final firestore = _InMemoryClientsFirestore();
      final drive = _InMemoryGoogleDriveDatasource();
      final tempDirA = await Directory.systemTemp.createTemp('nudge_del_a_');
      final tempDirB = await Directory.systemTemp.createTemp('nudge_del_b_');
      final sourceDir = await Directory.systemTemp.createTemp('nudge_del_s_');

      try {
        final repoA = ClientsRepository(
          dbA,
          localAppointmentsDatasource: LocalAppointmentsDatasource(dbA),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_del',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirA,
          clientsFolderNameProvider: () async => 'Pacientes',
        );
        final repoB = ClientsRepository(
          dbB,
          localAppointmentsDatasource: LocalAppointmentsDatasource(dbB),
          firestoreDatasource: firestore,
          driveDatasource: drive,
          currentUserId: () => 'uid_del',
          isOnline: () async => true,
          attachmentsDirectoryProvider: () async => tempDirB,
          clientsFolderNameProvider: () async => 'Pacientes',
        );

        final client = await repoA.createOrUpdateClient(
          name: 'Héctor Navarro',
          rawPhone: '461 888 7766',
          phoneE164: '524618887766',
        );

        final src1 = File('${sourceDir.path}/uno.pdf');
        final src2 = File('${sourceDir.path}/dos.pdf');
        await src1.writeAsBytes(Uint8List.fromList(<int>[1, 2]));
        await src2.writeAsBytes(Uint8List.fromList(<int>[3, 4]));
        final a1 = (await repoA.addAttachment(
          client: client,
          sourceFile: src1,
          originalFileName: 'uno.pdf',
          mimeType: 'application/pdf',
        )).attachment;
        final a2 = (await repoA.addAttachment(
          client: client,
          sourceFile: src2,
          originalFileName: 'dos.pdf',
          mimeType: 'application/pdf',
        )).attachment;
        await repoB.syncWithCloud();

        // 1. Delete `uno.pdf` externally from Drive.
        await drive.deleteFile(a1.driveFileId!);

        // If verification is inconclusive (null), file must NOT be deleted.
        drive.forceNullExistence = true;
        final skippedChanges = await repoA.syncDriveForClient(client);
        expect(skippedChanges, 0);
        expect(
          (await repoA.watchAttachmentsForClient(client.id).first),
          hasLength(2),
        );

        // Once verification confirms 404/trashed, delete locally & tombstone in Firestore.
        drive.forceNullExistence = false;
        final singleDeleteChanges = await repoA.syncDriveForClient(client);
        expect(singleDeleteChanges, 1);
        expect(File(a1.localPath!).existsSync(), isFalse);
        expect(
          (await repoA.watchAttachmentsForClient(client.id).first).map(
            (a) => a.syncId,
          ),
          <String>[a2.syncId],
        );

        // Second device reflects deletion on sync.
        await repoB.syncWithCloud();
        final clientB = (await repoB.watchClients().first).single;
        expect(
          (await repoB.watchAttachmentsForClient(clientB.id).first).map(
            (a) => a.syncId,
          ),
          <String>[a2.syncId],
        );

        // 2. Delete the LAST file in Drive (folder becomes empty) -> reflected!
        await drive.deleteFile(a2.driveFileId!);
        final lastDeleteChanges = await repoA.syncDriveForClient(client);
        expect(lastDeleteChanges, 1);
        expect(await repoA.watchAttachmentsForClient(client.id).first, isEmpty);

        // 3. Delete an entire subfolder in Drive -> still reconciles, while a legacy
        // file stored directly outside the subfolder (still existing in Drive) is preserved.
        final client2 = await repoA.createOrUpdateClient(
          name: 'Lucía Díaz',
          rawPhone: '461 333 9988',
          phoneE164: '524613339988',
        );
        final src3 = File('${sourceDir.path}/tres.pdf');
        await src3.writeAsBytes(Uint8List.fromList(<int>[9, 8]));
        final a3 = (await repoA.addAttachment(
          client: client2,
          sourceFile: src3,
          originalFileName: 'tres.pdf',
          mimeType: 'application/pdf',
        )).attachment;

        final legacyDriveId = drive.addRootLegacyFile(
          fileName: 'legacy.pdf',
          bytes: Uint8List.fromList(<int>[4, 5]),
        );
        await dbA
            .into(dbA.clientAttachments)
            .insert(
              ClientAttachmentsCompanion.insert(
                syncId: 'legacy-att-1',
                clientId: client2.id,
                fileName: 'legacy.pdf',
                mimeType: 'application/pdf',
                driveFileId: Value(legacyDriveId),
                createdAt: DateTime.now().toUtc(),
                lastModified: DateTime.now().toUtc(),
              ),
            );

        drive.deleteSubfolderFromDrive('Pacientes', 'Lucía Díaz');
        final folderDeleteChanges = await repoA.syncWithCloud();
        expect(folderDeleteChanges, 1);

        final remainingC2 = await repoA
            .watchAttachmentsForClient(client2.id)
            .first;
        expect(remainingC2.any((a) => a.syncId == a3.syncId), isFalse);
        expect(remainingC2.map((a) => a.driveFileId), contains(legacyDriveId));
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
