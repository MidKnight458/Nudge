import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/clients/presentation/screens/client_detail_screen.dart';
import 'package:nudge/features/contacts/presentation/widgets/normalize_contact_phone_dialog.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/presentation/send_message_template_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Expressive modal bottom sheet presenting complete appointment metadata,
/// booking history timestamps, client link, confirmation status, and actions.
class AppointmentDetailSheet extends ConsumerWidget {
  const AppointmentDetailSheet({super.key, required this.appointment});

  final AppointmentEntity appointment;

  /// Displays appointment details and returns the current [AppointmentEntity]
  /// when the user chooses to open the editor.
  static Future<AppointmentEntity?> show(
    BuildContext context, {
    required AppointmentEntity appointment,
  }) {
    return showExpressiveGlassBottomSheet<AppointmentEntity?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AppointmentDetailSheet(appointment: appointment),
    );
  }

  AppointmentEntity _resolveLatest(List<AppointmentEntity>? active) {
    if (active == null) {
      return appointment;
    }
    for (final item in active) {
      if (item.id == appointment.id) {
        return item;
      }
    }
    return appointment;
  }

  Future<void> _sendWhatsAppReminder(
    BuildContext context,
    WidgetRef ref,
    AppointmentEntity current,
  ) async {
    final prefs = ref.read(appPreferencesProvider).valueOrNull;
    final workerName = (prefs != null && prefs.isMultiWorkerActive)
        ? (prefs.workerById(current.workerId)?.name ?? '')
        : '';
    await SendMessageTemplateSheet.showForAppointment(
      context,
      appointment: current,
      workerName: workerName,
    );
  }

  Future<void> _toggleConfirmation(
    BuildContext context,
    WidgetRef ref,
    AppointmentEntity current,
  ) async {
    await HapticFeedback.lightImpact();
    await ref
        .read(appointmentsControllerProvider.notifier)
        .markReminderSent(current.id, sent: !current.reminderSent);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final activeAsync = ref.watch(allActiveAppointmentsProvider);
    final current = _resolveLatest(activeAsync.valueOrNull);
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final isMultiWorker = prefs.isMultiWorkerActive;
    final worker = isMultiWorker ? prefs.workerById(current.workerId) : null;
    final hasPhone = current.hasValidWhatsAppPhone;
    final isPast = current.endTime.toLocal().isBefore(DateTime.now());
    final durationMinutes = current.endTime
        .difference(current.startTime)
        .inMinutes
        .clamp(0, 24 * 60);
    final bookedDiffersFromEdited =
        current.lastModified.difference(current.bookedAt).inMinutes.abs() >= 1;
    final bookedSubtitle = bookedDiffersFromEdited
        ? l10n.lastEditedLegend(
            DateFormatters.formatShortDateTime(current.lastModified),
          )
        : l10n.bookedOnLabel;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.appointmentDetailsTitle,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              current.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _DetailStatusBadge(
                  icon: isPast ? Icons.history_rounded : Icons.upcoming_rounded,
                  label: isPast
                      ? l10n.completedStatusBadge
                      : l10n.upcomingStatusBadge,
                  backgroundColor: isPast
                      ? colorScheme.surfaceContainerHighest
                      : colorScheme.primaryContainer,
                  foregroundColor: isPast
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onPrimaryContainer,
                ),
                _DetailStatusBadge(
                  icon: current.reminderSent
                      ? Icons.done_all_rounded
                      : Icons.schedule_rounded,
                  label: current.reminderSent
                      ? l10n.confirmedBadge
                      : l10n.pendingConfirmationBadge,
                  backgroundColor: current.reminderSent
                      ? colorScheme.tertiaryContainer
                      : colorScheme.surfaceContainerHighest,
                  foregroundColor: current.reminderSent
                      ? colorScheme.onTertiaryContainer
                      : colorScheme.onSurfaceVariant,
                ),
                if (worker != null)
                  _WorkerChipBadge(worker: worker)
                else if (isMultiWorker)
                  _DetailStatusBadge(
                    icon: Icons.person_off_outlined,
                    label: l10n.unassignedWorkerLabel,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
                if (current.syncStatus.isPending)
                  _DetailStatusBadge(
                    icon: Icons.cloud_upload_outlined,
                    label: l10n.pendingSyncTooltip,
                    backgroundColor: colorScheme.secondaryContainer,
                    foregroundColor: colorScheme.onSecondaryContainer,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ExpressiveGroupedSection(
              children: [
                ListTile(
                  leading: ExpressiveIconBadge(
                    icon: Icons.event_rounded,
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.onPrimaryContainer,
                  ),
                  title: Text(
                    '${DateFormatters.formatFullDate(current.startTime)}, '
                    '${current.startTime.toLocal().year}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '${DateFormatters.formatTimeRange(current.startTime, current.endTime)}'
                    ' · ${l10n.durationSummary(durationMinutes)}',
                  ),
                ),
                ListTile(
                  leading: ExpressiveIconBadge(
                    icon: Icons.edit_calendar_rounded,
                    backgroundColor: colorScheme.secondaryContainer,
                    foregroundColor: colorScheme.onSecondaryContainer,
                  ),
                  title: Text(
                    DateFormatters.formatShortDateTime(current.bookedAt),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(bookedSubtitle),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ExpressiveGroupedSection(
              children: [
                ListTile(
                  leading: ExpressiveIconBadge(
                    icon: Icons.person_rounded,
                    backgroundColor: colorScheme.tertiaryContainer,
                    foregroundColor: colorScheme.onTertiaryContainer,
                  ),
                  title: Text(
                    current.clientName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    hasPhone
                        ? PhoneSanitizer.formatForDisplay(
                            current.clientPhoneE164,
                          )
                        : l10n.noPhone,
                  ),
                  trailing: Tooltip(
                    message: l10n.viewClientProfileAction(
                      prefs.clientLabelSingular.toLowerCase(),
                    ),
                    child: const Icon(Icons.chevron_right_rounded),
                  ),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    ClientDetailScreen.push(context, current.clientId);
                  },
                ),
              ],
            ),
            if (current.notes != null && current.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              ExpressiveGroupedSection(
                children: [
                  ListTile(
                    leading: ExpressiveIconBadge(
                      icon: Icons.notes_rounded,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      foregroundColor: colorScheme.onSurfaceVariant,
                    ),
                    title: Text(
                      l10n.notesSectionLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(current.notes!.trim()),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            if (hasPhone)
              FilledButton.tonalIcon(
                onPressed: () => _sendWhatsAppReminder(context, ref, current),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: Text(l10n.sendWhatsAppTooltip),
              )
            else
              OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  NormalizeContactPhoneDialog.show(
                    context,
                    clientId: current.clientId,
                    clientName: current.clientName,
                    clientGoogleContactId: current.clientGoogleContactId,
                    initialRawPhone: current.clientRawPhone,
                    initialPhoneE164: current.clientPhoneE164,
                    appointment: current,
                    reminderTemplateBody: ref.read(
                      responseTemplateBodyProvider,
                    ),
                  );
                },
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(l10n.addPhoneAction),
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _toggleConfirmation(context, ref, current),
              icon: Icon(
                current.reminderSent
                    ? Icons.undo_rounded
                    : Icons.done_all_rounded,
              ),
              label: Text(
                current.reminderSent
                    ? l10n.markAsUnconfirmed
                    : l10n.confirmAppointmentAction,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).pop(current);
              },
              icon: const Icon(Icons.edit_rounded),
              label: Text(l10n.editAppointmentAction),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailStatusBadge extends StatelessWidget {
  const _DetailStatusBadge({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: PixelShapes.pillBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: foregroundColor, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _WorkerChipBadge extends StatelessWidget {
  const _WorkerChipBadge({required this.worker});

  final WorkerProfile worker;

  @override
  Widget build(BuildContext context) {
    final workerColor = Color(worker.colorValue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: workerColor.withValues(alpha: 0.16),
        borderRadius: PixelShapes.pillBorderRadius,
        border: Border.all(color: workerColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: workerColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            worker.name,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
