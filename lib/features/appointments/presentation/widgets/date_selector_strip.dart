import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/presentation/widgets/nudge_calendar_dialog.dart';

/// Expressive horizontal date strip modeled after Pixel Calendar.
class DateSelectorStrip extends StatelessWidget {
  const DateSelectorStrip({
    super.key,
    required this.selectedDate,
    required this.markedDates,
    required this.onDateSelected,
    this.isNonWorkingDay,
    this.dateDotColors,
    this.workerFilterId,
  });

  final DateTime selectedDate;
  final Set<DateTime> markedDates;
  final ValueChanged<DateTime> onDateSelected;
  final bool Function(DateTime day)? isNonWorkingDay;
  final Map<DateTime, List<Color>>? dateDotColors;
  final String? workerFilterId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final today = DateFormatters.startOfDay(DateTime.now());
    final selectedStart = DateFormatters.startOfDay(selectedDate);
    final isTodaySelected = DateFormatters.isSameDay(selectedStart, today);

    // 7-day window anchored 2 days before selectedDate for smooth browsing.
    final windowStart = DateTime(
      selectedStart.year,
      selectedStart.month,
      selectedStart.day - 2,
    );
    final days = List<DateTime>.generate(
      7,
      (int i) =>
          DateTime(windowStart.year, windowStart.month, windowStart.day + i),
      growable: false,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  DateFormatters.formatMonthYear(selectedStart),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!isTodaySelected)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ActionChip(
                    label: Text(l10n.today),
                    avatar: const Icon(Icons.today_rounded, size: 16),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      onDateSelected(today);
                    },
                  ),
                ),
              IconButton(
                tooltip: l10n.pickDateTooltip,
                onPressed: () => _pickDate(context, selectedStart),
                icon: const Icon(Icons.calendar_month_rounded),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: days.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (BuildContext context, int index) {
              final day = days[index];
              final isSelected = DateFormatters.isSameDay(day, selectedStart);
              final isToday = DateFormatters.isSameDay(day, today);
              final isNonWorking = isNonWorkingDay?.call(day) ?? false;
              final dotColors = dateDotColors?[day];
              final hasEvents =
                  (dotColors != null && dotColors.isNotEmpty) ||
                  markedDates.contains(day);

              final Color backgroundColor;
              final Color foregroundColor;
              final Color borderColor;
              if (isNonWorking) {
                backgroundColor = isSelected
                    ? Color.alphaBlend(
                        colorScheme.outline.withValues(alpha: 0.22),
                        colorScheme.surfaceContainerHighest,
                      )
                    : colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.72,
                      );
                foregroundColor = colorScheme.onSurfaceVariant.withValues(
                  alpha: isSelected ? 0.9 : 0.54,
                );
                borderColor = isSelected
                    ? colorScheme.outline
                    : colorScheme.outlineVariant.withValues(alpha: 0.55);
              } else {
                backgroundColor = isSelected
                    ? colorScheme.primaryContainer
                    : (isToday
                          ? colorScheme.surfaceContainerHigh
                          : colorScheme.surfaceContainerLow);
                foregroundColor = isSelected
                    ? colorScheme.onPrimaryContainer
                    : (isToday ? colorScheme.primary : colorScheme.onSurface);
                borderColor = isSelected
                    ? colorScheme.primary.withValues(alpha: 0.45)
                    : colorScheme.outlineVariant.withValues(alpha: 0.4);
              }

              return Material(
                color: backgroundColor,
                borderRadius: PixelShapes.cardBorderRadius,
                child: InkWell(
                  borderRadius: PixelShapes.cardBorderRadius,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onDateSelected(day);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    width: 56,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: PixelShapes.cardBorderRadius,
                      border: Border.all(
                        color: borderColor,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormatters.formatWeekdayShort(day),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: foregroundColor.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormatters.formatDayNumber(day),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: foregroundColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 10,
                          child: Center(
                            child: (dotColors != null && dotColors.isNotEmpty)
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (
                                        var i = 0;
                                        i < dotColors.length && i < 3;
                                        i++
                                      ) ...[
                                        if (i > 0) const SizedBox(width: 2),
                                        Container(
                                          width: 5.5,
                                          height: 5.5,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: dotColors[i],
                                          ),
                                        ),
                                      ],
                                    ],
                                  )
                                : (hasEvents
                                      ? Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isSelected
                                                ? colorScheme.primary
                                                : colorScheme.tertiary,
                                          ),
                                        )
                                      : (isNonWorking
                                            ? Icon(
                                                Icons.beach_access_rounded,
                                                size: 10,
                                                color: colorScheme
                                                    .onSurfaceVariant
                                                    .withValues(alpha: 0.48),
                                              )
                                            : null)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _pickDate(BuildContext context, DateTime current) async {
    HapticFeedback.lightImpact();
    final picked = await NudgeMonthCalendarDialog.show(
      context,
      initialDate: current,
      workerFilterId: workerFilterId,
    );
    if (picked != null) {
      HapticFeedback.lightImpact();
      onDateSelected(DateFormatters.startOfDay(picked));
    }
  }
}
