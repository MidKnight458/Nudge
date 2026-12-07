import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/appointments/data/google_calendar_datasource.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:nudge/features/reminders/presentation/template_editor_sheet.dart';
import 'package:nudge/features/settings/presentation/widgets/settings_customization_sections.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:nudge/features/updates/presentation/widgets/app_update_dialog.dart';

/// Sections inside [SettingsScreen] that deep-links can scroll directly into.
enum SettingsSection {
  clientLabel,
  workers,
  services,
  schedule,
  nonWorkingDays,
}

/// Pixel Material 3 Expressive settings screen composed from shared
/// customization cards plus Nudge Calendar, templates, onboarding, and updates.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.initialSection});

  final SettingsSection? initialSection;

  static Future<void> push(
    BuildContext context, {
    SettingsSection? initialSection,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(initialSection: initialSection),
      ),
    );
  }

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final GlobalKey _workersKey = GlobalKey();
  final GlobalKey _servicesKey = GlobalKey();
  final GlobalKey _scheduleKey = GlobalKey();
  final GlobalKey _nonWorkingKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.initialSection != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToInitialSection();
      });
    }
  }

  void _scrollToInitialSection() {
    final targetContext = switch (widget.initialSection) {
      SettingsSection.workers => _workersKey.currentContext,
      SettingsSection.services => _servicesKey.currentContext,
      SettingsSection.schedule => _scheduleKey.currentContext,
      SettingsSection.nonWorkingDays => _nonWorkingKey.currentContext,
      _ => null,
    };
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          36 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const ClientLabelCustomizationCard(),
          const SizedBox(height: 14),
          ServicesCustomizationCard(key: _servicesKey),
          const SizedBox(height: 14),
          ScheduleCustomizationCard(key: _scheduleKey),
          const SizedBox(height: 14),
          MultiWorkerCustomizationCard(key: _workersKey),
          const SizedBox(height: 14),
          NonWorkingPeriodsCustomizationCard(key: _nonWorkingKey),
          const SizedBox(height: 14),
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
          Card(
            child: ListTile(
              shape: PixelShapes.cardShape,
              leading: CircleAvatar(
                backgroundColor: colorScheme.tertiaryContainer,
                foregroundColor: colorScheme.onTertiaryContainer,
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              title: Text(l10n.responseTemplateTitle),
              subtitle: Text(l10n.responseTemplateCardSubtitle),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                HapticFeedback.lightImpact();
                TemplateEditorSheet.show(context);
              },
            ),
          ),
          const SizedBox(height: 14),
          const _AppUpdatesSectionCard(),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              shape: PixelShapes.cardShape,
              leading: CircleAvatar(
                backgroundColor: colorScheme.secondaryContainer,
                foregroundColor: colorScheme.onSecondaryContainer,
                child: const Icon(Icons.auto_awesome_outlined),
              ),
              title: Text(l10n.replayOnboardingTitle),
              subtitle: Text(l10n.replayOnboardingSubtitle),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                HapticFeedback.lightImpact();
                OnboardingScreen.pushReplay(context);
              },
            ),
          ),
        ],
      ),
    );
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

class _AppUpdatesSectionCard extends ConsumerWidget {
  const _AppUpdatesSectionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final updateState = ref.watch(appUpdateControllerProvider);
    final available = updateState.availableUpdate;

    return SettingsSectionCard(
      icon: Icons.system_update_outlined,
      title: l10n.appUpdatesSectionTitle,
      subtitle: l10n.appUpdatesSectionSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.currentVersionLabel(
                    updateState.installedVersion.display,
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (available != null)
                Chip(
                  label: Text(available.version.display),
                  backgroundColor: colorScheme.tertiaryContainer,
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (updateState.checkedUpToDate && available == null) ...[
            const SizedBox(height: 6),
            Text(
              l10n.appUpToDateMessage,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.primary,
              ),
            ),
          ],
          if (updateState.errorMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              updateState.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (available != null)
                FilledButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    AppUpdateDialog.show(context);
                  },
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text(
                    l10n.updateDialogTitle(available.version.display),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: updateState.isChecking || updateState.isDownloading
                    ? null
                    : () async {
                        await HapticFeedback.lightImpact();
                        final hasUpdate = await ref
                            .read(appUpdateControllerProvider.notifier)
                            .checkForUpdate(silent: false);
                        if (hasUpdate && context.mounted) {
                          await AppUpdateDialog.show(context);
                        }
                      },
                icon: updateState.isChecking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  updateState.isChecking
                      ? l10n.checkingForUpdates
                      : l10n.checkForUpdatesButton,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
