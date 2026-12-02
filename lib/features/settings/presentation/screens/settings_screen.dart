import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/data/google_calendar_datasource.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/reminders/presentation/template_editor_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Sections inside [SettingsScreen] that deep-links can scroll directly into.
enum SettingsSection {
  clientLabel,
  workers,
  services,
  schedule,
  nonWorkingDays,
}

/// Pixel Material 3 Expressive settings screen for terminology, services,
/// available appointment time slots, dedicated calendar sharing, and WhatsApp
/// response template.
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
  final FocusNode _pluralFocusNode = FocusNode();

  late final TextEditingController _pluralController;
  late final TextEditingController _singularController;
  bool _labelsInitialized = false;
  bool _customLabelMode = false;
  bool _isSavingLabels = false;

  TimeOfDay _rangeStart = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _rangeEnd = const TimeOfDay(hour: 18, minute: 0);
  int _intervalMinutes = 30;

  @override
  void initState() {
    super.initState();
    _pluralController = TextEditingController();
    _singularController = TextEditingController();

    if (widget.initialSection != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToInitialSection();
      });
    }
  }

  @override
  void dispose() {
    _pluralFocusNode.dispose();
    _pluralController.dispose();
    _singularController.dispose();
    super.dispose();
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

  void _syncLabels(AppPreferencesEntity prefs, AppLocalizations l10n) {
    if (_labelsInitialized) {
      return;
    }
    _pluralController.text = prefs.clientLabelPlural;
    _singularController.text = prefs.clientLabelSingular;
    _intervalMinutes = prefs.schedule.defaultSlotDurationMinutes;
    final matchesPreset = l10n.clientLabelPresets.any(
      ((String, String) preset) =>
          preset.$1.toLowerCase() == prefs.clientLabelPlural.toLowerCase() &&
          preset.$2.toLowerCase() == prefs.clientLabelSingular.toLowerCase(),
    );
    _customLabelMode = !matchesPreset;
    _labelsInitialized = true;
  }

  Future<void> _saveLabels() async {
    final l10n = context.l10n;
    final plural = _pluralController.text.trim();
    final singular = _singularController.text.trim();
    if (plural.isEmpty || singular.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.enterSingularAndPluralError)));
      return;
    }
    setState(() => _isSavingLabels = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .saveClientLabels(plural: plural, singular: singular);
      await HapticFeedback.lightImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.sectionUpdatedMessage(plural))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingLabels = false);
      }
    }
  }

  Future<void> _applyLabelPreset(String plural, String singular) async {
    await HapticFeedback.lightImpact();
    setState(() => _customLabelMode = false);
    _pluralController.text = plural;
    _singularController.text = singular;
    await _saveLabels();
  }

  Future<void> _openServiceDialog(
    AppPreferencesEntity prefs, {
    CustomServiceItem? existing,
  }) async {
    final l10n = context.l10n;
    final nameController = TextEditingController(text: existing?.name ?? '');
    var duration =
        existing?.durationMinutes ?? prefs.schedule.defaultSlotDurationMinutes;

    final saved = await showDialog<CustomServiceItem>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null
                    ? l10n.newServiceDialogTitle
                    : l10n.editServiceDialogTitle,
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.serviceNameFieldLabel,
                      hintText: l10n.serviceNameFieldHint,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.estimatedDurationLabel,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <int>[15, 20, 30, 45, 60, 90, 120]
                        .map((int mins) {
                          return ChoiceChip(
                            label: Text('$mins min'),
                            selected: duration == mins,
                            onSelected: (_) {
                              setDialogState(() => duration = mins);
                            },
                          );
                        })
                        .toList(growable: false),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () {
                    final trimmed = nameController.text.trim();
                    if (trimmed.isEmpty) {
                      return;
                    }
                    Navigator.of(dialogContext).pop(
                      CustomServiceItem(
                        id: existing?.id ?? generateAppointmentSyncId(),
                        name: trimmed,
                        durationMinutes: duration,
                      ),
                    );
                  },
                  child: Text(l10n.save),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    if (saved == null) {
      return;
    }

    final updated = <CustomServiceItem>[
      for (final item in prefs.services)
        if (item.id == saved.id) saved else item,
      if (existing == null) saved,
    ];
    await HapticFeedback.lightImpact();
    await ref.read(settingsRepositoryProvider).saveServices(updated);
  }

  Future<void> _deleteService(
    AppPreferencesEntity prefs,
    CustomServiceItem item,
  ) async {
    await HapticFeedback.lightImpact();
    final updated = prefs.services
        .where((CustomServiceItem s) => s.id != item.id)
        .toList(growable: false);
    await ref.read(settingsRepositoryProvider).saveServices(updated);
  }

  Future<void> _generateScheduleSlots(
    AppPreferencesEntity prefs, {
    required bool mergeWithExisting,
  }) async {
    final l10n = context.l10n;
    final startMin = _rangeStart.hour * 60 + _rangeStart.minute;
    final endMin = _rangeEnd.hour * 60 + _rangeEnd.minute;
    if (endMin < startMin) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.endTimeAfterOrEqualError)));
      return;
    }

    final generated = ScheduleConfig.generateSlots(
      startMinutes: startMin,
      endMinutes: endMin,
      intervalMinutes: _intervalMinutes,
    );
    final combined = mergeWithExisting
        ? <int>{
            ...prefs.schedule.slotMinutesFromMidnight,
            ...generated,
          }.toList()
        : generated;

    await HapticFeedback.lightImpact();
    await ref
        .read(settingsRepositoryProvider)
        .saveSchedule(
          prefs.schedule.copyWith(
            defaultSlotDurationMinutes: _intervalMinutes,
            slotMinutesFromMidnight: combined,
          ),
        );
  }

  Future<void> _addSingleSlot(AppPreferencesEntity prefs) async {
    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 16, minute: 30),
    );
    if (picked == null) {
      return;
    }
    final mins = picked.hour * 60 + picked.minute;
    await ref
        .read(settingsRepositoryProvider)
        .saveSchedule(
          prefs.schedule.copyWith(
            slotMinutesFromMidnight: <int>{
              ...prefs.schedule.slotMinutesFromMidnight,
              mins,
            }.toList(),
          ),
        );
  }

  Future<void> _removeSlot(AppPreferencesEntity prefs, int slotMinutes) async {
    await HapticFeedback.lightImpact();
    final updated = prefs.schedule.slotMinutesFromMidnight
        .where((int m) => m != slotMinutes)
        .toList(growable: false);
    await ref
        .read(settingsRepositoryProvider)
        .saveSchedule(
          prefs.schedule.copyWith(slotMinutesFromMidnight: updated),
        );
  }

  Future<void> _clearAllSlots(AppPreferencesEntity prefs) async {
    await HapticFeedback.lightImpact();
    await ref
        .read(settingsRepositoryProvider)
        .saveSchedule(
          prefs.schedule.copyWith(slotMinutesFromMidnight: const <int>[]),
        );
  }

  void _triggerCalendarReconcileInBackground() {
    final auth = ref.read(authControllerProvider);
    final sync = ref.read(syncControllerProvider);
    if (!auth.isSignedIn || !sync.isOnline || sync.isSyncing) {
      return;
    }
    unawaited(ref.read(syncControllerProvider.notifier).syncNow(silent: true));
  }

  Future<void> _toggleMultiWorker(
    AppPreferencesEntity prefs,
    bool enabled,
  ) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    var workers = prefs.workers;
    if (enabled && workers.isEmpty) {
      workers = <WorkerProfile>[
        WorkerProfile(
          id: generateAppointmentSyncId(),
          name: l10n.workerDefaultName(1),
          colorId: WorkerColorPalette.options[0].colorId,
        ),
        WorkerProfile(
          id: generateAppointmentSyncId(),
          name: l10n.workerDefaultName(2),
          colorId: WorkerColorPalette.options[1].colorId,
        ),
      ];
    }
    await ref
        .read(settingsRepositoryProvider)
        .saveMultiWorkerSettings(enabled: enabled, workers: workers);
    _triggerCalendarReconcileInBackground();
  }

  Future<void> _addDefaultWorker(AppPreferencesEntity prefs) async {
    if (prefs.workers.length >= 20) {
      return;
    }
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    final usedColors = prefs.workers.map((WorkerProfile w) => w.colorId);
    final nextWorker = WorkerProfile(
      id: generateAppointmentSyncId(),
      name: l10n.workerDefaultName(prefs.workers.length + 1),
      colorId: WorkerColorPalette.nextUnusedColorId(usedColors),
    );
    await ref
        .read(settingsRepositoryProvider)
        .saveMultiWorkerSettings(
          enabled: prefs.multiWorkerEnabled,
          workers: <WorkerProfile>[...prefs.workers, nextWorker],
        );
  }

  Future<void> _openWorkerDialog(
    AppPreferencesEntity prefs, {
    WorkerProfile? existing,
  }) async {
    final l10n = context.l10n;
    final nameController = TextEditingController(
      text: existing?.name ?? l10n.workerDefaultName(prefs.workers.length + 1),
    );
    var selectedColorId =
        existing?.colorId ??
        WorkerColorPalette.nextUnusedColorId(
          prefs.workers.map((WorkerProfile w) => w.colorId),
        );

    final saved = await showDialog<WorkerProfile>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            final theme = Theme.of(context);
            final selectedOption = WorkerColorPalette.byColorId(
              selectedColorId,
            );
            return AlertDialog(
              title: Text(
                existing == null
                    ? l10n.newWorkerDialogTitle
                    : l10n.editWorkerDialogTitle,
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l10n.workerNameFieldLabel,
                        hintText: l10n.workerNameFieldHint,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.workerColorPickerTitle,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.workerColorName(selectedOption),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Color(selectedOption.colorValue),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: WorkerColorPalette.options
                          .map((WorkerColorOption option) {
                            final selected = option.colorId == selectedColorId;
                            return Semantics(
                              label: l10n.workerColorName(option),
                              selected: selected,
                              button: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setDialogState(
                                    () => selectedColorId = option.colorId,
                                  );
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(option.colorValue),
                                    border: Border.all(
                                      color: selected
                                          ? theme.colorScheme.onSurface
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: selected
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 18,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            );
                          })
                          .toList(growable: false),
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
                    final trimmed = nameController.text.trim();
                    if (trimmed.isEmpty) {
                      return;
                    }
                    Navigator.of(dialogContext).pop(
                      WorkerProfile(
                        id: existing?.id ?? generateAppointmentSyncId(),
                        name: trimmed,
                        colorId: selectedColorId,
                      ),
                    );
                  },
                  child: Text(l10n.save),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    if (saved == null) {
      return;
    }

    final updated = <WorkerProfile>[
      for (final item in prefs.workers)
        if (item.id == saved.id) saved else item,
      if (existing == null) saved,
    ];
    await HapticFeedback.lightImpact();
    await ref
        .read(settingsRepositoryProvider)
        .saveMultiWorkerSettings(
          enabled: prefs.multiWorkerEnabled,
          workers: updated,
        );
    if (existing != null &&
        (existing.name != saved.name || existing.colorId != saved.colorId)) {
      _triggerCalendarReconcileInBackground();
    }
  }

  Future<void> _deleteWorker(
    AppPreferencesEntity prefs,
    WorkerProfile worker,
  ) async {
    if (prefs.workers.length <= 1) {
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
          title: Text(l10n.deleteWorkerDialogTitle),
          content: Text(l10n.deleteWorkerConfirmMessage(worker.name)),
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
    if (confirmed != true) {
      return;
    }
    final updated = prefs.workers
        .where((WorkerProfile w) => w.id != worker.id)
        .toList(growable: false);
    await ref
        .read(settingsRepositoryProvider)
        .saveMultiWorkerSettings(
          enabled: prefs.multiWorkerEnabled,
          workers: updated,
        );
    _triggerCalendarReconcileInBackground();
  }

  Future<void> _openNonWorkingPeriodDialog(
    AppPreferencesEntity prefs, {
    NonWorkingPeriod? existing,
  }) async {
    final l10n = context.l10n;
    final labelController = TextEditingController(text: existing?.label ?? '');
    final today = DateFormatters.startOfDay(DateTime.now());
    var isRange = existing != null && !existing.isSingleDay;
    var startDate = existing?.startDateTime ?? today;
    var endDate = existing?.endDateTime ?? today;

    final saved = await showDialog<NonWorkingPeriod>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null
                    ? l10n.addNonWorkingPeriodTitle
                    : l10n.editNonWorkingPeriodTitle,
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(l10n.singleDayOption),
                          selected: !isRange,
                          onSelected: (_) {
                            setDialogState(() {
                              isRange = false;
                              endDate = startDate;
                            });
                          },
                        ),
                        ChoiceChip(
                          label: Text(l10n.dateRangeOption),
                          selected: isRange,
                          onSelected: (_) {
                            setDialogState(() {
                              isRange = true;
                              if (endDate.isBefore(startDate)) {
                                endDate = startDate;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: labelController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: l10n.nonWorkingLabelField,
                        hintText: l10n.nonWorkingLabelHint,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (!isRange)
                      ActionChip(
                        avatar: const Icon(
                          Icons.calendar_today_rounded,
                          size: 17,
                        ),
                        label: Text(
                          '${l10n.dateFieldLabel}: ${DateFormatters.formatShortDate(startDate)}',
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: startDate,
                            firstDate: DateTime(today.year - 1),
                            lastDate: DateTime(today.year + 3),
                          );
                          if (picked != null) {
                            final normalized = DateFormatters.startOfDay(
                              picked,
                            );
                            setDialogState(() {
                              startDate = normalized;
                              endDate = normalized;
                            });
                          }
                        },
                      )
                    else ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(
                              Icons.flight_takeoff_rounded,
                              size: 17,
                            ),
                            label: Text(
                              l10n.fromDateChip(
                                DateFormatters.formatShortDate(startDate),
                              ),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: startDate,
                                firstDate: DateTime(today.year - 1),
                                lastDate: DateTime(today.year + 3),
                              );
                              if (picked != null) {
                                final normalized = DateFormatters.startOfDay(
                                  picked,
                                );
                                setDialogState(() {
                                  startDate = normalized;
                                  if (endDate.isBefore(startDate)) {
                                    endDate = startDate;
                                  }
                                });
                              }
                            },
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.flight_land_rounded,
                              size: 17,
                            ),
                            label: Text(
                              l10n.toDateChip(
                                DateFormatters.formatShortDate(endDate),
                              ),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: endDate.isBefore(startDate)
                                    ? startDate
                                    : endDate,
                                firstDate: startDate,
                                lastDate: DateTime(today.year + 3),
                              );
                              if (picked != null) {
                                setDialogState(
                                  () => endDate = DateFormatters.startOfDay(
                                    picked,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final pickedRange = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(today.year - 1),
                            lastDate: DateTime(today.year + 3),
                            initialDateRange: DateTimeRange(
                              start: startDate,
                              end: endDate.isBefore(startDate)
                                  ? startDate
                                  : endDate,
                            ),
                          );
                          if (pickedRange != null) {
                            setDialogState(() {
                              startDate = DateFormatters.startOfDay(
                                pickedRange.start,
                              );
                              endDate = DateFormatters.startOfDay(
                                pickedRange.end,
                              );
                            });
                          }
                        },
                        icon: const Icon(Icons.date_range_rounded, size: 18),
                        label: Text(l10n.pickDateRangeButton),
                      ),
                    ],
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
                    Navigator.of(dialogContext).pop(
                      NonWorkingPeriod.fromDates(
                        id: existing?.id ?? generateAppointmentSyncId(),
                        label: labelController.text.trim(),
                        start: startDate,
                        end: isRange ? endDate : startDate,
                      ),
                    );
                  },
                  child: Text(l10n.save),
                ),
              ],
            );
          },
        );
      },
    );

    labelController.dispose();
    if (saved == null) {
      return;
    }

    final updated = <NonWorkingPeriod>[
      for (final item in prefs.nonWorkingPeriods)
        if (item.id == saved.id) saved else item,
      if (existing == null) saved,
    ];
    await HapticFeedback.lightImpact();
    await ref.read(settingsRepositoryProvider).saveNonWorkingPeriods(updated);
  }

  Future<void> _deleteNonWorkingPeriod(
    AppPreferencesEntity prefs,
    NonWorkingPeriod period,
  ) async {
    await HapticFeedback.lightImpact();
    final updated = prefs.nonWorkingPeriods
        .where((NonWorkingPeriod p) => p.id != period.id)
        .toList(growable: false);
    await ref.read(settingsRepositoryProvider).saveNonWorkingPeriods(updated);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefsAsync = ref.watch(appPreferencesProvider);
    final prefs =
        prefsAsync.valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    _syncLabels(prefs, l10n);

    final previewCount = ScheduleConfig.generateSlots(
      startMinutes: _rangeStart.hour * 60 + _rangeStart.minute,
      endMinutes: _rangeEnd.hour * 60 + _rangeEnd.minute,
      intervalMinutes: _intervalMinutes,
    ).length;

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
          _SectionCard(
            icon: Icons.badge_outlined,
            title: l10n.contactTypeSectionTitle,
            subtitle: l10n.contactTypeSectionSubtitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final preset in l10n.clientLabelPresets)
                      ChoiceChip(
                        label: Text(preset.$1),
                        selected:
                            !_customLabelMode &&
                            prefs.clientLabelPlural.toLowerCase() ==
                                preset.$1.toLowerCase(),
                        onSelected: (_) =>
                            _applyLabelPreset(preset.$1, preset.$2),
                      ),
                    ChoiceChip(
                      avatar: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(l10n.customOption),
                      selected: _customLabelMode,
                      onSelected: (_) {
                        HapticFeedback.lightImpact();
                        setState(() => _customLabelMode = true);
                        _pluralFocusNode.requestFocus();
                      },
                    ),
                  ],
                ),
                if (_customLabelMode) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pluralController,
                          focusNode: _pluralFocusNode,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: l10n.pluralFieldLabel,
                            hintText: l10n.pluralFieldHint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _singularController,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: l10n.singularFieldLabel,
                            hintText: l10n.singularFieldHint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonalIcon(
                      onPressed: _isSavingLabels ? null : _saveLabels,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(l10n.saveNameButton),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            key: _servicesKey,
            icon: Icons.medical_services_outlined,
            title: l10n.servicesSectionTitle,
            subtitle: l10n.servicesSectionSubtitle,
            trailing: FilledButton.tonalIcon(
              onPressed: () => _openServiceDialog(prefs),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.add),
            ),
            child: prefs.services.isEmpty
                ? Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.45,
                      ),
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Text(
                      l10n.noServicesAddedMessage,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : Column(
                    children: prefs.services
                        .map((CustomServiceItem item) {
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(item.name),
                            subtitle: Text('${item.durationMinutes} min'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: l10n.edit,
                                  onPressed: () =>
                                      _openServiceDialog(prefs, existing: item),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: l10n.delete,
                                  onPressed: () => _deleteService(prefs, item),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          );
                        })
                        .toList(growable: false),
                  ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            key: _scheduleKey,
            icon: Icons.schedule_rounded,
            title: l10n.schedulesSectionTitle,
            subtitle: l10n.schedulesSectionSubtitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.quickGeneratorTitle,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(
                        l10n.fromTimeChip(_rangeStart.format(context)),
                      ),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _rangeStart,
                        );
                        if (picked != null && mounted) {
                          setState(() => _rangeStart = picked);
                        }
                      },
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.stop_rounded, size: 18),
                      label: Text(l10n.toTimeChip(_rangeEnd.format(context))),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _rangeEnd,
                        );
                        if (picked != null && mounted) {
                          setState(() => _rangeEnd = picked);
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.slotDurationLabel,
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <int>[15, 20, 30, 45, 60, 90]
                      .map((int mins) {
                        return ChoiceChip(
                          label: Text('$mins min'),
                          selected: _intervalMinutes == mins,
                          onSelected: (_) {
                            setState(() => _intervalMinutes = mins);
                          },
                        );
                      })
                      .toList(growable: false),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: previewCount > 0
                          ? () => _generateScheduleSlots(
                              prefs,
                              mergeWithExisting: false,
                            )
                          : null,
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                      label: Text(l10n.applyRangeButton(previewCount)),
                    ),
                    OutlinedButton.icon(
                      onPressed: previewCount > 0
                          ? () => _generateScheduleSlots(
                              prefs,
                              mergeWithExisting: true,
                            )
                          : null,
                      icon: const Icon(Icons.playlist_add_rounded, size: 18),
                      label: Text(l10n.addToCurrentButton),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.configuredHoursTitle(
                          prefs.schedule.slotMinutesFromMidnight.length,
                        ),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _addSingleSlot(prefs),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.addSingleSlotButton),
                    ),
                    if (prefs.schedule.slotMinutesFromMidnight.isNotEmpty)
                      TextButton(
                        onPressed: () => _clearAllSlots(prefs),
                        child: Text(l10n.clear),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (prefs.schedule.slotMinutesFromMidnight.isEmpty)
                  Text(
                    l10n.noFixedSlotsMessage,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: prefs.schedule.slotMinutesFromMidnight
                        .map((int mins) {
                          return InputChip(
                            label: Text(
                              ScheduleConfig.formatMinutesOfDay(mins),
                            ),
                            onDeleted: () => _removeSlot(prefs, mins),
                          );
                        })
                        .toList(growable: false),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            key: _workersKey,
            icon: Icons.groups_outlined,
            title: l10n.multiWorkerSectionTitle,
            subtitle: l10n.multiWorkerSectionSubtitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: prefs.multiWorkerEnabled,
                  onChanged: (bool val) => _toggleMultiWorker(prefs, val),
                  title: Text(l10n.enableMultiWorkerTitle),
                  subtitle: Text(l10n.enableMultiWorkerSubtitle),
                ),
                if (prefs.multiWorkerEnabled) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.45,
                      ),
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.workerCountLabel,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.decreaseWorkerCountTooltip,
                          onPressed: prefs.workers.length <= 1
                              ? null
                              : () => _deleteWorker(prefs, prefs.workers.last),
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            '${prefs.workers.length}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.increaseWorkerCountTooltip,
                          onPressed: prefs.workers.length >= 20
                              ? null
                              : () => _addDefaultWorker(prefs),
                          icon: const Icon(Icons.add_circle_outline_rounded),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final worker in prefs.workers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: Color(worker.colorValue),
                        foregroundColor: Colors.white,
                        child: Text(
                          worker.name.isNotEmpty
                              ? worker.name[0].toUpperCase()
                              : 'A',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      title: Text(worker.name),
                      subtitle: Text(
                        l10n.workerColorName(
                          WorkerColorPalette.byColorId(worker.colorId),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: l10n.edit,
                            onPressed: () =>
                                _openWorkerDialog(prefs, existing: worker),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: l10n.delete,
                            onPressed: prefs.workers.length <= 1
                                ? null
                                : () => _deleteWorker(prefs, worker),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: prefs.workers.length <= 1
                                  ? colorScheme.onSurfaceVariant.withValues(
                                      alpha: 0.38,
                                    )
                                  : colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: prefs.workers.length >= 20
                          ? null
                          : () => _openWorkerDialog(prefs),
                      icon: const Icon(
                        Icons.person_add_alt_1_rounded,
                        size: 18,
                      ),
                      label: Text(l10n.addWorkerButton),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            key: _nonWorkingKey,
            icon: Icons.beach_access_outlined,
            title: l10n.nonWorkingSectionTitle,
            subtitle: l10n.nonWorkingSectionSubtitle,
            trailing: FilledButton.tonalIcon(
              onPressed: () => _openNonWorkingPeriodDialog(prefs),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.add),
            ),
            child: prefs.nonWorkingPeriods.isEmpty
                ? Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.45,
                      ),
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Text(
                      l10n.noNonWorkingPeriodsMessage,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : Column(
                    children: prefs.nonWorkingPeriods
                        .map((NonWorkingPeriod period) {
                          final dateLabel = period.isSingleDay
                              ? DateFormatters.formatShortDate(
                                  period.startDateTime,
                                )
                              : '${DateFormatters.formatShortDate(period.startDateTime)} – '
                                    '${DateFormatters.formatShortDate(period.endDateTime)}';
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor:
                                  colorScheme.surfaceContainerHighest,
                              foregroundColor: colorScheme.onSurfaceVariant,
                              child: const Icon(
                                Icons.beach_access_rounded,
                                size: 18,
                              ),
                            ),
                            title: Text(dateLabel),
                            subtitle: period.label.isNotEmpty
                                ? Text(period.label)
                                : Text(l10n.nonWorkingDefaultLabel),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: l10n.edit,
                                  onPressed: () => _openNonWorkingPeriodDialog(
                                    prefs,
                                    existing: period,
                                  ),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: l10n.delete,
                                  onPressed: () =>
                                      _deleteNonWorkingPeriod(prefs, period),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          );
                        })
                        .toList(growable: false),
                  ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                  child: Icon(icon, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}
