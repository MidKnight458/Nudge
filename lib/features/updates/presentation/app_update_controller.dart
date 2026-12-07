import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/updates/data/github_update_service.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';

/// UI state for GitHub Releases self-update checks, APK downloads, and installs.
class AppUpdateState {
  AppUpdateState({
    AppVersion? installedVersion,
    this.isChecking = false,
    this.isDownloading = false,
    this.downloadProgress,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.availableUpdate,
    this.downloadedApkPath,
    this.needsInstallPermission = false,
    this.dismissedBanner = false,
    this.checkedUpToDate = false,
    this.errorMessage,
  }) : installedVersion =
           installedVersion ??
           AppVersion.tryParse(AppConstants.fallbackAppVersion)!;

  final AppVersion installedVersion;
  final bool isChecking;
  final bool isDownloading;
  final double? downloadProgress;
  final int receivedBytes;
  final int totalBytes;
  final AppUpdateInfo? availableUpdate;
  final String? downloadedApkPath;
  final bool needsInstallPermission;
  final bool dismissedBanner;
  final bool checkedUpToDate;
  final String? errorMessage;

  bool get hasUpdate => availableUpdate != null;

  AppUpdateState copyWith({
    AppVersion? installedVersion,
    bool? isChecking,
    bool? isDownloading,
    double? downloadProgress,
    bool clearProgress = false,
    int? receivedBytes,
    int? totalBytes,
    AppUpdateInfo? availableUpdate,
    bool clearAvailableUpdate = false,
    String? downloadedApkPath,
    bool clearDownloadedApk = false,
    bool? needsInstallPermission,
    bool? dismissedBanner,
    bool? checkedUpToDate,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AppUpdateState(
      installedVersion: installedVersion ?? this.installedVersion,
      isChecking: isChecking ?? this.isChecking,
      isDownloading: isDownloading ?? this.isDownloading,
      downloadProgress: clearProgress
          ? null
          : (downloadProgress ?? this.downloadProgress),
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      availableUpdate: clearAvailableUpdate
          ? null
          : (availableUpdate ?? this.availableUpdate),
      downloadedApkPath: clearDownloadedApk
          ? null
          : (downloadedApkPath ?? this.downloadedApkPath),
      needsInstallPermission:
          needsInstallPermission ?? this.needsInstallPermission,
      dismissedBanner: dismissedBanner ?? this.dismissedBanner,
      checkedUpToDate: checkedUpToDate ?? this.checkedUpToDate,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages checking GitHub Releases, downloading APKs, and triggering install.
class AppUpdateController extends Notifier<AppUpdateState> {
  bool _initialSilentCheckTriggered = false;

  @override
  AppUpdateState build() {
    Future<void>.microtask(_loadInstalledVersion);
    return AppUpdateState();
  }

  GitHubUpdateService get _service => ref.read(gitHubUpdateServiceProvider);

  Future<void> _loadInstalledVersion() async {
    final installed = await _service.getInstalledVersion();
    state = state.copyWith(installedVersion: installed);
  }

  /// Runs a one-time silent update check when entering the main app on Android.
  Future<void> checkOnceSilently() async {
    if (_initialSilentCheckTriggered || !_service.isAndroidSupported) {
      return;
    }
    _initialSilentCheckTriggered = true;
    await checkForUpdate(silent: true);
  }

  Future<bool> checkForUpdate({bool silent = true}) async {
    if (state.isChecking || state.isDownloading) {
      return state.hasUpdate;
    }
    if (!_service.isAndroidSupported) {
      if (!silent) {
        state = state.copyWith(
          errorMessage: AppLocalizations.current.updatesAndroidOnlyMessage,
        );
      }
      return false;
    }

    state = state.copyWith(
      isChecking: true,
      checkedUpToDate: false,
      clearError: true,
    );

    try {
      final result = await _service.checkForUpdate();
      final available = result.available;
      final isDifferentTag =
          available != null &&
          state.availableUpdate?.tagName != available.tagName;
      state = state.copyWith(
        installedVersion: result.installed,
        isChecking: false,
        availableUpdate: available,
        clearAvailableUpdate: available == null,
        clearDownloadedApk: available == null || isDifferentTag,
        needsInstallPermission: false,
        dismissedBanner: isDifferentTag ? false : state.dismissedBanner,
        checkedUpToDate: available == null,
      );
      return available != null;
    } catch (_) {
      state = state.copyWith(
        isChecking: false,
        errorMessage: silent
            ? null
            : AppLocalizations.current.updateCheckFailedError,
      );
      return false;
    }
  }

  Future<ApkInstallLaunchResult?> downloadAndInstall() async {
    final info = state.availableUpdate;
    if (info == null || state.isDownloading) {
      return null;
    }

    final existingPath = state.downloadedApkPath;
    if (existingPath != null && await File(existingPath).exists()) {
      return retryInstallDownloadedApk();
    }

    state = state.copyWith(
      isDownloading: true,
      downloadProgress: 0,
      receivedBytes: 0,
      totalBytes: info.apkSizeBytes,
      needsInstallPermission: false,
      clearError: true,
    );

    try {
      final file = await _service.downloadApk(
        info,
        onProgress: (int received, int total) {
          final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          state = state.copyWith(
            downloadProgress: progress,
            receivedBytes: received,
            totalBytes: total,
          );
        },
      );
      state = state.copyWith(
        isDownloading: false,
        downloadProgress: 1.0,
        downloadedApkPath: file.path,
      );
      return await _launchInstallerForFile(file);
    } catch (_) {
      state = state.copyWith(
        isDownloading: false,
        clearProgress: true,
        errorMessage: AppLocalizations.current.updateDownloadFailedError,
      );
      return ApkInstallLaunchResult.failed;
    }
  }

  Future<ApkInstallLaunchResult> retryInstallDownloadedApk() async {
    final path = state.downloadedApkPath;
    if (path == null) {
      return (await downloadAndInstall()) ?? ApkInstallLaunchResult.failed;
    }
    final file = File(path);
    if (!await file.exists()) {
      state = state.copyWith(clearDownloadedApk: true);
      return (await downloadAndInstall()) ?? ApkInstallLaunchResult.failed;
    }
    return _launchInstallerForFile(file);
  }

  Future<ApkInstallLaunchResult> _launchInstallerForFile(File file) async {
    final outcome = await _service.installApk(file);
    switch (outcome) {
      case ApkInstallLaunchResult.launched:
        state = state.copyWith(needsInstallPermission: false, clearError: true);
      case ApkInstallLaunchResult.needsUnknownSourcesPermission:
        state = state.copyWith(needsInstallPermission: true, clearError: true);
      case ApkInstallLaunchResult.failed:
        state = state.copyWith(
          needsInstallPermission: false,
          errorMessage: AppLocalizations.current.updateInstallLaunchError,
        );
    }
    return outcome;
  }

  Future<void> openInstallPermissionSettings() {
    return _service.openInstallUnknownAppsSettings();
  }

  void dismissBanner() {
    state = state.copyWith(dismissedBanner: true);
  }
}

final appUpdateControllerProvider =
    NotifierProvider<AppUpdateController, AppUpdateState>(
      AppUpdateController.new,
    );
