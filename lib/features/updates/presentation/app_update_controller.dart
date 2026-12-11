import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/updates/data/github_update_service.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';

/// Persistence contract for the automatic background updates preference.
abstract interface class AppUpdatePreferencesStore {
  Future<bool> readAutoDownloadEnabled();

  Future<void> writeAutoDownloadEnabled(bool enabled);
}

/// Drift-backed [AppUpdatePreferencesStore] persisted in `SyncMetadata` so
/// automatic update preferences survive Google account switches.
class DriftAppUpdatePreferencesStore implements AppUpdatePreferencesStore {
  DriftAppUpdatePreferencesStore(this._localDatasource);

  final LocalAppointmentsDatasource _localDatasource;

  @override
  Future<bool> readAutoDownloadEnabled() {
    return _localDatasource.isAutoDownloadUpdatesEnabled();
  }

  @override
  Future<void> writeAutoDownloadEnabled(bool enabled) {
    return _localDatasource.setAutoDownloadUpdates(enabled);
  }
}

final appUpdatePreferencesStoreProvider = Provider<AppUpdatePreferencesStore>((
  Ref ref,
) {
  return DriftAppUpdatePreferencesStore(
    ref.watch(localAppointmentsDatasourceProvider),
  );
});

/// UI state for GitHub Releases self-update checks, APK downloads, and installs.
class AppUpdateState {
  AppUpdateState({
    AppVersion? installedVersion,
    this.isChecking = false,
    this.isDownloading = false,
    this.isBackgroundDownload = false,
    this.downloadProgress,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.availableUpdate,
    this.downloadedApkPath,
    this.needsInstallPermission = false,
    this.dismissedBanner = false,
    this.checkedUpToDate = false,
    this.autoDownloadEnabled = false,
    this.pendingInstallPromptTag,
    this.errorMessage,
  }) : installedVersion =
           installedVersion ??
           AppVersion.tryParse(AppConstants.fallbackAppVersion)!;

  final AppVersion installedVersion;
  final bool isChecking;
  final bool isDownloading;
  final bool isBackgroundDownload;
  final double? downloadProgress;
  final int receivedBytes;
  final int totalBytes;
  final AppUpdateInfo? availableUpdate;
  final String? downloadedApkPath;
  final bool needsInstallPermission;
  final bool dismissedBanner;
  final bool checkedUpToDate;
  final bool autoDownloadEnabled;
  final String? pendingInstallPromptTag;
  final String? errorMessage;

  bool get hasUpdate => availableUpdate != null;
  bool get isReadyToInstall =>
      availableUpdate != null && downloadedApkPath != null && !isDownloading;
  int get downloadPercent =>
      ((downloadProgress ?? 0) * 100).round().clamp(0, 100);

  AppUpdateState copyWith({
    AppVersion? installedVersion,
    bool? isChecking,
    bool? isDownloading,
    bool? isBackgroundDownload,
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
    bool? autoDownloadEnabled,
    String? pendingInstallPromptTag,
    bool clearPendingInstallPrompt = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AppUpdateState(
      installedVersion: installedVersion ?? this.installedVersion,
      isChecking: isChecking ?? this.isChecking,
      isDownloading: isDownloading ?? this.isDownloading,
      isBackgroundDownload: isBackgroundDownload ?? this.isBackgroundDownload,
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
      autoDownloadEnabled: autoDownloadEnabled ?? this.autoDownloadEnabled,
      pendingInstallPromptTag: clearPendingInstallPrompt
          ? null
          : (pendingInstallPromptTag ?? this.pendingInstallPromptTag),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages checking GitHub Releases, background APK downloads, cache cleanup,
/// and triggering install prompts.
class AppUpdateController extends Notifier<AppUpdateState> {
  bool _initialSilentCheckTriggered = false;
  bool _hasUserSetAutoDownload = false;
  bool _disposed = false;
  Future<void>? _initFuture;
  UpdateDownloadCancelToken? _activeCancelToken;
  int _downloadEpoch = 0;
  String? _promptedReadyTag;
  DateTime? _lastProgressEmit;

  @override
  AppUpdateState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _activeCancelToken?.cancel();
      _activeCancelToken = null;
    });
    _initFuture = Future<void>.microtask(_initialize);
    return AppUpdateState();
  }

  GitHubUpdateService get _service => ref.read(gitHubUpdateServiceProvider);
  AppUpdatePreferencesStore get _prefsStore =>
      ref.read(appUpdatePreferencesStoreProvider);

  Future<void> _initialize() async {
    final installed = await _service.getInstalledVersion();
    var autoEnabled = state.autoDownloadEnabled;
    try {
      autoEnabled = await _prefsStore.readAutoDownloadEnabled();
    } catch (_) {}

    if (_service.isAndroidSupported && !state.isDownloading) {
      try {
        await _service.cleanupStaleApks(installedVersion: installed);
      } catch (_) {}
    }

    if (_disposed) {
      return;
    }
    state = state.copyWith(
      installedVersion: installed,
      autoDownloadEnabled: _hasUserSetAutoDownload
          ? state.autoDownloadEnabled
          : autoEnabled,
    );
  }

  Future<void> _ensureInitialized() async {
    await (_initFuture ?? Future<void>.value());
  }

  /// Persists whether new releases should automatically download in the
  /// background and prompt once ready to install.
  Future<void> setAutoDownloadEnabled(bool enabled) async {
    _hasUserSetAutoDownload = true;
    state = state.copyWith(autoDownloadEnabled: enabled);
    try {
      await _prefsStore.writeAutoDownloadEnabled(enabled);
    } catch (_) {}

    if (!enabled || _disposed || !_service.isAndroidSupported) {
      return;
    }

    final available = state.availableUpdate;
    if (available != null && !state.isDownloading) {
      if (state.downloadedApkPath == null) {
        unawaited(
          startDownload(autoTriggered: true, launchInstallerDirectly: false),
        );
      } else {
        _requestInstallPromptIfNeeded(available.tagName);
      }
    } else if (available == null && !state.isChecking && !state.isDownloading) {
      unawaited(checkForUpdate(silent: true));
    }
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
    await _ensureInitialized();
    if (_disposed) {
      return false;
    }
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
      if (_disposed) {
        return false;
      }
      final available = result.available;
      if (available == null) {
        try {
          await _service.cleanupStaleApks(
            installedVersion: result.installed,
            deleteAll: true,
          );
        } catch (_) {}
        if (_disposed) {
          return false;
        }
        _promptedReadyTag = null;
        state = state.copyWith(
          installedVersion: result.installed,
          isChecking: false,
          clearAvailableUpdate: true,
          clearDownloadedApk: true,
          clearProgress: true,
          needsInstallPermission: false,
          clearPendingInstallPrompt: true,
          checkedUpToDate: true,
        );
        return false;
      }

      File? cachedApk;
      try {
        cachedApk = await _service.findVerifiedCachedApk(
          available,
          installedVersion: result.installed,
        );
      } catch (_) {
        cachedApk = null;
      }
      if (_disposed) {
        return false;
      }

      final isDifferentTag =
          state.availableUpdate?.tagName != available.tagName;
      if (isDifferentTag) {
        _promptedReadyTag = null;
      }

      state = state.copyWith(
        installedVersion: result.installed,
        isChecking: false,
        availableUpdate: available,
        downloadedApkPath: cachedApk?.path,
        clearDownloadedApk: cachedApk == null,
        downloadProgress: cachedApk != null ? 1.0 : null,
        clearProgress: cachedApk == null,
        needsInstallPermission: false,
        dismissedBanner: isDifferentTag ? false : state.dismissedBanner,
        checkedUpToDate: false,
      );

      if (state.autoDownloadEnabled) {
        if (cachedApk != null) {
          _requestInstallPromptIfNeeded(available.tagName);
        } else {
          unawaited(
            startDownload(autoTriggered: true, launchInstallerDirectly: false),
          );
        }
      }
      return true;
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          isChecking: false,
          errorMessage: silent
              ? null
              : AppLocalizations.current.updateCheckFailedError,
        );
      }
      return false;
    }
  }

  /// Downloads the active release APK cleanly without depending on a UI dialog
  /// staying open. Set [launchInstallerDirectly] to open Android's installer
  /// as soon as the download completes (unless backgrounded mid-download).
  Future<ApkInstallLaunchResult?> startDownload({
    bool autoTriggered = false,
    bool launchInstallerDirectly = false,
  }) async {
    final info = state.availableUpdate;
    if (info == null || state.isDownloading || _disposed) {
      return null;
    }

    File? cached;
    try {
      cached = await _service.findVerifiedCachedApk(
        info,
        installedVersion: state.installedVersion,
      );
    } catch (_) {
      cached = null;
    }
    if (_disposed ||
        state.isDownloading ||
        state.availableUpdate?.tagName != info.tagName) {
      return null;
    }

    if (cached != null) {
      state = state.copyWith(
        downloadedApkPath: cached.path,
        downloadProgress: 1.0,
        isBackgroundDownload: false,
        dismissedBanner: false,
        clearError: true,
      );
      if (launchInstallerDirectly) {
        return _launchInstallerForFile(cached);
      }
      _requestInstallPromptIfNeeded(info.tagName);
      return null;
    }

    final epoch = ++_downloadEpoch;
    final cancelToken = UpdateDownloadCancelToken();
    _activeCancelToken = cancelToken;
    _lastProgressEmit = null;
    _promptedReadyTag = null;

    state = state.copyWith(
      isDownloading: true,
      isBackgroundDownload: autoTriggered,
      downloadProgress: 0,
      receivedBytes: 0,
      totalBytes: info.apkSizeBytes,
      clearDownloadedApk: true,
      needsInstallPermission: false,
      dismissedBanner: false,
      clearPendingInstallPrompt: true,
      clearError: true,
    );

    try {
      final file = await _service.downloadApk(
        info,
        cancelToken: cancelToken,
        onProgress: (int received, int total) {
          if (_disposed || epoch != _downloadEpoch || cancelToken.isCancelled) {
            return;
          }
          final now = DateTime.now();
          final isComplete = total > 0 && received >= total;
          if (!isComplete &&
              _lastProgressEmit != null &&
              now.difference(_lastProgressEmit!) <
                  const Duration(milliseconds: 100)) {
            return;
          }
          _lastProgressEmit = now;
          final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          state = state.copyWith(
            downloadProgress: progress,
            receivedBytes: received,
            totalBytes: total,
          );
        },
      );

      if (_disposed || epoch != _downloadEpoch || cancelToken.isCancelled) {
        return null;
      }

      final wasBackgrounded = state.isBackgroundDownload;
      var actualSize = state.receivedBytes;
      try {
        actualSize = await file.length();
      } catch (_) {}
      if (_disposed || epoch != _downloadEpoch || cancelToken.isCancelled) {
        return null;
      }

      state = state.copyWith(
        isDownloading: false,
        isBackgroundDownload: false,
        downloadProgress: 1.0,
        receivedBytes: actualSize,
        totalBytes: info.apkSizeBytes > 0 ? info.apkSizeBytes : actualSize,
        downloadedApkPath: file.path,
        dismissedBanner: false,
        clearError: true,
      );

      if (launchInstallerDirectly && !wasBackgrounded) {
        return await _launchInstallerForFile(file);
      }
      _requestInstallPromptIfNeeded(info.tagName);
      return null;
    } on UpdateDownloadCancelledException {
      if (!_disposed && epoch == _downloadEpoch) {
        state = state.copyWith(
          isDownloading: false,
          isBackgroundDownload: false,
          clearProgress: true,
          receivedBytes: 0,
          totalBytes: 0,
          clearError: true,
        );
      }
      return null;
    } catch (_) {
      if (!_disposed && epoch == _downloadEpoch) {
        state = state.copyWith(
          isDownloading: false,
          isBackgroundDownload: false,
          clearProgress: true,
          errorMessage: autoTriggered
              ? null
              : AppLocalizations.current.updateDownloadFailedError,
        );
      }
      return autoTriggered ? null : ApkInstallLaunchResult.failed;
    } finally {
      if (identical(_activeCancelToken, cancelToken)) {
        _activeCancelToken = null;
      }
    }
  }

  Future<ApkInstallLaunchResult?> downloadAndInstall() {
    return startDownload(autoTriggered: false, launchInstallerDirectly: true);
  }

  /// Marks the active download as continuing in the background so finishing
  /// shows an install-ready prompt instead of abruptly launching PackageInstaller.
  void continueDownloadInBackground() {
    if (!state.isDownloading || state.isBackgroundDownload) {
      return;
    }
    state = state.copyWith(isBackgroundDownload: true);
  }

  /// Cancels any in-flight APK download and deletes partial temp files.
  void cancelDownload() {
    _downloadEpoch++;
    _activeCancelToken?.cancel();
    _activeCancelToken = null;
    state = state.copyWith(
      isDownloading: false,
      isBackgroundDownload: false,
      clearProgress: true,
      receivedBytes: 0,
      totalBytes: 0,
      clearPendingInstallPrompt: true,
      clearError: true,
    );
  }

  void _requestInstallPromptIfNeeded(String tagName) {
    if (_promptedReadyTag == tagName) {
      return;
    }
    state = state.copyWith(pendingInstallPromptTag: tagName);
  }

  /// Marks and consumes the pending ready-to-install prompt event so only one
  /// prompt dialog is shown per downloaded release.
  String? consumeInstallPrompt() {
    final tag = state.pendingInstallPromptTag;
    if (tag == null) {
      return null;
    }
    _promptedReadyTag = tag;
    state = state.copyWith(clearPendingInstallPrompt: true);
    return tag;
  }

  Future<ApkInstallLaunchResult> retryInstallDownloadedApk() async {
    final info = state.availableUpdate;
    final path = state.downloadedApkPath;
    if (path == null) {
      return (await downloadAndInstall()) ?? ApkInstallLaunchResult.failed;
    }
    final file = File(path);
    if (!await file.exists()) {
      state = state.copyWith(clearDownloadedApk: true);
      return (await downloadAndInstall()) ?? ApkInstallLaunchResult.failed;
    }
    if (info != null) {
      File? verified;
      try {
        verified = await _service.findVerifiedCachedApk(
          info,
          installedVersion: state.installedVersion,
        );
      } catch (_) {
        verified = file;
      }
      if (verified == null) {
        state = state.copyWith(clearDownloadedApk: true);
        return (await downloadAndInstall()) ?? ApkInstallLaunchResult.failed;
      }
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
