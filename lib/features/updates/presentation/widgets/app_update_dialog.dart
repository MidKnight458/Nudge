import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:url_launcher/url_launcher.dart';

/// Material 3 Expressive dialog displaying GitHub Release notes, download
/// progress, unknown-apps permission guidance, and APK install trigger.
class AppUpdateDialog extends ConsumerWidget {
  const AppUpdateDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AppUpdateDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final updateState = ref.watch(appUpdateControllerProvider);
    final info = updateState.availableUpdate;

    if (info == null) {
      return AlertDialog(
        title: Text(l10n.appUpdatesSectionTitle),
        content: Text(l10n.appUpToDateMessage),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.readyLabel),
          ),
        ],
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
    final percent = ((updateState.downloadProgress ?? 0) * 100).round().clamp(
      0,
      100,
    );
    final hasDownloadedApk = updateState.downloadedApkPath != null;

    return AlertDialog(
      title: Text(l10n.updateDialogTitle(info.version.display)),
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
                  avatar: const Icon(Icons.system_update_rounded, size: 16),
                  label: Text(
                    '${updateState.installedVersion.display} → ${info.version.display}',
                  ),
                ),
                if (sizeMb != null)
                  Chip(
                    avatar: const Icon(Icons.android_rounded, size: 16),
                    label: Text('$sizeMb MB'),
                  ),
              ],
            ),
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
              LinearProgressIndicator(
                value: updateState.downloadProgress,
                minHeight: 6,
                borderRadius: PixelShapes.pillBorderRadius,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.downloadingUpdateProgress(percent, downloadedMb, totalMb),
                style: theme.textTheme.labelSmall?.copyWith(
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
                            .read(appUpdateControllerProvider.notifier)
                            .openInstallPermissionSettings();
                      },
                      icon: const Icon(Icons.security_rounded, size: 18),
                      label: Text(l10n.openInstallPermissionSettingsButton),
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
      actions: [
        TextButton(
          onPressed: updateState.isDownloading
              ? null
              : () => launchUrl(
                  info.htmlUrl,
                  mode: LaunchMode.externalApplication,
                ),
          child: Text(l10n.openOnGitHubButton),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          onPressed: updateState.isDownloading
              ? null
              : () {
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
    );
  }
}
