import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nudge/features/updates/data/github_update_service.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:path/path.dart' as p;

class _InMemoryUpdatePreferencesStore implements AppUpdatePreferencesStore {
  _InMemoryUpdatePreferencesStore({this.initialValue = false});

  bool initialValue;
  final List<bool> writes = <bool>[];

  @override
  Future<bool> readAutoDownloadEnabled() async => initialValue;

  @override
  Future<void> writeAutoDownloadEnabled(bool enabled) async {
    initialValue = enabled;
    writes.add(enabled);
  }
}

class _LoopbackGitHubUpdateService extends GitHubUpdateService {
  _LoopbackGitHubUpdateService({
    required super.tempDirectoryProvider,
    required super.installedVersionReader,
    required this.loopbackBaseUri,
    super.latestReleaseApiUrl,
    super.canRequestPackageInstallsReader,
    super.apkInstallerLauncher,
  }) : super(isOnline: () async => true, isAndroidOverride: true);

  final Uri loopbackBaseUri;

  @override
  Future<File> downloadApk(
    AppUpdateInfo info, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
    bool enforceGitHubAllowlist = true,
    UpdateDownloadCancelToken? cancelToken,
  }) {
    final rewritten = AppUpdateInfo(
      tagName: info.tagName,
      version: info.version,
      releaseNotes: info.releaseNotes,
      apkDownloadUrl: loopbackBaseUri.resolve('/download/${info.apkFileName}'),
      apkFileName: info.apkFileName,
      apkSizeBytes: info.apkSizeBytes,
      htmlUrl: info.htmlUrl,
      publishedAt: info.publishedAt,
    );
    return super.downloadApk(
      rewritten,
      onProgress: onProgress,
      enforceGitHubAllowlist: false,
      cancelToken: cancelToken,
    );
  }
}

Future<void> _pumpUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Condition was not met before timeout.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  group('AppUpdateController background download & auto-updates', () {
    test('cleans already-installed APK on startup initialization and auto-downloads in background when enabled', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'nudge_ctrl_auto_test_',
      );
      final updatesDir = Directory(p.join(tempDir.path, 'nudge_updates'));
      await updatesDir.create(recursive: true);

      // Seed an old v1.14.0 APK matching installed version -> startup must wipe it.
      await File(p.join(updatesDir.path, 'nudge-v1.14.0.apk'))
          .writeAsBytes(utf8.encode('OLD_APK_v1_14_0'));
      await File(p.join(updatesDir.path, 'update_meta.json')).writeAsString(
        jsonEncode(<String, Object>{
          'tagName': 'v1.14.0',
          'version': '1.14.0',
          'fileName': 'nudge-v1.14.0.apk',
          'sizeBytes': 15,
          'downloadedAtUtc': DateTime.now().toUtc().toIso8601String(),
        }),
      );

      final apkPayload = utf8.encode('NEW_RELEASE_v1_15_0_BINARY_PAYLOAD');
      var installLaunchCount = 0;
      var releaseEnabled = true;

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final sub = server.listen((HttpRequest req) async {
        if (req.uri.path == '/releases/latest') {
          if (!releaseEnabled) {
            req.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.json
              ..write(
                jsonEncode(<String, dynamic>{
                  'tag_name': 'v1.14.0',
                  'draft': false,
                  'prerelease': false,
                  'assets': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'name': 'nudge-v1.14.0.apk',
                      'size': 100,
                      'browser_download_url': 'https://github.com/MidKnight458/Nudge/releases/download/v1.14.0/nudge-v1.14.0.apk',
                    },
                  ],
                }),
              );
            await req.response.close();
            return;
          }
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode(<String, dynamic>{
                'tag_name': 'v1.15.0',
                'draft': false,
                'prerelease': false,
                'body': 'Release notes v1.15.0',
                'assets': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'nudge-v1.15.0.apk',
                    'size': apkPayload.length,
                    'browser_download_url': 'https://github.com/MidKnight458/Nudge/releases/download/v1.15.0/nudge-v1.15.0.apk',
                  },
                ],
              }),
            );
          await req.response.close();
          return;
        }
        if (req.uri.path == '/download/nudge-v1.15.0.apk') {
          req.response
            ..statusCode = HttpStatus.ok
            ..contentLength = apkPayload.length
            ..add(apkPayload);
          await req.response.close();
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });

      try {
        final store = _InMemoryUpdatePreferencesStore(initialValue: true);
        final service = _LoopbackGitHubUpdateService(
          tempDirectoryProvider: () async => tempDir,
          installedVersionReader: () async => '1.14.0+24',
          loopbackBaseUri: Uri.parse(
            'http://${server.address.host}:${server.port}',
          ),
          canRequestPackageInstallsReader: () async => true,
          apkInstallerLauncher: (_) async {
            installLaunchCount++;
            return ApkInstallLaunchResult.launched;
          },
          latestReleaseApiUrl: Uri.parse(
            'http://${server.address.host}:${server.port}/releases/latest',
          ),
        );

        final container = ProviderContainer(
          overrides: [
            gitHubUpdateServiceProvider.overrideWithValue(service),
            appUpdatePreferencesStoreProvider.overrideWithValue(store),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(appUpdateControllerProvider.notifier);
        final found = await controller.checkForUpdate(silent: true);
        expect(found, isTrue);

        // Startup cleanup wiped old v1.14.0, and auto-update finished in background.
        await _pumpUntil(
          () => container.read(appUpdateControllerProvider).isReadyToInstall,
        );
        final readyState = container.read(appUpdateControllerProvider);
        expect(readyState.downloadedApkPath, isNotNull);
        expect(readyState.pendingInstallPromptTag, 'v1.15.0');
        expect(installLaunchCount, 0);
        expect(
          await File(p.join(updatesDir.path, 'nudge-v1.14.0.apk')).exists(),
          isFalse,
        );

        // Prompt event is consumed once per release tag.
        expect(controller.consumeInstallPrompt(), 'v1.15.0');
        expect(controller.consumeInstallPrompt(), isNull);
        expect(
          container.read(appUpdateControllerProvider).pendingInstallPromptTag,
          isNull,
        );

        // User taps Install -> now installer launches.
        final outcome = await controller.retryInstallDownloadedApk();
        expect(outcome, ApkInstallLaunchResult.launched);
        expect(installLaunchCount, 1);

        // When server later reports installed version is up to date, cache is wiped.
        releaseEnabled = false;
        final stillAvailable = await controller.checkForUpdate(silent: true);
        expect(stillAvailable, isFalse);
        expect(await service.getCachedUpdatesSizeBytes(), 0);
      } finally {
        await sub.cancel();
        await server.close(force: true);
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('moving manual download to background emits install prompt instead of opening installer directly', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'nudge_ctrl_bg_test_',
      );
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final releaseChunkCompleter = Completer<void>();
      final firstChunkSent = Completer<void>();
      final partA = List<int>.filled(64, 71);
      final partB = List<int>.filled(64, 72);
      final fullSize = partA.length + partB.length;

      final sub = server.listen((HttpRequest req) async {
        if (req.uri.path == '/releases/latest') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode(<String, dynamic>{
                'tag_name': 'v1.15.0',
                'draft': false,
                'prerelease': false,
                'assets': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'nudge-v1.15.0.apk',
                    'size': fullSize,
                    'browser_download_url': 'https://github.com/MidKnight458/Nudge/releases/download/v1.15.0/nudge-v1.15.0.apk',
                  },
                ],
              }),
            );
          await req.response.close();
          return;
        }
        if (req.uri.path == '/download/nudge-v1.15.0.apk') {
          req.response.statusCode = HttpStatus.ok;
          req.response.contentLength = fullSize;
          req.response.add(partA);
          await req.response.flush();
          if (!firstChunkSent.isCompleted) {
            firstChunkSent.complete();
          }
          await releaseChunkCompleter.future.timeout(
            const Duration(seconds: 3),
            onTimeout: () {},
          );
          try {
            req.response.add(partB);
            await req.response.close();
          } catch (_) {}
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });

      try {
        var installCount = 0;
        final store = _InMemoryUpdatePreferencesStore(initialValue: false);
        final service = _LoopbackGitHubUpdateService(
          tempDirectoryProvider: () async => tempDir,
          installedVersionReader: () async => '1.14.0+24',
          loopbackBaseUri: Uri.parse(
            'http://${server.address.host}:${server.port}',
          ),
          canRequestPackageInstallsReader: () async => true,
          apkInstallerLauncher: (_) async {
            installCount++;
            return ApkInstallLaunchResult.launched;
          },
          latestReleaseApiUrl: Uri.parse(
            'http://${server.address.host}:${server.port}/releases/latest',
          ),
        );

        final container = ProviderContainer(
          overrides: [
            gitHubUpdateServiceProvider.overrideWithValue(service),
            appUpdatePreferencesStoreProvider.overrideWithValue(store),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(appUpdateControllerProvider.notifier);
        expect(await controller.checkForUpdate(silent: true), isTrue);

        final dlFuture = controller.downloadAndInstall();
        await firstChunkSent.future;
        controller.continueDownloadInBackground();
        expect(
          container.read(appUpdateControllerProvider).isBackgroundDownload,
          isTrue,
        );

        releaseChunkCompleter.complete();
        final result = await dlFuture;

        expect(result, isNull);
        expect(installCount, 0);
        final finished = container.read(appUpdateControllerProvider);
        expect(finished.isReadyToInstall, isTrue);
        expect(finished.pendingInstallPromptTag, 'v1.15.0');
      } finally {
        await sub.cancel();
        await server.close(force: true);
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('cancelDownload aborts active streaming download without errors and leaves zero bytes cached', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'nudge_ctrl_cancel_test_',
      );
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final firstChunkSent = Completer<void>();
      final releaseSecondChunk = Completer<void>();

      final sub = server.listen((HttpRequest req) async {
        if (req.uri.path == '/releases/latest') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode(<String, dynamic>{
                'tag_name': 'v1.15.0',
                'draft': false,
                'prerelease': false,
                'assets': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'nudge-v1.15.0.apk',
                    'size': 256,
                    'browser_download_url': 'https://github.com/MidKnight458/Nudge/releases/download/v1.15.0/nudge-v1.15.0.apk',
                  },
                ],
              }),
            );
          await req.response.close();
          return;
        }
        if (req.uri.path == '/download/nudge-v1.15.0.apk') {
          req.response.statusCode = HttpStatus.ok;
          req.response.contentLength = 256;
          req.response.add(List<int>.filled(64, 65));
          await req.response.flush();
          if (!firstChunkSent.isCompleted) {
            firstChunkSent.complete();
          }
          await releaseSecondChunk.future.timeout(
            const Duration(seconds: 2),
            onTimeout: () {},
          );
          try {
            req.response.add(List<int>.filled(192, 66));
            await req.response.close();
          } catch (_) {}
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });

      try {
        final store = _InMemoryUpdatePreferencesStore(initialValue: false);
        final service = _LoopbackGitHubUpdateService(
          tempDirectoryProvider: () async => tempDir,
          installedVersionReader: () async => '1.14.0+24',
          loopbackBaseUri: Uri.parse(
            'http://${server.address.host}:${server.port}',
          ),
          latestReleaseApiUrl: Uri.parse(
            'http://${server.address.host}:${server.port}/releases/latest',
          ),
        );

        final container = ProviderContainer(
          overrides: [
            gitHubUpdateServiceProvider.overrideWithValue(service),
            appUpdatePreferencesStoreProvider.overrideWithValue(store),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(appUpdateControllerProvider.notifier);
        expect(await controller.checkForUpdate(silent: true), isTrue);

        final dlFuture = controller.startDownload(
          autoTriggered: false,
          launchInstallerDirectly: false,
        );
        await firstChunkSent.future;
        controller.cancelDownload();
        releaseSecondChunk.complete();
        await dlFuture;

        final afterCancel = container.read(appUpdateControllerProvider);
        expect(afterCancel.isDownloading, isFalse);
        expect(afterCancel.downloadedApkPath, isNull);
        expect(afterCancel.errorMessage, isNull);
        expect(await service.getCachedUpdatesSizeBytes(), 0);
      } finally {
        await sub.cancel();
        await server.close(force: true);
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
