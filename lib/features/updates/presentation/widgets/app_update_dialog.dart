import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:url_launcher/url_launcher.dart';

/// Material 3 Expressive dialog displaying GitHub Release notes, background
/// download progress, unknown-apps permission guidance, and APK install trigger.
class AppUpdateDialog extends ConsumerWidget {
  const AppUpdateDialog({super.key, this.installReadyPrompt = false});

  final bool installReadyPrompt;

  static bool _isOpen = false;
  static bool get isOpen => _isOpen;

  static Future<void> show(
    BuildContext context, {
    bool installReadyPrompt = false,
  }) async {
    if (_isOpen) {
      return;
    }
    _isOpen = true;
    try {
      await showExpressiveGlassDialog<void>(
        context: context,
        builder: (_) => AppUpdateDialog(installReadyPrompt: installReadyPrompt),
      );
    } finally {
      _isOpen = false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final updateState = ref.watch(appUpdateControllerProvider);
    final info = updateState.availableUpdate;

    if (info == null) {
      return AnimatedPadding(
        padding:
            MediaQuery.viewInsetsOf(context) +
            const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        duration: const Duration(milliseconds: 100),
        curve: Curves.decelerate,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ExpressiveGlassDialogFrame(
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: true,
                child: AlertDialog(
                  insetPadding: EdgeInsets.zero,
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  title: Text(l10n.appUpdatesSectionTitle),
                  content: Text(l10n.appUpToDateMessage),
                  actions: [
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.readyLabel),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final sizeMb = info.apkSizeBytes > 0
        ? (info.apkSizeBytes / (1024 * 1024)).toStringAsFixed(1)
        : null;
    final downloadedMb = (updateState.receivedBytes / (1024 * 1024))
        .toStringAsFixed(1);
    final totalBytes = updateState.totalBytes > 0
        ? updateState.totalBytes
        : info.apkSizeBytes;
    final totalMb = totalBytes > 0
        ? (totalBytes / (1024 * 1024)).toStringAsFixed(1)
        : '?';
    final percent = updateState.downloadPercent;
    final hasDownloadedApk = updateState.downloadedApkPath != null;
    final isReadyToInstall = updateState.isReadyToInstall;

    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop && updateState.isDownloading) {
          ref
              .read(appUpdateControllerProvider.notifier)
              .continueDownloadInBackground();
        }
      },
      child: AnimatedPadding(
        padding:
            MediaQuery.viewInsetsOf(context) +
            const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        duration: const Duration(milliseconds: 100),
        curve: Curves.decelerate,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ExpressiveGlassDialogFrame(
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: true,
                child: AlertDialog(
                  insetPadding: EdgeInsets.zero,
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  title: Text(
                    isReadyToInstall
                        ? l10n.updateReadyDialogTitle(info.version.display)
                        : l10n.updateDialogTitle(info.version.display),
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Chip(
                              avatar: const Icon(
                                Icons.system_update_rounded,
                                size: 16,
                              ),
                              label: Text(
                                '${updateState.installedVersion.display} → ${info.version.display}',
                              ),
                            ),
                            if (sizeMb != null)
                              Chip(
                                avatar: const Icon(
                                  Icons.android_rounded,
                                  size: 16,
                                ),
                                label: Text('$sizeMb MB'),
                              ),
                          ],
                        ),
                        if (isReadyToInstall) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.tertiaryContainer,
                              borderRadius: PixelShapes.inputBorderRadius,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 20,
                                  color: colorScheme.onTertiaryContainer,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l10n.updateDownloadedReadyMessage,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onTertiaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          l10n.releaseNotesHeading,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          constraints: const BoxConstraints(maxHeight: 180),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerLow,
                            borderRadius: PixelShapes.inputBorderRadius,
                          ),
                          child: SingleChildScrollView(
                            child: Text(
                              info.releaseNotes.isNotEmpty
                                  ? info.releaseNotes
                                  : l10n.noReleaseNotesFallback,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ),
                        if (updateState.isDownloading) ...[
                          const SizedBox(height: 14),
                          ExpressiveWavyProgressIndicator(
                            value: updateState.downloadProgress,
                            animateWave: true,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.downloadingUpdateProgress(
                              percent,
                              downloadedMb,
                              totalMb,
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.downloadContinuesInBackgroundHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (updateState.needsInstallPermission) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              borderRadius: PixelShapes.inputBorderRadius,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  l10n.installPermissionRequiredMessage,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSecondaryContainer,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    ref
                                        .read(
                                          appUpdateControllerProvider.notifier,
                                        )
                                        .openInstallPermissionSettings();
                                  },
                                  icon: const Icon(
                                    Icons.security_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    l10n.openInstallPermissionSettingsButton,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (updateState.errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            updateState.errorMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  actions: updateState.isDownloading
                      ? [
                          TextButton(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              ref
                                  .read(appUpdateControllerProvider.notifier)
                                  .cancelDownload();
                              Navigator.of(context).pop();
                            },
                            child: Text(l10n.cancelDownloadButton),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              ref
                                  .read(appUpdateControllerProvider.notifier)
                                  .continueDownloadInBackground();
                              Navigator.of(context).pop();
                            },
                            icon: const Icon(
                              Icons.downloading_rounded,
                              size: 18,
                            ),
                            label: Text(l10n.continueInBackgroundButton),
                          ),
                        ]
                      : [
                          TextButton(
                            onPressed: () => launchUrl(
                              info.htmlUrl,
                              mode: LaunchMode.externalApplication,
                            ),
                            child: Text(l10n.openOnGitHubButton),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(
                              isReadyToInstall
                                  ? l10n.laterActionButton
                                  : l10n.cancel,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              if (hasDownloadedApk) {
                                ref
                                    .read(appUpdateControllerProvider.notifier)
                                    .retryInstallDownloadedApk();
                              } else {
                                ref
                                    .read(appUpdateControllerProvider.notifier)
                                    .downloadAndInstall();
                              }
                            },
                            icon: Icon(
                              hasDownloadedApk
                                  ? Icons.install_mobile_rounded
                                  : Icons.download_rounded,
                              size: 18,
                            ),
                            label: Text(
                              hasDownloadedApk
                                  ? l10n.installNowButton
                                  : l10n.downloadAndInstallButton,
                            ),
                          ),
                        ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
