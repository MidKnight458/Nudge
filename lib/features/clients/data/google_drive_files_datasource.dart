import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:nudge/features/auth/domain/auth_repository.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';

/// Exception thrown when Google Drive API access is not authorized or enabled.
class DriveSyncUnavailableException implements Exception {
  const DriveSyncUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Top-level Drive subfolder category under `Nudge/`.
enum DriveEntityCategory { clients, workers }

/// Target subfolder descriptor under `Nudge/<Category>/<EntityName>/`.
class DriveFolderDescriptor {
  const DriveFolderDescriptor({
    required this.category,
    required this.categoryFolderName,
    required this.entitySyncId,
    required this.entityName,
  });

  final DriveEntityCategory category;
  final String categoryFolderName;
  final String entitySyncId;
  final String entityName;
}

/// Metadata for a child entity subfolder listed from Google Drive.
class DriveRemoteSubfolder {
  const DriveRemoteSubfolder({
    required this.id,
    required this.name,
    this.entitySyncId,
  });

  final String id;
  final String name;
  final String? entitySyncId;
}

/// Metadata for a remote file discovered inside a Google Drive subfolder.
class DriveRemoteFile {
  const DriveRemoteFile({
    required this.id,
    required this.name,
    required this.mimeType,
    this.sizeBytes = 0,
    this.createdAt,
    this.modifiedAt,
    this.attachmentSyncId,
  });

  final String id;
  final String name;
  final String mimeType;
  final int sizeBytes;
  final DateTime? createdAt;
  final DateTime? modifiedAt;
  final String? attachmentSyncId;
}

/// Manages attachments inside organized subfolders under `Nudge/` in Google
/// Drive, supporting both app uploads and discovery of manually added files.
abstract interface class GoogleDriveFilesDatasource {
  void clearFolderCache();

  Future<String> ensureRootFolder({bool requestScopeIfNeeded = false});

  Future<String> ensureEntityFolder(
    DriveFolderDescriptor folder, {
    bool requestScopeIfNeeded = false,
  });

  Future<List<DriveRemoteSubfolder>> listCategorySubfolders({
    required DriveEntityCategory category,
    required String categoryFolderName,
    bool requestScopeIfNeeded = false,
  });

  Future<List<DriveRemoteFile>> listFilesInFolder(
    String folderId, {
    bool requestScopeIfNeeded = false,
  });

  Future<String> uploadFile({
    required File file,
    required String fileName,
    required String mimeType,
    DriveFolderDescriptor? folder,
    String? attachmentSyncId,
    bool requestScopeIfNeeded = false,
  });

  /// Returns `true` if [driveFileId] exists and is not trashed in Google Drive,
  /// `false` if it was deleted (404/410) or moved to trash (`trashed == true`),
  /// or `null` if status could not be verified (no auth handle / transient error).
  Future<bool?> fileExistsAndNotTrashed(
    String driveFileId, {
    bool requestScopeIfNeeded = false,
  });

  Future<File> downloadFile({
    required String driveFileId,
    required File destination,
    String? mimeType,
    bool requestScopeIfNeeded = true,
  });

  Future<void> deleteFile(String driveFileId);
}

class GoogleDriveFilesDatasourceImpl implements GoogleDriveFilesDatasource {
  GoogleDriveFilesDatasourceImpl(this._authRepository);

  static const String _folderMimeType = 'application/vnd.google-apps.folder';
  static const String _shortcutMimeType =
      'application/vnd.google-apps.shortcut';
  static const String _googleDocMimeType =
      'application/vnd.google-apps.document';
  static const String _googleSheetMimeType =
      'application/vnd.google-apps.spreadsheet';
  static const String _googleSlidesMimeType =
      'application/vnd.google-apps.presentation';

  static const Set<String> _clientFolderAliases = <String>{
    'clientes',
    'pacientes',
    'clients',
    'patients',
    'alumnos',
    'estudiantes',
    'socios',
    'members',
    'guests',
  };

  static const Set<String> _workerFolderAliases = <String>{
    'agentes',
    'workers',
  };

  final AuthRepository _authRepository;

  String? _cachedOwnerUid;
  String? _cachedRootFolderId;
  final Map<DriveEntityCategory, String> _cachedCategoryFolderIds =
      <DriveEntityCategory, String>{};
  final Map<String, String> _cachedEntityFolderIds = <String, String>{};
  final Map<String, Future<String>> _pendingFolderOps =
      <String, Future<String>>{};

  static String escapeDriveQueryValue(String value) {
    return value.replaceAll('\\', '\\\\').replaceAll("'", "\\'");
  }

  static String sanitizeFolderName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\x00-\x1f/\\:*?"<>|]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      return 'Sin nombre';
    }
    return cleaned.length > 80 ? cleaned.substring(0, 80).trim() : cleaned;
  }

  static bool isExportableGoogleDocMime(String mimeType) {
    final clean = mimeType.trim().toLowerCase();
    return clean == _googleDocMimeType ||
        clean == _googleSheetMimeType ||
        clean == _googleSlidesMimeType;
  }

  void _syncCacheOwner() {
    final currentUid = _authRepository.currentUser?.id;
    if (_cachedOwnerUid != currentUid) {
      clearFolderCache();
      _cachedOwnerUid = currentUid;
    }
  }

  @override
  void clearFolderCache() {
    _cachedRootFolderId = null;
    _cachedCategoryFolderIds.clear();
    _cachedEntityFolderIds.clear();
    _pendingFolderOps.clear();
  }

  Future<T> _runOnce<T>(String key, Future<T> Function() action) {
    final existing = _pendingFolderOps[key];
    if (existing != null && T == String) {
      return existing as Future<T>;
    }
    final future = action();
    if (T == String) {
      _pendingFolderOps[key] = future as Future<String>;
      future.whenComplete(() {
        if (identical(_pendingFolderOps[key], future)) {
          _pendingFolderOps.remove(key);
        }
      });
    }
    return future;
  }

  Future<String?> _findRootFolderId(drive.DriveApi api) async {
    _syncCacheOwner();
    if (_cachedRootFolderId != null) {
      return _cachedRootFolderId;
    }

    final escapedName = escapeDriveQueryValue(AppConstants.driveFolderName);
    final byProperty = await api.files.list(
      q:
          "mimeType = '$_folderMimeType' and trashed = false "
          "and appProperties has { key='nudgeFolderRole' and value='root' }",
      spaces: 'drive',
      $fields: 'files(id, name, appProperties)',
      pageSize: 1,
    );
    final tagged = byProperty.files?.firstOrNull;
    if (tagged?.id != null && tagged!.id!.isNotEmpty) {
      _cachedRootFolderId = tagged.id!;
      return tagged.id!;
    }

    final inMyDrive = await api.files.list(
      q:
          "name = '$escapedName' and 'root' in parents "
          "and mimeType = '$_folderMimeType' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name, appProperties)',
      pageSize: 1,
    );
    var existing = inMyDrive.files?.firstOrNull;
    existing ??= (await api.files.list(
      q:
          "name = '$escapedName' and mimeType = '$_folderMimeType' "
          'and trashed = false',
      spaces: 'drive',
      $fields: 'files(id, name, appProperties)',
      pageSize: 1,
    )).files?.firstOrNull;

    if (existing?.id != null && existing!.id!.isNotEmpty) {
      _cachedRootFolderId = existing.id!;
      await _bestEffortTagFolder(api, existing.id!, const <String, String>{
        'nudgeFolderRole': 'root',
      });
      return existing.id!;
    }
    return null;
  }

  Future<String> _ensureRootFolderId(drive.DriveApi api) async {
    _syncCacheOwner();
    if (_cachedRootFolderId != null) {
      return _cachedRootFolderId!;
    }
    return _runOnce<String>('root', () async {
      final found = await _findRootFolderId(api);
      if (found != null) {
        return found;
      }

      final created = await api.files.create(
        drive.File(
          name: AppConstants.driveFolderName,
          mimeType: _folderMimeType,
          appProperties: const <String, String>{'nudgeFolderRole': 'root'},
        ),
        $fields: 'id',
      );
      final id = created.id;
      if (id == null || id.isEmpty) {
        throw DriveSyncUnavailableException(
          AppLocalizations.current.driveFolderCreateError,
        );
      }
      _cachedRootFolderId = id;
      return id;
    });
  }

  bool _matchesCategoryFolderName({
    required String candidateName,
    required DriveEntityCategory category,
    required String configuredName,
  }) {
    final normCandidate = TextNormalizer.normalizeForSearch(candidateName);
    if (normCandidate.isEmpty) {
      return false;
    }
    final normConfigured = TextNormalizer.normalizeForSearch(configuredName);
    if (normConfigured.isNotEmpty && normCandidate == normConfigured) {
      return true;
    }
    return switch (category) {
      DriveEntityCategory.clients => _clientFolderAliases.contains(
        normCandidate,
      ),
      DriveEntityCategory.workers => _workerFolderAliases.contains(
        normCandidate,
      ),
    };
  }

  Future<List<drive.File>> _listChildFolders(
    drive.DriveApi api,
    String parentFolderId,
  ) async {
    final escapedParent = escapeDriveQueryValue(parentFolderId);
    final folders = <drive.File>[];
    String? pageToken;
    do {
      final page = await api.files.list(
        q:
            "'$escapedParent' in parents and mimeType = '$_folderMimeType' "
            'and trashed = false',
        spaces: 'drive',
        $fields: 'nextPageToken, files(id, name, appProperties)',
        pageSize: 200,
        pageToken: pageToken,
      );
      if (page.files != null) {
        folders.addAll(page.files!);
      }
      pageToken = page.nextPageToken;
    } while (pageToken != null && pageToken.isNotEmpty);
    return folders;
  }

  Future<String?> _findCategoryFolderId(
    drive.DriveApi api, {
    required String rootFolderId,
    required DriveEntityCategory category,
    required String categoryFolderName,
  }) async {
    _syncCacheOwner();
    final cached = _cachedCategoryFolderIds[category];
    if (cached != null) {
      return cached;
    }

    final children = await _listChildFolders(api, rootFolderId);
    for (final child in children) {
      if (child.id == null || child.id!.isEmpty) {
        continue;
      }
      if (child.appProperties?['nudgeFolderRole'] == category.name) {
        _cachedCategoryFolderIds[category] = child.id!;
        return child.id!;
      }
    }

    for (final child in children) {
      if (child.id == null || child.id!.isEmpty) {
        continue;
      }
      final role = child.appProperties?['nudgeFolderRole'];
      if (role != null && role.isNotEmpty && role != category.name) {
        continue;
      }
      if (_matchesCategoryFolderName(
        candidateName: child.name ?? '',
        category: category,
        configuredName: categoryFolderName,
      )) {
        _cachedCategoryFolderIds[category] = child.id!;
        await _bestEffortTagFolder(api, child.id!, <String, String>{
          'nudgeFolderRole': category.name,
        });
        return child.id!;
      }
    }

    return null;
  }

  Future<String> _ensureCategoryFolderId(
    drive.DriveApi api, {
    required DriveEntityCategory category,
    required String categoryFolderName,
  }) async {
    _syncCacheOwner();
    final cached = _cachedCategoryFolderIds[category];
    if (cached != null) {
      return cached;
    }

    return _runOnce<String>('cat:${category.name}', () async {
      final rootId = await _ensureRootFolderId(api);
      final found = await _findCategoryFolderId(
        api,
        rootFolderId: rootId,
        category: category,
        categoryFolderName: categoryFolderName,
      );
      if (found != null) {
        return found;
      }

      final created = await api.files.create(
        drive.File(
          name: sanitizeFolderName(categoryFolderName),
          mimeType: _folderMimeType,
          parents: <String>[rootId],
          appProperties: <String, String>{'nudgeFolderRole': category.name},
        ),
        $fields: 'id',
      );
      final id = created.id;
      if (id == null || id.isEmpty) {
        throw DriveSyncUnavailableException(
          AppLocalizations.current.driveFolderCreateError,
        );
      }
      _cachedCategoryFolderIds[category] = id;
      return id;
    });
  }

  Future<String> _ensureEntityFolderId(
    drive.DriveApi api,
    DriveFolderDescriptor descriptor,
  ) async {
    _syncCacheOwner();
    final cacheKey = '${descriptor.category.name}|${descriptor.entitySyncId}';
    final cached = _cachedEntityFolderIds[cacheKey];
    if (cached != null) {
      return cached;
    }

    return _runOnce<String>('ent:$cacheKey', () async {
      final categoryFolderId = await _ensureCategoryFolderId(
        api,
        category: descriptor.category,
        categoryFolderName: descriptor.categoryFolderName,
      );

      final children = await _listChildFolders(api, categoryFolderId);
      final desiredName = sanitizeFolderName(descriptor.entityName);
      final desiredNorm = TextNormalizer.normalizeForSearch(desiredName);

      // 1. Exact stable entity tag match (`nudgeEntitySyncId`).
      for (final child in children) {
        if (child.id == null || child.id!.isEmpty) {
          continue;
        }
        if (child.appProperties?['nudgeEntitySyncId'] ==
            descriptor.entitySyncId) {
          if (desiredName.isNotEmpty &&
              sanitizeFolderName(child.name ?? '') != desiredName) {
            await _bestEffortRenameFolder(api, child.id!, desiredName);
          }
          _cachedEntityFolderIds[cacheKey] = child.id!;
          return child.id!;
        }
      }

      // 2. Match a manually created Drive folder by normalized name when untagged.
      final usedNormalizedNames = <String>{};
      for (final child in children) {
        final normName = TextNormalizer.normalizeForSearch(child.name ?? '');
        if (normName.isNotEmpty) {
          usedNormalizedNames.add(normName);
        }
        if (child.id == null || child.id!.isEmpty) {
          continue;
        }
        final existingSyncId = child.appProperties?['nudgeEntitySyncId'];
        if ((existingSyncId == null || existingSyncId.isEmpty) &&
            desiredNorm.isNotEmpty &&
            normName == desiredNorm) {
          await _bestEffortTagFolder(api, child.id!, <String, String>{
            'nudgeEntityType': descriptor.category.name,
            'nudgeEntitySyncId': descriptor.entitySyncId,
          });
          _cachedEntityFolderIds[cacheKey] = child.id!;
          return child.id!;
        }
      }

      // 3. Create subfolder, disambiguating name if another person already uses it.
      var folderName = desiredName;
      if (usedNormalizedNames.contains(desiredNorm)) {
        final rawSuffix = descriptor.entitySyncId
            .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
            .trim();
        final suffix = rawSuffix.length >= 4
            ? rawSuffix.substring(rawSuffix.length - 4)
            : (rawSuffix.isEmpty ? '2' : rawSuffix);
        folderName = sanitizeFolderName('$desiredName ($suffix)');
      }

      final created = await api.files.create(
        drive.File(
          name: folderName,
          mimeType: _folderMimeType,
          parents: <String>[categoryFolderId],
          appProperties: <String, String>{
            'nudgeEntityType': descriptor.category.name,
            'nudgeEntitySyncId': descriptor.entitySyncId,
          },
        ),
        $fields: 'id',
      );
      final id = created.id;
      if (id == null || id.isEmpty) {
        throw DriveSyncUnavailableException(
          AppLocalizations.current.driveFolderCreateError,
        );
      }
      _cachedEntityFolderIds[cacheKey] = id;
      return id;
    });
  }

  Future<void> _bestEffortTagFolder(
    drive.DriveApi api,
    String folderId,
    Map<String, String> properties,
  ) async {
    try {
      await api.files.update(
        drive.File(appProperties: properties),
        folderId,
        $fields: 'id',
      );
    } catch (_) {
      // Folder may belong to the user via `drive.readonly` rather than `drive.file`.
    }
  }

  Future<void> _bestEffortRenameFolder(
    drive.DriveApi api,
    String folderId,
    String newName,
  ) async {
    try {
      await api.files.update(
        drive.File(name: newName),
        folderId,
        $fields: 'id',
      );
    } catch (_) {
      // Non-fatal if user created folder manually outside `drive.file`.
    }
  }

  Never _mapApiError(
    drive.DetailedApiRequestError error, {
    required bool upload,
  }) {
    if (error.status == 403) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.driveApiDisabled403,
      );
    }
    if (error.status == 401) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.driveSessionExpired401,
      );
    }
    if (!upload && error.status == 404) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.driveFileNotFound404,
      );
    }
    throw DriveSyncUnavailableException(
      upload
          ? AppLocalizations.current.driveUploadHttpError(error.status)
          : AppLocalizations.current.driveDownloadHttpError(error.status),
    );
  }

  @override
  Future<String> ensureRootFolder({bool requestScopeIfNeeded = false}) async {
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (handle == null) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.drivePermissionUnavailable,
      );
    }
    try {
      return await _ensureRootFolderId(handle.api);
    } on drive.DetailedApiRequestError catch (error) {
      _mapApiError(error, upload: true);
    } finally {
      handle.close();
    }
  }

  @override
  Future<String> ensureEntityFolder(
    DriveFolderDescriptor folder, {
    bool requestScopeIfNeeded = false,
  }) async {
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (handle == null) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.drivePermissionUnavailable,
      );
    }
    try {
      return await _ensureEntityFolderId(handle.api, folder);
    } on drive.DetailedApiRequestError catch (error) {
      _mapApiError(error, upload: true);
    } finally {
      handle.close();
    }
  }

  @override
  Future<List<DriveRemoteSubfolder>> listCategorySubfolders({
    required DriveEntityCategory category,
    required String categoryFolderName,
    bool requestScopeIfNeeded = false,
  }) async {
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (handle == null) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.drivePermissionUnavailable,
      );
    }
    try {
      final rootId = await _findRootFolderId(handle.api);
      if (rootId == null) {
        return const <DriveRemoteSubfolder>[];
      }
      final categoryFolderId = await _findCategoryFolderId(
        handle.api,
        rootFolderId: rootId,
        category: category,
        categoryFolderName: categoryFolderName,
      );
      if (categoryFolderId == null) {
        return const <DriveRemoteSubfolder>[];
      }
      final children = await _listChildFolders(handle.api, categoryFolderId);
      return children
          .where((drive.File f) => f.id != null && f.id!.isNotEmpty)
          .map(
            (drive.File f) => DriveRemoteSubfolder(
              id: f.id!,
              name: (f.name ?? '').trim(),
              entitySyncId: f.appProperties?['nudgeEntitySyncId']?.trim(),
            ),
          )
          .toList(growable: false);
    } on drive.DetailedApiRequestError catch (error) {
      _mapApiError(error, upload: false);
    } finally {
      handle.close();
    }
  }

  @override
  Future<List<DriveRemoteFile>> listFilesInFolder(
    String folderId, {
    bool requestScopeIfNeeded = false,
  }) async {
    if (folderId.trim().isEmpty) {
      return const <DriveRemoteFile>[];
    }
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (handle == null) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.drivePermissionUnavailable,
      );
    }
    try {
      final escapedFolder = escapeDriveQueryValue(folderId);
      final files = <DriveRemoteFile>[];
      String? pageToken;
      do {
        final page = await handle.api.files.list(
          q:
              "'$escapedFolder' in parents "
              "and mimeType != '$_folderMimeType' "
              "and mimeType != '$_shortcutMimeType' "
              'and trashed = false',
          spaces: 'drive',
          $fields: 'nextPageToken, files(id, name, mimeType, size, createdTime, modifiedTime, appProperties)',
          pageSize: 200,
          pageToken: pageToken,
        );
        for (final f in page.files ?? const <drive.File>[]) {
          final id = f.id?.trim() ?? '';
          final name = f.name?.trim() ?? '';
          if (id.isEmpty || name.isEmpty) {
            continue;
          }
          files.add(
            DriveRemoteFile(
              id: id,
              name: name,
              mimeType: (f.mimeType?.trim().isNotEmpty == true)
                  ? f.mimeType!.trim()
                  : 'application/octet-stream',
              sizeBytes: int.tryParse(f.size ?? '') ?? 0,
              createdAt: f.createdTime,
              modifiedAt: f.modifiedTime,
              attachmentSyncId: f.appProperties?['nudgeAttachmentSyncId']
                  ?.trim(),
            ),
          );
        }
        pageToken = page.nextPageToken;
      } while (pageToken != null && pageToken.isNotEmpty);
      return List<DriveRemoteFile>.unmodifiable(files);
    } on drive.DetailedApiRequestError catch (error) {
      _mapApiError(error, upload: false);
    } finally {
      handle.close();
    }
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
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (handle == null) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.drivePermissionUnavailable,
      );
    }

    try {
      final folderId = folder != null
          ? await _ensureEntityFolderId(handle.api, folder)
          : await _ensureRootFolderId(handle.api);
      final cleanSyncId = attachmentSyncId?.trim();
      if (cleanSyncId != null && cleanSyncId.isNotEmpty) {
        final escapedFolder = escapeDriveQueryValue(folderId);
        final escapedSyncId = escapeDriveQueryValue(cleanSyncId);
        final existing = await handle.api.files.list(
          q:
              "'$escapedFolder' in parents and trashed = false "
              "and appProperties has { key='nudgeAttachmentSyncId' and value='$escapedSyncId' }",
          spaces: 'drive',
          $fields: 'files(id)',
          pageSize: 1,
        );
        final existingId = existing.files?.firstOrNull?.id?.trim();
        if (existingId != null && existingId.isNotEmpty) {
          return existingId;
        }
      }

      final length = await file.length();
      final media = drive.Media(file.openRead(), length);
      final metadata = drive.File(
        name: fileName,
        mimeType: mimeType,
        parents: <String>[folderId],
        appProperties: (cleanSyncId != null && cleanSyncId.isNotEmpty)
            ? <String, String>{'nudgeAttachmentSyncId': cleanSyncId}
            : null,
      );
      final created = await handle.api.files.create(
        metadata,
        uploadMedia: media,
        $fields: 'id',
      );
      final id = created.id;
      if (id == null || id.isEmpty) {
        throw DriveSyncUnavailableException(
          AppLocalizations.current.driveMissingFileIdError,
        );
      }
      return id;
    } on drive.DetailedApiRequestError catch (error) {
      _mapApiError(error, upload: true);
    } finally {
      handle.close();
    }
  }

  @override
  Future<bool?> fileExistsAndNotTrashed(
    String driveFileId, {
    bool requestScopeIfNeeded = false,
  }) async {
    final cleanId = driveFileId.trim();
    if (cleanId.isEmpty) {
      return false;
    }
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (handle == null) {
      return null;
    }
    try {
      final Object response = await handle.api.files.get(
        cleanId,
        $fields: 'id, trashed',
      );
      if (response is drive.File) {
        return response.trashed != true;
      }
      return null;
    } on drive.DetailedApiRequestError catch (error) {
      if (error.status == 404 || error.status == 410) {
        return false;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      handle.close();
    }
  }

  @override
  Future<File> downloadFile({
    required String driveFileId,
    required File destination,
    String? mimeType,
    bool requestScopeIfNeeded = true,
  }) async {
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: requestScopeIfNeeded,
    );
    if (handle == null) {
      throw DriveSyncUnavailableException(
        AppLocalizations.current.driveConnectToDownload,
      );
    }

    try {
      final dynamic response =
          mimeType != null && isExportableGoogleDocMime(mimeType)
          ? await handle.api.files.export(
              driveFileId,
              'application/pdf',
              downloadOptions: drive.DownloadOptions.fullMedia,
            )
          : await handle.api.files.get(
              driveFileId,
              downloadOptions: drive.DownloadOptions.fullMedia,
            );
      if (response is! drive.Media) {
        throw DriveSyncUnavailableException(
          AppLocalizations.current.driveMissingContentError,
        );
      }
      await destination.parent.create(recursive: true);
      final sink = destination.openWrite();
      try {
        await sink.addStream(response.stream);
      } finally {
        await sink.flush();
        await sink.close();
      }
      return destination;
    } on drive.DetailedApiRequestError catch (error) {
      _mapApiError(error, upload: false);
    } finally {
      handle.close();
    }
  }

  @override
  Future<void> deleteFile(String driveFileId) async {
    if (driveFileId.isEmpty) {
      return;
    }
    final handle = await _authRepository.openDriveClient(
      requestScopeIfNeeded: false,
    );
    if (handle == null) {
      return;
    }

    try {
      await handle.api.files.delete(driveFileId);
    } on drive.DetailedApiRequestError catch (error) {
      if (error.status != 403 && error.status != 404 && error.status != 410) {
        rethrow;
      }
    } finally {
      handle.close();
    }
  }
}

final googleDriveFilesDatasourceProvider = Provider<GoogleDriveFilesDatasource>(
  (Ref ref) {
    return GoogleDriveFilesDatasourceImpl(ref.watch(authRepositoryProvider));
  },
);
