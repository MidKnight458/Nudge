import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/appearance_controller.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/appointments/data/google_calendar_datasource.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/clients/data/clients_repository.dart';
import 'package:nudge/features/clients/data/google_drive_files_datasource.dart';
import 'package:nudge/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:nudge/features/reminders/presentation/template_editor_sheet.dart';
import 'package:nudge/features/security/presentation/security_controller.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:url_launcher/url_launcher.dart';

/// Sections inside Settings that open into dedicated sub-screens.
enum SettingsSection {
  clientLabel,
  workers,
  services,
  schedule,
  nonWorkingDays,
  integrations,
  personalization,
  security,
  widgets,
  webCompanion,
  support,
  updates,
}

/// Clean Pixel Material 3 Settings hub listing each configuration category and
/// pushing a focused detail screen when tapped.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.initialSection});

  final SettingsSection? initialSection;

  static Future<void> push(
    BuildContext context, {
    SettingsSection? initialSection,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => initialSection != null
            ? SettingsSectionDetailScreen(section: initialSection)
            : const SettingsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (initialSection != null) {
      return SettingsSectionDetailScreen(section: initialSection!);
    }

    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final updateState = ref.watch(appUpdateControllerProvider);
    final availableUpdate = updateState.availableUpdate;
    final appearance = ref.watch(appearanceControllerProvider);
    final security = ref.watch(securityLockControllerProvider).prefs;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.settingsTitle),
            if (security.supporterBadgeEnabled) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer,
                  borderRadius: PixelShapes.pillBorderRadius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.workspace_premium_rounded,
                      size: 13,
                      color: colorScheme.onTertiaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.supporterBadgeLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onTertiaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final horizontalPadding = PixelShapes.centeredHorizontalPadding(
            constraints.maxWidth,
          );
          return ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8,
              horizontalPadding,
              36 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _SettingsGroupHeading(label: l10n.settingsGroupWorkspace),
              ExpressiveGroupedSection(
                children: [
                  _SettingsHubTile(
                    icon: Icons.badge_outlined,
                    iconBackground: colorScheme.primaryContainer,
                    iconColor: colorScheme.onPrimaryContainer,
                    title: l10n.contactTypeSectionTitle,
                    subtitle: prefs.clientLabelPlural,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.clientLabel,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.work_outline_rounded,
                    iconBackground: colorScheme.secondaryContainer,
                    iconColor: colorScheme.onSecondaryContainer,
                    title: l10n.servicesSectionTitle,
                    subtitle: prefs.services.isEmpty
                        ? l10n.settingsNoServicesSummary
                        : l10n.settingsServicesCountSummary(
                            prefs.services.length,
                          ),
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.services,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.schedule_rounded,
                    iconBackground: colorScheme.tertiaryContainer,
                    iconColor: colorScheme.onTertiaryContainer,
                    title: l10n.schedulesSectionTitle,
                    subtitle: () {
                      final base = prefs.schedule.hasConfiguredSlots
                          ? l10n.settingsScheduleSummary(
                              prefs.schedule.slotMinutesFromMidnight.length,
                              prefs.schedule.defaultSlotDurationMinutes,
                            )
                          : l10n.settingsFreeScheduleSummary;
                      if (prefs.schedule.breaks.isEmpty) {
                        return base;
                      }
                      return '$base · ${l10n.breaksCountSummary(prefs.schedule.breaks.length)}';
                    }(),
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.schedule,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.groups_outlined,
                    iconBackground: colorScheme.primaryContainer,
                    iconColor: colorScheme.onPrimaryContainer,
                    title: l10n.multiWorkerSectionTitle,
                    subtitle: prefs.isMultiWorkerActive
                        ? l10n.settingsMultiWorkerActiveSummary(
                            prefs.workers.length,
                          )
                        : l10n.settingsSoloModeSummary,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.workers,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.beach_access_outlined,
                    iconBackground: colorScheme.secondaryContainer,
                    iconColor: colorScheme.onSecondaryContainer,
                    title: l10n.nonWorkingSectionTitle,
                    subtitle: prefs.nonWorkingPeriods.isEmpty
                        ? l10n.settingsNoNonWorkingSummary
                        : l10n.settingsNonWorkingCountSummary(
                            prefs.nonWorkingPeriods.length,
                          ),
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.nonWorkingDays,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _SettingsGroupHeading(label: l10n.settingsGroupIntegrations),
              ExpressiveGroupedSection(
                children: [
                  _SettingsHubTile(
                    icon: Icons.cloud_sync_outlined,
                    iconBackground: colorScheme.primaryContainer,
                    iconColor: colorScheme.onPrimaryContainer,
                    title: l10n.settingsIntegrationsTileTitle,
                    subtitle: l10n.settingsIntegrationsTileSubtitle,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.integrations,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.chat_bubble_outline_rounded,
                    iconBackground: colorScheme.tertiaryContainer,
                    iconColor: colorScheme.onTertiaryContainer,
                    title: l10n.templatesTitle,
                    subtitle: l10n.templatesSubtitle,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      TemplateEditorSheet.show(context);
                    },
                  ),
                  _SettingsHubTile(
                    icon: Icons.laptop_mac_rounded,
                    iconBackground: colorScheme.secondaryContainer,
                    iconColor: colorScheme.onSecondaryContainer,
                    title: l10n.webCompanionSectionTitle,
                    subtitle: l10n.webCompanionSectionSubtitle,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.webCompanion,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _SettingsGroupHeading(label: l10n.settingsGroupApp),
              ExpressiveGroupedSection(
                children: [
                  _SettingsHubTile(
                    icon: Icons.palette_outlined,
                    iconBackground: colorScheme.primaryContainer,
                    iconColor: colorScheme.onPrimaryContainer,
                    title: l10n.personalizationSectionTitle,
                    subtitle: l10n.personalizationSummary(appearance),
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.personalization,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.lock_outline_rounded,
                    iconBackground: colorScheme.secondaryContainer,
                    iconColor: colorScheme.onSecondaryContainer,
                    title: l10n.securitySectionTitle,
                    subtitle: security.biometricLockEnabled
                        ? '${l10n.securityEnabledShort} · '
                              '${security.confirmationMode.requiresConfirmation ? l10n.biometricConfirmShort : l10n.biometricInstantShort}'
                        : l10n.securityDisabledShort,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.security,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.widgets_outlined,
                    iconBackground: colorScheme.tertiaryContainer,
                    iconColor: colorScheme.onTertiaryContainer,
                    title: l10n.widgetsSectionTitle,
                    subtitle: l10n.widgetsSectionSubtitle,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.widgets,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.favorite_outline_rounded,
                    iconBackground: security.supporterBadgeEnabled
                        ? colorScheme.tertiaryContainer
                        : colorScheme.secondaryContainer,
                    iconColor: security.supporterBadgeEnabled
                        ? colorScheme.onTertiaryContainer
                        : colorScheme.onSecondaryContainer,
                    title: l10n.supporterSectionTitle,
                    subtitle: security.supporterBadgeEnabled
                        ? l10n.supporterActiveSummary
                        : l10n.supporterOptionalSummary,
                    trailingBadge: security.supporterBadgeEnabled
                        ? l10n.supporterBadgeLabel
                        : null,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.support,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.system_update_outlined,
                    iconBackground: availableUpdate != null
                        ? (updateState.isReadyToInstall
                              ? colorScheme.tertiaryContainer
                              : colorScheme.secondaryContainer)
                        : colorScheme.surfaceContainerHighest,
                    iconColor: availableUpdate != null
                        ? (updateState.isReadyToInstall
                              ? colorScheme.onTertiaryContainer
                              : colorScheme.onSecondaryContainer)
                        : colorScheme.onSurfaceVariant,
                    title: l10n.appUpdatesSectionTitle,
                    subtitle: () {
                      if (updateState.isDownloading &&
                          availableUpdate != null) {
                        return l10n.downloadingUpdateBannerTitle(
                          availableUpdate.version.display,
                          updateState.downloadPercent,
                        );
                      }
                      if (updateState.isReadyToInstall &&
                          availableUpdate != null) {
                        return l10n.settingsUpdateReadySummary(
                          availableUpdate.version.display,
                        );
                      }
                      if (availableUpdate != null) {
                        return l10n.settingsUpdateAvailableSummary(
                          availableUpdate.version.display,
                        );
                      }
                      final baseVersion = l10n.currentVersionLabel(
                        updateState.installedVersion.display,
                      );
                      if (updateState.autoDownloadEnabled) {
                        return '$baseVersion · ${l10n.autoUpdatesShortLabel}';
                      }
                      return baseVersion;
                    }(),
                    trailingBadge: updateState.isDownloading
                        ? '${updateState.downloadPercent}%'
                        : availableUpdate?.version.display,
                    onTap: () => SettingsSectionDetailScreen.push(
                      context,
                      SettingsSection.updates,
                    ),
                  ),
                  _SettingsHubTile(
                    icon: Icons.auto_awesome_outlined,
                    iconBackground: colorScheme.secondaryContainer,
                    iconColor: colorScheme.onSecondaryContainer,
                    title: l10n.replayOnboardingTitle,
                    subtitle: l10n.replayOnboardingSubtitle,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      OnboardingScreen.pushReplay(context);
                    },
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SettingsGroupHeading extends StatelessWidget {
  const _SettingsGroupHeading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Text(
        label,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SettingsHubTile extends StatelessWidget {
  const _SettingsHubTile({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingBadge,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? trailingBadge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: ExpressiveIconBadge(
        icon: icon,
        backgroundColor: iconBackground,
        foregroundColor: iconColor,
      ),
      title: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingBadge != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer,
                borderRadius: PixelShapes.pillBorderRadius,
              ),
              child: Text(
                trailingBadge!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onTertiaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
    );
  }
}

/// Focused sub-screen displaying all settings and actions for a single
/// [SettingsSection] chosen from the hub or deep-linked from other screens.
class SettingsSectionDetailScreen extends ConsumerStatefulWidget {
  const SettingsSectionDetailScreen({super.key, required this.section});

  final SettingsSection section;

  static Future<void> push(BuildContext context, SettingsSection section) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsSectionDetailScreen(section: section),
      ),
    );
  }

  @override
  ConsumerState<SettingsSectionDetailScreen> createState() =>
      _SettingsSectionDetailScreenState();
}

class _SettingsSectionDetailScreenState
    extends ConsumerState<SettingsSectionDetailScreen> {
  bool _isSyncingDrive = false;

  String _titleForSection(AppLocalizations l10n) {
    return switch (widget.section) {
      SettingsSection.clientLabel => l10n.contactTypeSectionTitle,
      SettingsSection.workers => l10n.multiWorkerSectionTitle,
      SettingsSection.services => l10n.servicesSectionTitle,
      SettingsSection.schedule => l10n.schedulesSectionTitle,
      SettingsSection.nonWorkingDays => l10n.nonWorkingSectionTitle,
      SettingsSection.integrations => l10n.settingsIntegrationsTileTitle,
      SettingsSection.personalization => l10n.personalizationSectionTitle,
      SettingsSection.security => l10n.securitySectionTitle,
      SettingsSection.widgets => l10n.widgetsSectionTitle,
      SettingsSection.webCompanion => l10n.webCompanionSectionTitle,
      SettingsSection.support => l10n.supporterSectionTitle,
      SettingsSection.updates => l10n.appUpdatesSectionTitle,
    };
  }

  Widget _buildBody(AppLocalizations l10n, AppPreferencesEntity prefs) {
    return switch (widget.section) {
      SettingsSection.clientLabel => const ClientLabelCustomizationCard(),
      SettingsSection.workers => const MultiWorkerCustomizationCard(),
      SettingsSection.services => const ServicesCustomizationCard(),
      SettingsSection.schedule => const ScheduleCustomizationCard(),
      SettingsSection.nonWorkingDays =>
        const NonWorkingPeriodsCustomizationCard(),
      SettingsSection.personalization => const AppearanceCustomizationCard(),
      SettingsSection.security => const SecurityCustomizationCard(),
      SettingsSection.widgets => const WidgetsCustomizationCard(),
      SettingsSection.webCompanion => const WebCompanionCard(),
      SettingsSection.support => const SupporterBadgeCard(),
      SettingsSection.updates => const AppUpdatesCustomizationCard(),
      SettingsSection.integrations => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsSectionCard(
            icon: Icons.calendar_month_outlined,
            title: l10n.nudgeCalendarSectionTitle,
            subtitle: l10n.nudgeCalendarSectionSubtitle,
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _shareNudgeCalendar,
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: Text(l10n.shareWithAnotherAccountButton),
                ),
                OutlinedButton.icon(
                  onPressed: _verifyNudgeCalendar,
                  icon: const Icon(Icons.event_available_outlined, size: 18),
                  label: Text(l10n.verifyCalendarButton),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SettingsSectionCard(
            icon: Icons.folder_copy_outlined,
            title: l10n.driveIntegrationsSectionTitle,
            subtitle: l10n.driveIntegrationsSectionSubtitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    borderRadius: PixelShapes.inputBorderRadius,
                  ),
                  child: Text(
                    l10n.driveHierarchyHint(
                      prefs.clientLabelPlural,
                      l10n.workerFolderLabel,
                    ),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _isSyncingDrive
                          ? null
                          : () => _syncAllDriveFolders(prefs),
                      icon: _isSyncingDrive
                          ? const ExpressiveWavyCircularIndicator.compact(
                              size: 18,
                            )
                          : const Icon(Icons.sync_rounded, size: 18),
                      label: Text(l10n.syncAllDriveFoldersButton),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openRootDriveFolder,
                      icon: const Icon(Icons.folder_open_outlined, size: 18),
                      label: Text(l10n.openNudgeDriveRootButton),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );

    return Scaffold(
      appBar: AppBar(title: Text(_titleForSection(l10n))),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final horizontalPadding = PixelShapes.centeredHorizontalPadding(
            constraints.maxWidth,
          );
          return ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8,
              horizontalPadding,
              36 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [_buildBody(l10n, prefs)],
          );
        },
      ),
    );
  }

  Future<void> _syncAllDriveFolders(AppPreferencesEntity prefs) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    if (!ref.read(authControllerProvider).isSignedIn) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.signInToSyncSkipped)));
      return;
    }

    setState(() => _isSyncingDrive = true);
    try {
      await ref
          .read(googleDriveFilesDatasourceProvider)
          .ensureRootFolder(requestScopeIfNeeded: true);
      final clientChanges = await ref
          .read(clientsRepositoryProvider)
          .syncWithCloud(requestScopeIfNeeded: true);
      final workerChanges = await ref
          .read(workerAttachmentsRepositoryProvider)
          .syncWithCloud(workers: prefs.workers, requestScopeIfNeeded: true);
      final total = clientChanges + workerChanges;
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            total > 0
                ? l10n.driveFilesSyncedMessage(total)
                : l10n.driveAlreadyUpToDateMessage,
          ),
        ),
      );
    } on DriveSyncUnavailableException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.driveFolderSyncError)));
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncingDrive = false);
      }
    }
  }

  Future<void> _openRootDriveFolder() async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    if (!ref.read(authControllerProvider).isSignedIn) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.signInToSyncSkipped)));
      return;
    }
    try {
      final folderId = await ref
          .read(googleDriveFilesDatasourceProvider)
          .ensureRootFolder(requestScopeIfNeeded: true);
      final uri = Uri.https('drive.google.com', '/drive/folders/$folderId');
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.driveOpenFolderError)));
      }
    } on DriveSyncUnavailableException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.driveOpenFolderError)));
      }
    }
  }

  Future<void> _verifyNudgeCalendar() async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    if (!ref.read(authControllerProvider).isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.connectAccountToVerifyCalendar)),
      );
      return;
    }
    try {
      await ref
          .read(googleCalendarDatasourceProvider)
          .ensureNudgeCalendar(requestScopeIfNeeded: true);
      final result = await ref
          .read(syncControllerProvider.notifier)
          .syncNow(silent: false);
      if (mounted) {
        final message = result.hasError
            ? result.errorMessage!
            : (result.calendarBackfilled > 0
                  ? l10n.calendarVerifiedBackfilled(result.calendarBackfilled)
                  : l10n.calendarVerifiedAllUpToDate);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } on CalendarAuthUnavailableException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.calendarPermissionNeededToVerify)),
        );
      }
    } on calendar.DetailedApiRequestError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.calendarVerifyHttpError(error.status))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.calendarVerifyError)));
      }
    }
  }

  Future<void> _shareNudgeCalendar() async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    if (!ref.read(authControllerProvider).isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.connectAccountToShareCalendar)),
      );
      return;
    }

    final emailController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final recipientEmail = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.shareCalendarDialogTitle),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.shareCalendarDialogBody,
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: emailController,
                  autofocus: true,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: l10n.recipientEmailLabel,
                    hintText: l10n.recipientEmailHint,
                    prefixIcon: const Icon(Icons.alternate_email_rounded),
                  ),
                  validator: (String? value) {
                    if (value == null ||
                        !GoogleCalendarDatasourceImpl.isValidEmail(value)) {
                      return l10n.invalidEmailError;
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(emailController.text.trim());
                }
              },
              child: Text(l10n.share),
            ),
          ],
        );
      },
    );

    emailController.dispose();
    if (recipientEmail == null || !mounted) {
      return;
    }

    try {
      await ref
          .read(googleCalendarDatasourceProvider)
          .shareNudgeCalendarWithEmail(recipientEmail);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.calendarSharedSuccess(recipientEmail))),
        );
      }
    } on CalendarAuthUnavailableException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.calendarPermissionNeededToShare)),
        );
      }
    } on calendar.DetailedApiRequestError catch (error) {
      if (mounted) {
        final msg = error.status == 403
            ? l10n.calendarSharingForbiddenError
            : l10n.calendarShareHttpError(error.status);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.calendarShareGenericError)));
      }
    }
  }
}
