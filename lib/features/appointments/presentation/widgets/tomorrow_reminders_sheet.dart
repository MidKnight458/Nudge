import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/contacts/presentation/widgets/normalize_contact_phone_dialog.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/domain/reminder_template.dart';
import 'package:nudge/features/reminders/presentation/send_message_template_sheet.dart';
import 'package:nudge/features/reminders/presentation/template_editor_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Expressive bottom sheet listing all appointments for tomorrow so the user
/// can dispatch WhatsApp confirmations using any template or undo accidental
/// confirmations.
class TomorrowRemindersSheet extends ConsumerStatefulWidget {
  const TomorrowRemindersSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showExpressiveGlassBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      wrapInContainer: false,
      builder: (_) => const TomorrowRemindersSheet(),
    );
  }

  @override
  ConsumerState<TomorrowRemindersSheet> createState() =>
      _TomorrowRemindersSheetState();
}

class _TomorrowRemindersSheetState
    extends ConsumerState<TomorrowRemindersSheet> {
  String? _selectedTemplateId;

  String _templateDisplayName(
    AppLocalizations l10n,
    ReminderTemplateEntity tpl,
  ) {
    if (!tpl.isBuiltIn) {
      return tpl.name;
    }
    return switch (tpl.id) {
      AppConstants.tomorrowTemplateId => l10n.builtInTemplateNameTomorrow,
      AppConstants.confirmationTemplateId =>
        l10n.builtInTemplateNameConfirmation,
      AppConstants.rescheduleTemplateId => l10n.builtInTemplateNameReschedule,
      AppConstants.followUpTemplateId => l10n.builtInTemplateNameFollowUp,
      AppConstants.thanksTemplateId => l10n.builtInTemplateNameThanks,
      AppConstants.cancellationPolicyTemplateId =>
        l10n.builtInTemplateNameCancellation,
      _ => tpl.name,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tomorrowAsync = ref.watch(tomorrowAppointmentsProvider);
    final prefs = ref.watch(appPreferencesProvider).valueOrNull;
    final templates =
        ref.watch(reminderTemplatesProvider).valueOrNull ??
        const <ReminderTemplateEntity>[];
    final activeTemplate =
        (_selectedTemplateId != null
            ? templates.where((t) => t.id == _selectedTemplateId).firstOrNull
            : null) ??
        ref.watch(defaultTemplateProvider);
    final templateBody =
        activeTemplate?.body ?? ref.watch(responseTemplateBodyProvider);
    final tomorrowDate = DateFormatters.tomorrowRange().start;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (BuildContext context, ScrollController scrollController) {
        return ExpressiveGlassSheetContainer(
          expand: true,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tomorrowSheetTitle,
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              DateFormatters.formatFullDate(tomorrowDate),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: l10n.editResponseTemplateTooltip,
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          TemplateEditorSheet.show(context);
                        },
                        icon: const Icon(Icons.edit_note_rounded),
                      ),
                    ],
                  ),
                ),
                if (templates.length > 1)
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: templates.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (BuildContext context, int i) {
                        final tpl = templates[i];
                        final selected = activeTemplate?.id == tpl.id;
                        return ChoiceChip(
                          label: Text(_templateDisplayName(l10n, tpl)),
                          selected: selected,
                          onSelected: (_) {
                            HapticFeedback.lightImpact();
                            setState(() => _selectedTemplateId = tpl.id);
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 6),
                Expanded(
                  child: tomorrowAsync.when(
                    loading: () =>
                        const Center(child: ExpressiveWavyCircularIndicator()),
                    error: (_, __) =>
                        Center(child: Text(l10n.tomorrowLoadError)),
                    data: (List<AppointmentEntity> appointments) {
                      if (appointments.isEmpty) {
                        return ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(24),
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.event_available_rounded,
                                      size: 48,
                                      color: colorScheme.primary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      l10n.noAppointmentsTomorrowTitle,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      l10n.noAppointmentsTomorrowBody,
                                      style: theme.textTheme.bodyMedium,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      }

                      final sentCount = appointments
                          .where((AppointmentEntity a) => a.reminderSent)
                          .length;
                      final total = appointments.length;
                      final progress = total == 0 ? 0.0 : sentCount / total;

                      return ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: appointments.length + 1,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (BuildContext context, int index) {
                          if (index == 0) {
                            return Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer.withValues(
                                  alpha: 0.55,
                                ),
                                borderRadius: PixelShapes.cardBorderRadius,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.send_rounded,
                                        size: 18,
                                        color: colorScheme.onPrimaryContainer,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          l10n.confirmationsProgress(
                                            sentCount,
                                            total,
                                          ),
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                color: colorScheme
                                                    .onPrimaryContainer,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  ExpressiveWavyProgressIndicator(
                                    value: progress,
                                    height: 12,
                                    strokeWidth: 4,
                                    trackColor: colorScheme.surface.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          final appointment = appointments[index - 1];
                          final assignedWorker =
                              (prefs != null && prefs.isMultiWorkerActive)
                              ? prefs.workerById(appointment.workerId)
                              : null;
                          return _TomorrowConfirmationItem(
                            appointment: appointment,
                            worker: assignedWorker,
                            onUnconfirmTap: () async {
                              await HapticFeedback.lightImpact();
                              await ref
                                  .read(appointmentsControllerProvider.notifier)
                                  .markReminderSent(
                                    appointment.id,
                                    sent: false,
                                  );
                            },
                            onMissingPhoneTap: () =>
                                NormalizeContactPhoneDialog.show(
                                  context,
                                  clientId: appointment.clientId,
                                  clientName: appointment.clientName,
                                  clientGoogleContactId:
                                      appointment.clientGoogleContactId,
                                  initialRawPhone: appointment.clientRawPhone,
                                  initialPhoneE164: appointment.clientPhoneE164,
                                  appointment: appointment,
                                  reminderTemplateBody: templateBody,
                                ),
                            onSendTap: () async {
                              await SendMessageTemplateSheet.showForAppointment(
                                context,
                                appointment: appointment,
                                workerName: assignedWorker?.name ?? '',
                                initialTemplateId: activeTemplate?.id,
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TomorrowConfirmationItem extends StatelessWidget {
  const _TomorrowConfirmationItem({
    required this.appointment,
    required this.onSendTap,
    required this.onUnconfirmTap,
    this.onMissingPhoneTap,
    this.worker,
  });

  final AppointmentEntity appointment;
  final VoidCallback onSendTap;
  final VoidCallback onUnconfirmTap;
  final VoidCallback? onMissingPhoneTap;
  final WorkerProfile? worker;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasPhone = appointment.hasValidWhatsAppPhone;
    final sent = appointment.reminderSent;

    return Card(
      color: sent
          ? colorScheme.tertiaryContainer.withValues(alpha: 0.35)
          : colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: sent
                  ? colorScheme.tertiaryContainer
                  : colorScheme.primaryContainer,
              foregroundColor: sent
                  ? colorScheme.onTertiaryContainer
                  : colorScheme.onPrimaryContainer,
              child: Icon(sent ? Icons.check_rounded : Icons.schedule_rounded),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appointment.clientName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${DateFormatters.formatTime(appointment.startTime)} · '
                    '${appointment.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (worker != null) ...[
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(worker!.colorValue),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            worker!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    hasPhone
                        ? PhoneSanitizer.formatForDisplay(
                            appointment.clientPhoneE164,
                          )
                        : l10n.noValidPhone,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: hasPhone
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (sent)
              IconButton(
                tooltip: l10n.markAsUnconfirmed,
                onPressed: onUnconfirmTap,
                icon: const Icon(Icons.undo_rounded),
              ),
            if (!hasPhone)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.75,
                  ),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                onPressed: onMissingPhoneTap == null
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        onMissingPhoneTap!();
                      },
                icon: const Icon(Icons.comments_disabled_outlined, size: 18),
                label: Text(l10n.addPhoneAction),
              )
            else if (sent)
              FilledButton.tonalIcon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onSendTap();
                },
                icon: const Icon(Icons.done_all_rounded, size: 18),
                label: Text(l10n.sentButton),
              )
            else
              FilledButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onSendTap();
                },
                icon: const Icon(Icons.chat_rounded, size: 18),
                label: Text(l10n.sendButton),
              ),
          ],
        ),
      ),
    );
  }
}
