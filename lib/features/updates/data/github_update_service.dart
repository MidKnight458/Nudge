import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/network/connectivity_service.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Checks, securely downloads, and launches APK updates from Nudge's GitHub
/// Releases without adding third-party HTTP dependencies.
class GitHubUpdateService {
  GitHubUpdateService({
    HttpClient Function()? httpClientFactory,
    Future<Directory> Function()? tempDirectoryProvider,
    Future<bool> Function()? isOnline,
    Future<String?> Function()? installedVersionReader,
    Future<bool> Function()? canRequestPackageInstallsReader,
    Future<void> Function()? openInstallUnknownAppsSettingsLauncher,
    Future<ApkInstallLaunchResult> Function(File file)? apkInstallerLauncher,
    bool? isAndroidOverride,
    Uri? latestReleaseApiUrl,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new,
       _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory,
       _onlineCheck = isOnline,
       _readInstalledVersion = installedVersionReader,
       _readCanInstallPackages = canRequestPackageInstallsReader,
       _openInstallSettingsLauncher = openInstallUnknownAppsSettingsLauncher,
       _launchApkInstaller = apkInstallerLauncher,
       _androidOverride = isAndroidOverride,
       _latestReleaseApiUrl =
           latestReleaseApiUrl ??
           Uri.parse(AppConstants.githubLatestReleaseApiUrl);

  static const MethodChannel _channel = MethodChannel(
    'com.midknight.nudge/app_update',
  );
  static const int _maxRedirects = 5;
  static const int _maxApkBytes = 250 * 1024 * 1024;
  static const String _apkMimeType = 'application/vnd.android.package-archive';
  static const String _metaFileName = 'update_meta.json';
  static const Duration maxCachedApkAge = Duration(days: 7);

  final HttpClient Function() _httpClientFactory;
  final Future<Directory> Function() _tempDirectoryProvider;
  final Future<bool> Function()? _onlineCheck;
  final Future<String?> Function()? _readInstalledVersion;
  final Future<bool> Function()? _readCanInstallPackages;
  final Future<void> Function()? _openInstallSettingsLauncher;
  final Future<ApkInstallLaunchResult> Function(File file)? _launchApkInstaller;
  final bool? _androidOverride;
  final Uri _latestReleaseApiUrl;

  bool get isAndroidSupported =>
      _androidOverride ?? (!kIsWeb && Platform.isAndroid);

  /// Strict HTTPS allowlist covering GitHub API, Release pages, and official
  /// release asset CDNs (`githubusercontent.com`).
  static bool isTrustedGitHubUrl(Uri uri) {
    if (uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
      return false;
    }
    final host = uri.host.toLowerCase();
    if (host.isEmpty) {
      return false;
    }
    return host == 'github.com' ||
        host == 'api.github.com' ||
        host.endsWith('.githubusercontent.com');
  }

  /// Parses GitHub's `/releases/latest` JSON payload into [AppUpdateInfo] when
  /// a non-draft, non-prerelease release contains a trusted `.apk` asset.
  static AppUpdateInfo? parseLatestReleaseJson(Map<String, dynamic> json) {
    if (json['draft'] == true || json['prerelease'] == true) {
      return null;
    }
    final tagName = (json['tag_name'] as String?)?.trim() ?? '';
    final version = AppVersion.tryParse(tagName);
    if (version == null) {
      return null;
    }

    final rawHtmlUrl = (json['html_url'] as String?)?.trim() ?? '';
    final parsedHtmlUrl = Uri.tryParse(rawHtmlUrl);
    final htmlUrl = (parsedHtmlUrl != null && isTrustedGitHubUrl(parsedHtmlUrl))
        ? parsedHtmlUrl
        : Uri.https(
            'github.com',
            '/${AppConstants.githubRepoOwner}/${AppConstants.githubRepoName}/releases/tag/$tagName',
          );

    final rawAssets = json['assets'];
    if (rawAssets is! List<dynamic>) {
      return null;
    }

    Map<String, dynamic>? selectedApkAsset;
    Uri? apkUri;
    for (final rawAsset in rawAssets) {
      if (rawAsset is! Map<dynamic, dynamic>) {
        continue;
      }
      final asset = Map<String, dynamic>.from(rawAsset);
      final name = (asset['name'] as String?)?.trim() ?? '';
      if (!name.toLowerCase().endsWith('.apk')) {
        continue;
      }
      final downloadStr =
          (asset['browser_download_url'] as String?)?.trim() ?? '';
      final parsedDownload = Uri.tryParse(downloadStr);
      if (parsedDownload != null && isTrustedGitHubUrl(parsedDownload)) {
        selectedApkAsset = asset;
        apkUri = parsedDownload;
        break;
      }
    }

    if (selectedApkAsset == null || apkUri == null) {
      return null;
    }

    final sizeBytes = (selectedApkAsset['size'] as num?)?.toInt() ?? 0;
    final apkFileName = (selectedApkAsset['name'] as String).trim();
    final releaseNotes = (json['body'] as String?)?.trim() ?? '';
    final rawPublished = (json['published_at'] as String?)?.trim();
    final publishedAt = (rawPublished != null && rawPublished.isNotEmpty)
        ? DateTime.tryParse(rawPublished)?.toLocal()
        : null;

    return AppUpdateInfo(
      tagName: tagName,
      version: version,
      releaseNotes: releaseNotes,
      apkDownloadUrl: apkUri,
      apkFileName: apkFileName,
      apkSizeBytes: sizeBytes,
      htmlUrl: htmlUrl,
      publishedAt: publishedAt,
    );
  }

  Future<AppVersion> getInstalledVersion() async {
    final fallback = AppVersion.tryParse(AppConstants.fallbackAppVersion)!;
    final customReader = _readInstalledVersion;
    if (customReader != null) {
      final raw = await customReader();
      return AppVersion.tryParse(raw) ?? fallback;
    }
    if (!isAndroidSupported) {
      return fallback;
    }
    try {
      final raw = await _channel.invokeMethod<String>('getInstalledVersion');
      return AppVersion.tryParse(raw) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  Future<({AppVersion installed, AppUpdateInfo? available})> checkForUpdate({
    bool skipConnectivityCheck = false,
  }) async {
    final installed = await getInstalledVersion();
    if (!skipConnectivityCheck &&
        _onlineCheck != null &&
        !await _onlineCheck()) {
      throw const SocketException('Offline');
    }

    final client = _httpClientFactory();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final response = await _getFollowingTrustedRedirects(
        client,
        _latestReleaseApiUrl,
        accept: 'application/vnd.github+json',
        userAgent: 'Nudge-App/${installed.rawNumeric}',
        enforceGitHubAllowlist:
            _latestReleaseApiUrl.toString() ==
            AppConstants.githubLatestReleaseApiUrl,
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'GitHub API returned HTTP ${response.statusCode}',
          uri: _latestReleaseApiUrl,
        );
      }

      final rawBody = await utf8.decodeStream(response);
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<dynamic, dynamic>) {
        return (installed: installed, available: null);
      }
      final parsed = parseLatestReleaseJson(Map<String, dynamic>.from(decoded));
      if (parsed == null || !parsed.version.isNewerThan(installed)) {
        return (installed: installed, available: null);
      }
      return (installed: installed, available: parsed);
    } finally {
      client.close(force: true);
    }
  }

  Future<Directory> _getUpdatesDirectory() async {
    final tempDir = await _tempDirectoryProvider();
    return Directory(p.join(tempDir.path, 'nudge_updates'));
  }

  /// Removes stale, corrupted, partial, or already-installed update files
  /// inside the updates cache directory.
  Future<UpdateCacheCleanupResult> cleanupStaleApks({
    required AppVersion installedVersion,
    AppUpdateInfo? keepUpdate,
    bool deleteAll = false,
    DateTime? now,
  }) async {
    final updatesDir = await _getUpdatesDirectory();
    if (!await updatesDir.exists()) {
      return const UpdateCacheCleanupResult(deletedFiles: 0, freedBytes: 0);
    }

    final currentTime = (now ?? DateTime.now()).toUtc();
    var deletedFiles = 0;
    var freedBytes = 0;

    Future<void> deleteEntity(FileSystemEntity entity) async {
      if (entity is File) {
        try {
          freedBytes += await entity.length();
        } catch (_) {}
        try {
          await entity.delete();
          deletedFiles++;
        } catch (_) {}
      } else if (entity is Directory) {
        try {
          await for (final child in entity.list(recursive: true)) {
            if (child is File) {
              try {
                freedBytes += await child.length();
              } catch (_) {}
              deletedFiles++;
            }
          }
          await entity.delete(recursive: true);
        } catch (_) {}
      } else {
        try {
          await entity.delete();
          deletedFiles++;
        } catch (_) {}
      }
    }

    Future<void> deleteDirectoryIfEmpty() async {
      try {
        if (await updatesDir.exists() && await updatesDir.list().isEmpty) {
          await updatesDir.delete();
        }
      } catch (_) {}
    }

    if (deleteAll) {
      await for (final entity in updatesDir.list()) {
        await deleteEntity(entity);
      }
      await deleteDirectoryIfEmpty();
      return UpdateCacheCleanupResult(
        deletedFiles: deletedFiles,
        freedBytes: freedBytes,
      );
    }

    final metaFile = File(p.join(updatesDir.path, _metaFileName));
    File? preservedFile;

    Map<String, dynamic>? readMeta() {
      if (!metaFile.existsSync()) {
        return null;
      }
      try {
        final decoded = jsonDecode(metaFile.readAsStringSync());
        if (decoded is Map<dynamic, dynamic>) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
      return null;
    }

    if (keepUpdate != null) {
      if (keepUpdate.version.isNewerThan(installedVersion)) {
        final safeName = _sanitizeApkFileName(keepUpdate.apkFileName);
        final candidatePath = p.join(updatesDir.path, safeName);
        if (p.isWithin(updatesDir.path, candidatePath)) {
          final candidateFile = File(candidatePath);
          if (await candidateFile.exists()) {
            final actualLength = await candidateFile.length();
            final sizeMatches =
                actualLength > 0 &&
                (keepUpdate.apkSizeBytes <= 0 ||
                    actualLength == keepUpdate.apkSizeBytes);
            if (sizeMatches) {
              final meta = readMeta();
              if (meta != null) {
                if (meta['tagName'] == keepUpdate.tagName &&
                    meta['fileName'] == safeName) {
                  preservedFile = candidateFile;
                }
              } else if (keepUpdate.apkSizeBytes > 0) {
                await _writeUpdateMetadata(
                  metaFile: metaFile,
                  tagName: keepUpdate.tagName,
                  version: keepUpdate.version,
                  fileName: safeName,
                  sizeBytes: actualLength,
                  downloadedAtUtc: currentTime,
                );
                preservedFile = candidateFile;
              }
            }
          }
        }
      }
    } else {
      final meta = readMeta();
      if (meta != null) {
        final metaVersion = AppVersion.tryParse(meta['version'] as String?);
        final downloadedAt = DateTime.tryParse(
          (meta['downloadedAtUtc'] as String?) ?? '',
        )?.toUtc();
        final rawFileName = (meta['fileName'] as String?)?.trim() ?? '';
        final metaSizeBytes = (meta['sizeBytes'] as num?)?.toInt() ?? 0;

        if (metaVersion != null &&
            metaVersion.isNewerThan(installedVersion) &&
            downloadedAt != null &&
            currentTime.difference(downloadedAt) <= maxCachedApkAge &&
            rawFileName.isNotEmpty) {
          final safeName = _sanitizeApkFileName(rawFileName);
          final candidatePath = p.join(updatesDir.path, safeName);
          if (safeName == rawFileName &&
              p.isWithin(updatesDir.path, candidatePath)) {
            final candidateFile = File(candidatePath);
            if (await candidateFile.exists()) {
              final actualLength = await candidateFile.length();
              if (actualLength > 0 &&
                  (metaSizeBytes <= 0 || actualLength == metaSizeBytes)) {
                preservedFile = candidateFile;
              }
            }
          }
        }
      }
    }

    final entities = await updatesDir.list().toList();
    for (final entity in entities) {
      if (preservedFile != null &&
          (p.equals(entity.path, preservedFile.path) ||
              p.equals(entity.path, metaFile.path))) {
        continue;
      }
      await deleteEntity(entity);
    }

    if (preservedFile == null) {
      await deleteDirectoryIfEmpty();
    }

    return UpdateCacheCleanupResult(
      deletedFiles: deletedFiles,
      freedBytes: freedBytes,
      preservedApkFile: preservedFile,
    );
  }

  /// Cleans stale APKs and returns an already-verified cached APK matching [info],
  /// or `null` when a fresh download is required.
  Future<File?> findVerifiedCachedApk(
    AppUpdateInfo info, {
    required AppVersion installedVersion,
    DateTime? now,
  }) async {
    final cleanup = await cleanupStaleApks(
      installedVersion: installedVersion,
      keepUpdate: info,
      now: now,
    );
    return cleanup.preservedApkFile;
  }

  /// Returns total bytes currently used inside the updates cache directory.
  Future<int> getCachedUpdatesSizeBytes() async {
    final updatesDir = await _getUpdatesDirectory();
    if (!await updatesDir.exists()) {
      return 0;
    }
    var total = 0;
    await for (final entity in updatesDir.list(recursive: true)) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (_) {}
      }
    }
    return total;
  }

  /// Downloads [info.apkDownloadUrl] into a temporary updates directory using an
  /// atomic `.part` file and verifies expected byte length when provided.
  Future<File> downloadApk(
    AppUpdateInfo info, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
    bool enforceGitHubAllowlist = true,
    UpdateDownloadCancelToken? cancelToken,
  }) async {
    if (enforceGitHubAllowlist && !isTrustedGitHubUrl(info.apkDownloadUrl)) {
      throw ArgumentError('Untrusted APK download host.');
    }
    if (cancelToken?.isCancelled ?? false) {
      throw const UpdateDownloadCancelledException();
    }

    final updatesDir = await _getUpdatesDirectory();
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    } else {
      final existing = await updatesDir.list().toList();
      for (final entity in existing) {
        try {
          await entity.delete(recursive: true);
        } catch (_) {}
      }
    }

    final safeName = _sanitizeApkFileName(info.apkFileName);
    final finalPath = p.join(updatesDir.path, safeName);
    if (!p.isWithin(updatesDir.path, finalPath)) {
      throw ArgumentError('Invalid APK destination path.');
    }
    final partFile = File('$finalPath.part');
    final finalFile = File(finalPath);
    final metaFile = File(p.join(updatesDir.path, _metaFileName));

    final installed = await getInstalledVersion();
    final client = _httpClientFactory();
    client.connectionTimeout = const Duration(seconds: 20);
    void onCancel() {
      client.close(force: true);
    }

    cancelToken?.addListener(onCancel);

    try {
      if (cancelToken?.isCancelled ?? false) {
        throw const UpdateDownloadCancelledException();
      }
      final response = await _getFollowingTrustedRedirects(
        client,
        info.apkDownloadUrl,
        accept: 'application/octet-stream',
        userAgent: 'Nudge-App/${installed.rawNumeric}',
        enforceGitHubAllowlist: enforceGitHubAllowlist,
      );
      if (cancelToken?.isCancelled ?? false) {
        throw const UpdateDownloadCancelledException();
      }
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'APK download failed with HTTP ${response.statusCode}',
          uri: info.apkDownloadUrl,
        );
      }

      final totalBytes = response.contentLength > 0
          ? response.contentLength
          : info.apkSizeBytes;
      if (totalBytes > _maxApkBytes) {
        throw const FormatException('APK exceeds safety size limit.');
      }

      final sink = partFile.openWrite();
      var received = 0;
      try {
        await for (final chunk in response) {
          if (cancelToken?.isCancelled ?? false) {
            throw const UpdateDownloadCancelledException();
          }
          received += chunk.length;
          if (received > _maxApkBytes) {
            throw const FormatException('APK stream exceeded safety limit.');
          }
          sink.add(chunk);
          onProgress?.call(received, totalBytes);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (cancelToken?.isCancelled ?? false) {
        throw const UpdateDownloadCancelledException();
      }

      if (received == 0 ||
          (info.apkSizeBytes > 0 && received != info.apkSizeBytes)) {
        throw HttpException(
          'Downloaded APK size mismatch ($received vs ${info.apkSizeBytes}).',
          uri: info.apkDownloadUrl,
        );
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      final renamed = await partFile.rename(finalPath);
      await _writeUpdateMetadata(
        metaFile: metaFile,
        tagName: info.tagName,
        version: info.version,
        fileName: safeName,
        sizeBytes: received,
        downloadedAtUtc: DateTime.now().toUtc(),
      );
      return renamed;
    } catch (_) {
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      if (!await finalFile.exists() && await metaFile.exists()) {
        try {
          await metaFile.delete();
        } catch (_) {}
      }
      if (cancelToken?.isCancelled ?? false) {
        throw const UpdateDownloadCancelledException();
      }
      rethrow;
    } finally {
      cancelToken?.removeListener(onCancel);
      client.close(force: true);
    }
  }

  Future<void> _writeUpdateMetadata({
    required File metaFile,
    required String tagName,
    required AppVersion version,
    required String fileName,
    required int sizeBytes,
    required DateTime downloadedAtUtc,
  }) async {
    final payload = jsonEncode(<String, Object>{
      'tagName': tagName,
      'version': version.rawNumeric,
      'fileName': fileName,
      'sizeBytes': sizeBytes,
      'downloadedAtUtc': downloadedAtUtc.toUtc().toIso8601String(),
    });
    final tmpFile = File('${metaFile.path}.tmp');
    await tmpFile.writeAsString(payload, flush: true);
    if (await metaFile.exists()) {
      await metaFile.delete();
    }
    await tmpFile.rename(metaFile.path);
  }

  Future<bool> canRequestPackageInstalls() async {
    final customReader = _readCanInstallPackages;
    if (customReader != null) {
      return customReader();
    }
    if (!isAndroidSupported) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('canRequestPackageInstalls') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openInstallUnknownAppsSettings() async {
    final customLauncher = _openInstallSettingsLauncher;
    if (customLauncher != null) {
      await customLauncher();
      return;
    }
    if (!isAndroidSupported) {
      return;
    }
    await _channel.invokeMethod<bool>('openInstallUnknownAppsSettings');
  }

  Future<ApkInstallLaunchResult> installApk(File apkFile) async {
    if (!await apkFile.exists()) {
      return ApkInstallLaunchResult.failed;
    }
    final allowed = await canRequestPackageInstalls();
    if (!allowed) {
      return ApkInstallLaunchResult.needsUnknownSourcesPermission;
    }

    final customInstaller = _launchApkInstaller;
    if (customInstaller != null) {
      return customInstaller(apkFile);
    }
    if (!isAndroidSupported) {
      return ApkInstallLaunchResult.failed;
    }

    final result = await OpenFilex.open(apkFile.path, type: _apkMimeType);
    return result.type == ResultType.done
        ? ApkInstallLaunchResult.launched
        : ApkInstallLaunchResult.failed;
  }

  Future<HttpClientResponse> _getFollowingTrustedRedirects(
    HttpClient client,
    Uri initialUri, {
    required String accept,
    required String userAgent,
    required bool enforceGitHubAllowlist,
  }) async {
    var currentUri = initialUri;
    for (
      var redirectCount = 0;
      redirectCount <= _maxRedirects;
      redirectCount++
    ) {
      if (enforceGitHubAllowlist && !isTrustedGitHubUrl(currentUri)) {
        throw HttpException('Untrusted redirect host: $currentUri');
      }
      final request = await client
          .getUrl(currentUri)
          .timeout(const Duration(seconds: 20));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, accept);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);

      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.isRedirect ||
          response.statusCode == HttpStatus.temporaryRedirect ||
          response.statusCode == HttpStatus.permanentRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null || location.isEmpty) {
          throw HttpException(
            'Redirect without Location header',
            uri: currentUri,
          );
        }
        currentUri = currentUri.resolve(location);
        continue;
      }
      return response;
    }
    throw HttpException('Too many redirects', uri: currentUri);
  }

  String _sanitizeApkFileName(String raw) {
    final base = p.basename(raw.trim());
    final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (cleaned.isEmpty ||
        cleaned == '.' ||
        cleaned == '..' ||
        !cleaned.toLowerCase().endsWith('.apk')) {
      return 'nudge-update.apk';
    }
    return cleaned.length > 80
        ? cleaned.substring(cleaned.length - 80)
        : cleaned;
  }
}

final gitHubUpdateServiceProvider = Provider<GitHubUpdateService>((Ref ref) {
  return GitHubUpdateService(
    isOnline: () => ref.read(connectivityServiceProvider).isOnline,
  );
});
