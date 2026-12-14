import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Expressive 20dp card displaying a scheduled appointment, confirmation status
/// (with quick tap-to-unconfirm when needed), and WhatsApp CTA.
class AppointmentCard extends StatelessWidget {
  const AppointmentCard({
    super.key,
    required this.appointment,
    required this.onTap,
    required this.onWhatsAppTap,
    this.onMissingPhoneTap,
    this.onUnconfirmTap,
    this.worker,
    this.showUnassignedBadge = false,
    this.borderRadius,
  });

  final AppointmentEntity appointment;
  final VoidCallback onTap;
  final VoidCallback onWhatsAppTap;
  final VoidCallback? onMissingPhoneTap;
  final VoidCallback? onUnconfirmTap;
  final WorkerProfile? worker;
  final bool showUnassignedBadge;
  final BorderRadius? borderRadius;

  /// Marks [appointment] as unconfirmed and presents a reversible SnackBar.
  static Future<void> unconfirmWithUndo(
    BuildContext context,
    WidgetRef ref,
    AppointmentEntity appointment,
  ) async {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(appointmentsControllerProvider.notifier);
    await HapticFeedback.lightImpact();
    await controller.markReminderSent(appointment.id, sent: false);
    if (!context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.markedAsUnconfirmedMessage),
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () {
            controller.markReminderSent(appointment.id, sent: true);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasPhone = appointment.hasValidWhatsAppPhone;
    final effectiveRadius = borderRadius ?? PixelShapes.cardBorderRadius;

    return Material(
      color: AppTheme.cardSurfaceColor(colorScheme),
      borderRadius: effectiveRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: effectiveRadius,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 64,
                decoration: BoxDecoration(
                  color: worker != null
                      ? Color(worker!.colorValue)
                      : (appointment.reminderSent
                            ? colorScheme.tertiary
                            : colorScheme.primary),
                  borderRadius: PixelShapes.pillBorderRadius,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: PixelShapes.pillBorderRadius,
                          ),
                          child: Text(
                            DateFormatters.formatTimeRange(
                              appointment.startTime,
                              appointment.endTime,
                            ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        if (worker != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Color(worker!.colorValue)
                                  .withValues(alpha: 0.16),
                              borderRadius: PixelShapes.pillBorderRadius,
                              border: Border.all(
                                color: Color(worker!.colorValue)
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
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
                                Text(
                                  worker!.name,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (showUnassignedBadge)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: PixelShapes.pillBorderRadius,
                            ),
                            child: Text(
                              l10n.unassignedWorkerLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (appointment.syncStatus.isPending)
                          Tooltip(
                            message: l10n.pendingSyncTooltip,
                            child: Icon(
                              Icons.cloud_upload_outlined,
                              size: 16,
                              color: colorScheme.secondary,
                            ),
                          ),
                        if (appointment.reminderSent)
                          Semantics(
                            button: onUnconfirmTap != null,
                            label: onUnconfirmTap != null
                                ? l10n.markAsUnconfirmed
                                : l10n.confirmedBadge,
                            child: Tooltip(
                              message: onUnconfirmTap != null
                                  ? l10n.markAsUnconfirmed
                                  : l10n.confirmedBadge,
                              child: Material(
                                color: colorScheme.tertiaryContainer,
                                borderRadius: PixelShapes.pillBorderRadius,
                                child: InkWell(
                                  borderRadius: PixelShapes.pillBorderRadius,
                                  onTap: onUnconfirmTap,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.done_all_rounded,
                                          size: 13,
                                          color:
                                              colorScheme.onTertiaryContainer,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          l10n.confirmedBadge,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: colorScheme
                                                    .onTertiaryContainer,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        if (onUnconfirmTap != null) ...[
                                          const SizedBox(width: 3),
                                          Icon(
                                            Icons.close_rounded,
                                            size: 13,
                                            color:
                                                colorScheme.onTertiaryContainer,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      appointment.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            hasPhone
                                ? '${appointment.clientName} · '
                                      '${PhoneSanitizer.formatForDisplay(appointment.clientPhoneE164)}'
                                : '${appointment.clientName} · ${l10n.noPhone}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    if (appointment.notes != null &&
                        appointment.notes!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        appointment.notes!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!hasPhone)
                IconButton.filledTonal(
                  key: ValueKey<String>(
                    'appointment_missing_phone_btn_${appointment.id}',
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.72),
                    foregroundColor: colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.55,
                    ),
                    side: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: PixelShapes.squircleIconBorderRadius,
                    ),
                  ),
                  tooltip: l10n.reminderDisabledNoPhoneHint,
                  onPressed: onMissingPhoneTap != null
                      ? () {
                          HapticFeedback.lightImpact();
                          onMissingPhoneTap!();
                        }
                      : null,
                  icon: const Icon(Icons.comments_disabled_outlined),
                )
              else if (appointment.reminderSent)
                IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    backgroundColor: colorScheme.tertiaryContainer,
                    foregroundColor: colorScheme.onTertiaryContainer,
                    shape: const RoundedRectangleBorder(
                      borderRadius: PixelShapes.squircleIconBorderRadius,
                    ),
                  ),
                  tooltip: l10n.sendWhatsAppTooltip,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onWhatsAppTap();
                  },
                  icon: const Icon(Icons.mark_chat_read_outlined),
                )
              else
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.onPrimaryContainer,
                  ),
                  tooltip: l10n.sendWhatsAppTooltip,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onWhatsAppTap();
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
