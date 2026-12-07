import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nudge/features/updates/data/github_update_service.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';

void main() {
  group('AppVersion', () {
    test(
      'parses release tags and pubspec strings and compares semantically',
      () {
        final v160 = AppVersion.tryParse('v1.6.0')!;
        final v170 = AppVersion.tryParse('1.7.0+15')!;
        final v1100 = AppVersion.tryParse('v1.10.0')!;

        expect(v160.display, 'v1.6.0');
        expect(v170, const AppVersion(major: 1, minor: 7, patch: 0));
        expect(v170.isNewerThan(v160), isTrue);
        expect(v1100.isNewerThan(v170), isTrue);
        expect(v160.isNewerThan(v170), isFalse);
        expect(AppVersion.tryParse('invalid'), isNull);
      },
    );
  });

  group('GitHubUpdateService validation & parsing', () {
    test('allows only HTTPS GitHub API and asset CDN hosts', () {
      expect(
        GitHubUpdateService.isTrustedGitHubUrl(
          Uri.parse(
            'https://api.github.com/repos/MidKnight458/Nudge/releases/latest',
          ),
        ),
        isTrue,
      );
      expect(
        GitHubUpdateService.isTrustedGitHubUrl(
          Uri.parse(
            'https://github.com/MidKnight458/Nudge/releases/download/v1.7.0/nudge-v1.7.0.apk',
          ),
        ),
        isTrue,
      );
      expect(
        GitHubUpdateService.isTrustedGitHubUrl(
          Uri.parse(
            'https://objects.githubusercontent.com/github-production-release-asset/foo.apk',
          ),
        ),
        isTrue,
      );
      expect(
        GitHubUpdateService.isTrustedGitHubUrl(
          Uri.parse(
            'http://github.com/MidKnight458/Nudge/releases/download/v1.7.0/app.apk',
          ),
        ),
        isFalse,
      );
      expect(
        GitHubUpdateService.isTrustedGitHubUrl(
          Uri.parse('https://evil-github.com/app.apk'),
        ),
        isFalse,
      );
    });

    test(
      'parses valid latest release APK metadata and ignores drafts/prereleases',
      () {
        final parsed = GitHubUpdateService.parseLatestReleaseJson(
          <String, dynamic>{
            'tag_name': 'v1.8.0',
            'draft': false,
            'prerelease': false,
            'body': '- Novedades importantes',
            'html_url':
                'https://github.com/MidKnight458/Nudge/releases/tag/v1.8.0',
            'assets': <Map<String, dynamic>>[
              <String, dynamic>{
                'name': 'checksums.txt',
                'size': 128,
                'browser_download_url': 'https://github.com/MidKnight458/Nudge/releases/download/v1.8.0/checksums.txt',
              },
              <String, dynamic>{
                'name': 'nudge-v1.8.0.apk',
                'size': 69000000,
                'browser_download_url': 'https://github.com/MidKnight458/Nudge/releases/download/v1.8.0/nudge-v1.8.0.apk',
              },
            ],
          },
        );

        expect(parsed, isNotNull);
        expect(parsed!.version, const AppVersion(major: 1, minor: 8, patch: 0));
        expect(parsed.apkFileName, 'nudge-v1.8.0.apk');
        expect(parsed.apkSizeBytes, 69000000);
        expect(parsed.releaseNotes, '- Novedades importantes');

        expect(
          GitHubUpdateService.parseLatestReleaseJson(<String, dynamic>{
            'tag_name': 'v1.9.0-beta.1',
            'prerelease': true,
            'assets': <Map<String, dynamic>>[
              <String, dynamic>{
                'name': 'app.apk',
                'size': 1000,
                'browser_download_url': 'https://github.com/foo/bar.apk',
              },
            ],
          }),
          isNull,
        );
      },
    );

    test('checks loopback HTTP release, downloads APK cleanly, rejects size mismatches, and enforces install permission check', () async {
      final tempDir = await Directory.systemTemp.createTemp('nudge_upd_test_');
      final apkBytes = utf8.encode('PK_FAKE_APK_PAYLOAD_v1_7_0_CONTENT');
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

      final sub = server.listen((HttpRequest req) async {
        if (req.uri.path == '/releases/latest') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode(<String, dynamic>{
                'tag_name': 'v1.7.0',
                'draft': false,
                'prerelease': false,
                'body': 'Auto updater release',
                'assets': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'nudge-v1.7.0.apk',
                    'size': apkBytes.length,
                    'browser_download_url': 'https://github.com/MidKnight458/Nudge/releases/download/v1.7.0/nudge-v1.7.0.apk',
                  },
                ],
              }),
            );
          await req.response.close();
          return;
        }
        if (req.uri.path == '/download/nudge-v1.7.0.apk') {
          req.response
            ..statusCode = HttpStatus.ok
            ..contentLength = apkBytes.length
            ..add(apkBytes);
          await req.response.close();
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });

      var canInstall = false;
      var launchedInstaller = false;
      try {
        final service = GitHubUpdateService(
          tempDirectoryProvider: () async => tempDir,
          isOnline: () async => true,
          installedVersionReader: () async => '1.6.0+14',
          canRequestPackageInstallsReader: () async => canInstall,
          apkInstallerLauncher: (_) async {
            launchedInstaller = true;
            return ApkInstallLaunchResult.launched;
          },
          isAndroidOverride: true,
          latestReleaseApiUrl: Uri.parse(
            'http://${server.address.host}:${server.port}/releases/latest',
          ),
        );

        final checkResult = await service.checkForUpdate();
        expect(
          checkResult.installed,
          const AppVersion(major: 1, minor: 6, patch: 0),
        );
        expect(checkResult.available, isNotNull);
        expect(checkResult.available!.version.display, 'v1.7.0');

        // Download from loopback test URL into updates folder.
        final downloaded = await service.downloadApk(
          AppUpdateInfo(
            tagName: 'v1.7.0',
            version: const AppVersion(major: 1, minor: 7, patch: 0),
            releaseNotes: 'Auto updater release',
            apkDownloadUrl: Uri.parse(
              'http://${server.address.host}:${server.port}/download/nudge-v1.7.0.apk',
            ),
            apkFileName: 'nudge-v1.7.0.apk',
            apkSizeBytes: apkBytes.length,
            htmlUrl: Uri.parse(
              'https://github.com/MidKnight458/Nudge/releases/tag/v1.7.0',
            ),
          ),
          enforceGitHubAllowlist: false,
        );
        expect(await downloaded.exists(), isTrue);
        expect(await downloaded.readAsBytes(), apkBytes);

        // First install attempt asks for Android Unknown Sources permission.
        expect(
          await service.installApk(downloaded),
          ApkInstallLaunchResult.needsUnknownSourcesPermission,
        );
        expect(launchedInstaller, isFalse);

        // Once permission is granted, installer launches.
        canInstall = true;
        expect(
          await service.installApk(downloaded),
          ApkInstallLaunchResult.launched,
        );
        expect(launchedInstaller, isTrue);

        // Mismatched expected size cleans up and throws.
        await expectLater(
          service.downloadApk(
            AppUpdateInfo(
              tagName: 'v1.7.0',
              version: const AppVersion(major: 1, minor: 7, patch: 0),
              releaseNotes: '',
              apkDownloadUrl: Uri.parse(
                'http://${server.address.host}:${server.port}/download/nudge-v1.7.0.apk',
              ),
              apkFileName: 'bad-size.apk',
              apkSizeBytes: apkBytes.length + 999,
              htmlUrl: Uri.parse(
                'https://github.com/MidKnight458/Nudge/releases/tag/v1.7.0',
              ),
            ),
            enforceGitHubAllowlist: false,
          ),
          throwsA(isA<HttpException>()),
        );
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
