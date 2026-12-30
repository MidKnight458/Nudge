import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Custom Pixel M3 Expressive month calendar dialog showing grayed-out
/// vacations/non-working days (still selectable) and per-worker colored dots.
class NudgeMonthCalendarDialog extends ConsumerStatefulWidget {
  const NudgeMonthCalendarDialog({
    super.key,
    required this.initialDate,
    this.workerFilterId,
  });

  final DateTime initialDate;
  final String? workerFilterId;

  static Future<DateTime?> show(
    BuildContext context, {
    required DateTime initialDate,
    String? workerFilterId,
  }) {
    return showExpressiveGlassDialog<DateTime>(
      context: context,
      builder: (_) => NudgeMonthCalendarDialog(
        initialDate: initialDate,
        workerFilterId: workerFilterId,
      ),
    );
  }

  @override
  ConsumerState<NudgeMonthCalendarDialog> createState() =>
      _NudgeMonthCalendarDialogState();
}

class _NudgeMonthCalendarDialogState
    extends ConsumerState<NudgeMonthCalendarDialog> {
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    final local = DateFormatters.startOfDay(widget.initialDate);
    _displayedMonth = DateTime(local.year, local.month, 1);
  }

  void _stepMonth(int delta) {
    HapticFeedback.lightImpact();
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final today = DateFormatters.startOfDay(DateTime.now());
    final selectedDay = DateFormatters.startOfDay(widget.initialDate);
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final monthAppointments =
        ref.watch(appointmentsForMonthProvider(_displayedMonth)).valueOrNull ??
        const <AppointmentEntity>[];

    final isMultiWorker = prefs.isMultiWorkerActive;
    final activeFilter =
        (isMultiWorker &&
            widget.workerFilterId != null &&
            prefs.workerById(widget.workerFilterId) != null)
        ? widget.workerFilterId
        : null;

    final dayDotColors = _buildDayDotColors(
      appointments: monthAppointments,
      prefs: prefs,
      workerFilterId: activeFilter,
      fallbackColor: colorScheme.tertiary,
    );

    final firstOfMonth = _displayedMonth;
    final leadingDays = firstOfMonth.weekday - 1; // Monday = 1 -> 0
    final daysInMonth = DateTime(
      firstOfMonth.year,
      firstOfMonth.month + 1,
      0,
    ).day;
    final totalCells = ((leadingDays + daysInMonth + 6) ~/ 7) * 7;
    final gridStart = DateTime(
      firstOfMonth.year,
      firstOfMonth.month,
      1 - leadingDays,
    );

    final cells = List<DateTime>.generate(
      totalCells,
      (int i) => DateTime(gridStart.year, gridStart.month, gridStart.day + i),
      growable: false,
    );
    final hasAnyNonWorkingInGrid =
        prefs.nonWorkingPeriods.isNotEmpty || cells.any(prefs.isNonWorkingDay);

    final weekdayLabels = List<String>.generate(
      7,
      (int i) => DateFormatters.formatWeekdayShort(DateTime(2024, 1, 1 + i)),
      growable: false,
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: PixelShapes.dialogShape,
      child: ExpressiveGlassDialogFrame(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.previousPeriodTooltip,
                      onPressed: () => _stepMonth(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        DateFormatters.formatMonthYear(_displayedMonth),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.nextPeriodTooltip,
                      onPressed: () => _stepMonth(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final label in weekdayLabels)
                      Expanded(
                        child: Center(
                          child: Text(
                            label,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.92,
                  ),
                  itemCount: cells.length,
                  itemBuilder: (BuildContext context, int index) {
                    final day = cells[index];
                    final inMonth = day.month == _displayedMonth.month;
                    final isSelected = DateFormatters.isSameDay(
                      day,
                      selectedDay,
                    );
                    final isToday = DateFormatters.isSameDay(day, today);
                    final isNonWorking = prefs.isNonWorkingDay(day);
                    final dots = dayDotColors[day];

                    Color backgroundColor;
                    Color foregroundColor;
                    BorderSide borderSide = BorderSide.none;

                    if (isNonWorking) {
                      backgroundColor = isSelected
                          ? Color.alphaBlend(
                              colorScheme.outline.withValues(alpha: 0.24),
                              colorScheme.surfaceContainerHighest,
                            )
                          : colorScheme.surfaceContainerHighest.withValues(
                              alpha: inMonth ? 0.85 : 0.45,
                            );
                      foregroundColor = colorScheme.onSurfaceVariant.withValues(
                        alpha: isSelected ? 0.92 : (inMonth ? 0.52 : 0.34),
                      );
                      if (isSelected) {
                        borderSide = BorderSide(
                          color: colorScheme.outline,
                          width: 1.5,
                        );
                      } else if (isToday) {
                        borderSide = BorderSide(
                          color: colorScheme.outlineVariant,
                          width: 1.2,
                        );
                      }
                    } else if (isSelected) {
                      backgroundColor = colorScheme.primaryContainer;
                      foregroundColor = colorScheme.onPrimaryContainer;
                      borderSide = BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.55),
                        width: 1.5,
                      );
                    } else if (isToday) {
                      backgroundColor = colorScheme.surfaceContainerHigh;
                      foregroundColor = colorScheme.primary;
                      borderSide = BorderSide(
                        color: colorScheme.primary,
                        width: 1.3,
                      );
                    } else {
                      backgroundColor = Colors.transparent;
                      foregroundColor = inMonth
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.38,
                            );
                    }

                    return Material(
                      color: backgroundColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: PixelShapes.inputBorderRadius,
                        side: borderSide,
                      ),
                      child: InkWell(
                        borderRadius: PixelShapes.inputBorderRadius,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(context).pop(day);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${day.day}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: foregroundColor,
                                  fontWeight: isSelected || isToday
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 3),
                              SizedBox(
                                height: 6,
                                child: (dots != null && dots.isNotEmpty)
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          for (
                                            var i = 0;
                                            i < dots.length && i < 3;
                                            i++
                                          ) ...[
                                            if (i > 0) const SizedBox(width: 2),
                                            Container(
                                              width: 5,
                                              height: 5,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: dots[i],
                                              ),
                                            ),
                                          ],
                                        ],
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (hasAnyNonWorkingInGrid) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.nonWorkingDayLegend,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).pop(today);
                      },
                      icon: const Icon(Icons.today_rounded, size: 17),
                      label: Text(l10n.today),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.cancel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Map<DateTime, List<Color>> _buildDayDotColors({
    required List<AppointmentEntity> appointments,
    required AppPreferencesEntity prefs,
    required String? workerFilterId,
    required Color fallbackColor,
  }) {
    final byDay = <DateTime, List<Color>>{};
    final seenColorValues = <DateTime, Set<int>>{};

    for (final appt in appointments) {
      if (workerFilterId != null && appt.workerId != workerFilterId) {
        continue;
      }
      final day = DateFormatters.startOfDay(appt.startTime);
      final worker = prefs.isMultiWorkerActive
          ? prefs.workerById(appt.workerId)
          : null;
      final dotColor = worker != null
          ? Color(worker.colorValue)
          : fallbackColor;
      final set = seenColorValues.putIfAbsent(day, () => <int>{});
      if (set.add(dotColor.toARGB32())) {
        byDay.putIfAbsent(day, () => <Color>[]).add(dotColor);
      }
    }
    return byDay;
  }
}
