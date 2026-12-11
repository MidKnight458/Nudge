import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Calm, distinct card displaying a worker break ([ScheduleBreak]) inside the
/// Agenda timeline so rest/lunch windows never look like client appointments or
/// open booking gaps.
class BreakCard extends StatelessWidget {
  const BreakCard({
    super.key,
    required this.scheduleBreak,
    required this.onTap,
    this.worker,
    this.showAllWorkersBadge = false,
  });

  final ScheduleBreak scheduleBreak;
  final VoidCallback onTap;
  final WorkerProfile? worker;
  final bool showAllWorkersBadge;

  String _formatTimeRange() {
    final start = ScheduleConfig.formatMinutesOfDay(scheduleBreak.startMinutes);
    final end = scheduleBreak.endMinutes >= 24 * 60
        ? '24:00'
        : ScheduleConfig.formatMinutesOfDay(scheduleBreak.endMinutes);
    return '$start - $end';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accentColor = worker != null
        ? Color(worker!.colorValue)
        : colorScheme.secondary;
    final displayLabel = l10n.breakDisplayLabel(scheduleBreak);
    final timeRange = _formatTimeRange();
    final recurrenceLabel = l10n.formatBreakRecurrence(scheduleBreak);

    return Semantics(
      button: true,
      label: '$timeRange, $displayLabel, $recurrenceLabel',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: PixelShapes.cardBorderRadius,
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        child: Material(
          color: colorScheme.secondaryContainer.withValues(alpha: 0.48),
          borderRadius: PixelShapes.cardBorderRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: PixelShapes.cardBorderRadius,
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: PixelShapes.pillBorderRadius,
                    ),
                  ),
                  const SizedBox(width: 12),
                  ExpressiveIconBadge(
                    icon: Icons.free_breakfast_rounded,
                    backgroundColor: worker != null
                        ? accentColor.withValues(alpha: 0.18)
                        : colorScheme.secondaryContainer,
                    foregroundColor: worker != null
                        ? accentColor
                        : colorScheme.onSecondaryContainer,
                    size: 38,
                    iconSize: 18,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surface.withValues(
                                  alpha: 0.85,
                                ),
                                borderRadius: PixelShapes.pillBorderRadius,
                              ),
                              child: Text(
                                timeRange,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSurface,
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
                                  color: accentColor.withValues(alpha: 0.15),
                                  borderRadius: PixelShapes.pillBorderRadius,
                                  border: Border.all(
                                    color: accentColor.withValues(alpha: 0.42),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: accentColor,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      worker!.name,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              )
                            else if (showAllWorkersBadge)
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
                                  l10n.allWorkersBreakOption,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          displayLabel,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          recurrenceLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
