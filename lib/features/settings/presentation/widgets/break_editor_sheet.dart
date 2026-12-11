import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/widgets/nudge_calendar_dialog.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Recurrence cadence options for a configured [ScheduleBreak].
enum BreakRecurrenceMode { daily, weekdays, specificDate }

/// Expressive modal bottom sheet for creating, editing, or removing a worker
/// break window ([ScheduleBreak]) in both Solo and Multi-worker modes.
class BreakEditorSheet extends ConsumerStatefulWidget {
  const BreakEditorSheet({
    super.key,
    this.existing,
    this.initialDate,
    this.initialWorkerId,
  });

  final ScheduleBreak? existing;
  final DateTime? initialDate;
  final String? initialWorkerId;

  static Future<void> show(
    BuildContext context, {
    ScheduleBreak? existing,
    DateTime? initialDate,
    String? initialWorkerId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BreakEditorSheet(
        existing: existing,
        initialDate: initialDate,
        initialWorkerId: initialWorkerId,
      ),
    );
  }

  @override
  ConsumerState<BreakEditorSheet> createState() => _BreakEditorSheetState();
}

class _BreakEditorSheetState extends ConsumerState<BreakEditorSheet> {
  late final TextEditingController _labelController;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late BreakRecurrenceMode _mode;
  late Set<int> _selectedWeekdays;
  late DateTime _specificDate;
  String? _workerId;
  String? _validationError;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final today = DateFormatters.startOfDay(
      widget.initialDate ?? DateTime.now(),
    );

    if (existing != null) {
      _labelController = TextEditingController(text: existing.label);
      _startTime = _timeFromMinutes(existing.startMinutes);
      _endTime = existing.endMinutes >= 24 * 60
          ? const TimeOfDay(hour: 23, minute: 59)
          : _timeFromMinutes(existing.endMinutes);
      _workerId = existing.workerId;
      _mode = existing.isSpecificDate
          ? BreakRecurrenceMode.specificDate
          : (existing.isDaily
                ? BreakRecurrenceMode.daily
                : BreakRecurrenceMode.weekdays);
      _selectedWeekdays = existing.weekdays.isNotEmpty
          ? existing.weekdays.toSet()
          : <int>{1, 2, 3, 4, 5};
      _specificDate = existing.specificDateTime ?? today;
    } else {
      _labelController = TextEditingController();
      _startTime = const TimeOfDay(hour: 14, minute: 0);
      _endTime = const TimeOfDay(hour: 15, minute: 0);
      _workerId = widget.initialWorkerId;
      _mode = BreakRecurrenceMode.daily;
      _selectedWeekdays = <int>{1, 2, 3, 4, 5};
      _specificDate = today;
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  TimeOfDay _timeFromMinutes(int minutes) {
    final clamped = minutes.clamp(0, 23 * 60 + 59);
    return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
  }

  int _toMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

  Future<void> _pickStartTime() async {
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      final prevDuration = (_toMinutes(_endTime) - _toMinutes(_startTime))
          .clamp(15, 12 * 60);
      _startTime = picked;
      final newStart = _toMinutes(picked);
      if (_toMinutes(_endTime) <= newStart) {
        _endTime = _timeFromMinutes(
          (newStart + prevDuration).clamp(newStart + 5, 23 * 60 + 59),
        );
      }
      _validationError = null;
    });
  }

  Future<void> _pickEndTime() async {
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _endTime = picked;
      _validationError = null;
    });
  }

  Future<void> _pickSpecificDate() async {
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final picked = await NudgeMonthCalendarDialog.show(
      context,
      initialDate: _specificDate,
    );
    if (picked != null && mounted) {
      setState(() {
        _specificDate = DateFormatters.startOfDay(picked);
      });
    }
  }

  Future<void> _save(AppPreferencesEntity prefs) async {
    final l10n = context.l10n;
    final startMinutes = _toMinutes(_startTime);
    final endMinutes = _toMinutes(_endTime);
    if (endMinutes <= startMinutes) {
      setState(() => _validationError = l10n.endAfterStartError);
      return;
    }
    if (_mode == BreakRecurrenceMode.weekdays && _selectedWeekdays.isEmpty) {
      setState(() => _validationError = l10n.selectAtLeastOneWeekdayError);
      return;
    }

    final effectiveWorkerId =
        (prefs.isMultiWorkerActive &&
            _workerId != null &&
            prefs.workerById(_workerId) != null)
        ? _workerId
        : null;

    final sortedWeekdays = _mode == BreakRecurrenceMode.weekdays
        ? (_selectedWeekdays.toList()..sort())
        : const <int>[];
    final specificDateKey = _mode == BreakRecurrenceMode.specificDate
        ? NonWorkingPeriod.formatDateKey(_specificDate)
        : null;

    final entry = ScheduleBreak(
      id: widget.existing?.id ?? generateAppointmentSyncId(),
      label: _labelController.text.trim(),
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      workerId: effectiveWorkerId,
      weekdays: List<int>.unmodifiable(sortedWeekdays),
      specificDate: specificDateKey,
    );

    final updated = <ScheduleBreak>[
      for (final item in prefs.schedule.breaks)
        if (item.id == entry.id) entry else item,
      if (!_isEditing) entry,
    ];

    setState(() => _isSaving = true);
    try {
      await HapticFeedback.lightImpact();
      await ref
          .read(settingsRepositoryProvider)
          .saveSchedule(prefs.schedule.copyWith(breaks: updated));
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _confirmDelete(AppPreferencesEntity prefs) async {
    final existing = widget.existing;
    if (existing == null) {
      return;
    }
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.deleteBreakConfirmTitle),
          content: Text(
            l10n.deleteBreakConfirmBody(l10n.breakDisplayLabel(existing)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = prefs.schedule.breaks
          .where((ScheduleBreak b) => b.id != existing.id)
          .toList(growable: false);
      await ref
          .read(settingsRepositoryProvider)
          .saveSchedule(prefs.schedule.copyWith(breaks: updated));
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final isMultiWorker = prefs.isMultiWorkerActive;
    final selectedWorkerId =
        (isMultiWorker &&
            _workerId != null &&
            prefs.workerById(_workerId) != null)
        ? _workerId
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ExpressiveIconBadge(
                    icon: Icons.free_breakfast_rounded,
                    backgroundColor: colorScheme.secondaryContainer,
                    foregroundColor: colorScheme.onSecondaryContainer,
                    size: 40,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _isEditing ? l10n.editBreakTitle : l10n.addBreakTitle,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  if (_isEditing)
                    IconButton(
                      tooltip: l10n.delete,
                      onPressed: _isSaving ? null : () => _confirmDelete(prefs),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: colorScheme.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _labelController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.breakLabelField,
                  hintText: l10n.breakLabelHint,
                  prefixIcon: const Icon(Icons.free_breakfast_outlined),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.schedule_rounded, size: 17),
                    label: Text(
                      l10n.startTimeChip(
                        ScheduleConfig.formatMinutesOfDay(
                          _toMinutes(_startTime),
                        ),
                      ),
                    ),
                    onPressed: _isSaving ? null : _pickStartTime,
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.timelapse_rounded, size: 17),
                    label: Text(
                      l10n.endTimeChip(
                        ScheduleConfig.formatMinutesOfDay(_toMinutes(_endTime)),
                      ),
                    ),
                    onPressed: _isSaving ? null : _pickEndTime,
                  ),
                ],
              ),
              if (isMultiWorker) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.breakWorkerScopeLabel,
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.allWorkersBreakOption),
                      selected: selectedWorkerId == null,
                      onSelected: _isSaving
                          ? null
                          : (_) {
                              HapticFeedback.lightImpact();
                              setState(() => _workerId = null);
                            },
                    ),
                    for (final worker in prefs.workers)
                      Builder(
                        builder: (BuildContext context) {
                          final selected = selectedWorkerId == worker.id;
                          final workerColor = Color(worker.colorValue);
                          return ChoiceChip(
                            avatar: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: workerColor,
                              ),
                            ),
                            label: Text(worker.name),
                            selected: selected,
                            side: selected
                                ? BorderSide(color: workerColor, width: 1.5)
                                : null,
                            selectedColor: workerColor.withValues(alpha: 0.18),
                            onSelected: _isSaving
                                ? null
                                : (_) {
                                    HapticFeedback.lightImpact();
                                    setState(() => _workerId = worker.id);
                                  },
                          );
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                l10n.breakRecurrenceLabel,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              SegmentedButton<BreakRecurrenceMode>(
                showSelectedIcon: false,
                segments: <ButtonSegment<BreakRecurrenceMode>>[
                  ButtonSegment<BreakRecurrenceMode>(
                    value: BreakRecurrenceMode.daily,
                    label: Text(l10n.breakRecurrenceDaily),
                  ),
                  ButtonSegment<BreakRecurrenceMode>(
                    value: BreakRecurrenceMode.weekdays,
                    label: Text(l10n.breakRecurrenceWeekdays),
                  ),
                  ButtonSegment<BreakRecurrenceMode>(
                    value: BreakRecurrenceMode.specificDate,
                    label: Text(l10n.breakRecurrenceSpecificDate),
                  ),
                ],
                selected: <BreakRecurrenceMode>{_mode},
                onSelectionChanged: _isSaving
                    ? null
                    : (Set<BreakRecurrenceMode> selection) {
                        if (selection.isEmpty) {
                          return;
                        }
                        HapticFeedback.lightImpact();
                        setState(() {
                          _mode = selection.first;
                          _validationError = null;
                        });
                      },
              ),
              if (_mode == BreakRecurrenceMode.weekdays) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var weekday = 1; weekday <= 7; weekday++)
                      FilterChip(
                        label: Text(l10n.weekdayShortChipLabel(weekday)),
                        selected: _selectedWeekdays.contains(weekday),
                        onSelected: _isSaving
                            ? null
                            : (bool selected) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (selected) {
                                    _selectedWeekdays.add(weekday);
                                  } else {
                                    _selectedWeekdays.remove(weekday);
                                  }
                                  _validationError = null;
                                });
                              },
                      ),
                  ],
                ),
              ] else if (_mode == BreakRecurrenceMode.specificDate) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    avatar: const Icon(Icons.calendar_today_rounded, size: 17),
                    label: Text(DateFormatters.formatShortDate(_specificDate)),
                    onPressed: _isSaving ? null : _pickSpecificDate,
                  ),
                ),
              ],
              if (_validationError != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: PixelShapes.inputBorderRadius,
                  ),
                  child: Text(
                    _validationError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _isSaving ? null : () => _save(prefs),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(l10n.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
