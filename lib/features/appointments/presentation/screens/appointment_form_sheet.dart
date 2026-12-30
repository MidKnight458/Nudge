import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/widgets/nudge_calendar_dialog.dart';
import 'package:nudge/features/contacts/domain/entities/contact_entity.dart';
import 'package:nudge/features/contacts/presentation/widgets/contact_picker_sheet.dart';
import 'package:nudge/features/contacts/presentation/widgets/normalize_contact_phone_dialog.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/presentation/send_message_template_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/screens/settings_screen.dart';

/// Expressive modal bottom sheet for creating, editing, confirming/unconfirming,
/// and deleting appointments.
class AppointmentFormSheet extends ConsumerStatefulWidget {
  const AppointmentFormSheet({
    super.key,
    required this.initialDate,
    this.existing,
    this.initialContact,
    this.initialWorkerId,
    this.initialStartTime,
    this.initialDurationMinutes,
  });

  final DateTime initialDate;
  final AppointmentEntity? existing;
  final ContactEntity? initialContact;
  final String? initialWorkerId;
  final TimeOfDay? initialStartTime;
  final int? initialDurationMinutes;

  static Future<void> show(
    BuildContext context, {
    required DateTime initialDate,
    AppointmentEntity? existing,
    ContactEntity? initialContact,
    String? initialWorkerId,
    TimeOfDay? initialStartTime,
    int? initialDurationMinutes,
  }) {
    return showExpressiveGlassBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AppointmentFormSheet(
        initialDate: initialDate,
        existing: existing,
        initialContact: initialContact,
        initialWorkerId: initialWorkerId,
        initialStartTime: initialStartTime,
        initialDurationMinutes: initialDurationMinutes,
      ),
    );
  }

  @override
  ConsumerState<AppointmentFormSheet> createState() =>
      _AppointmentFormSheetState();
}

class _AppointmentFormSheetState extends ConsumerState<AppointmentFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;

  late DateTime _selectedDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late bool _reminderSent;
  ContactEntity? _selectedContact;
  String? _selectedWorkerId;
  int _activeDurationMinutes = AppConstants.defaultSlotDurationMinutes;
  bool _timeTouched = false;
  bool _customTimeMode = false;
  bool _isSubmitting = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _reminderSent = existing?.reminderSent ?? false;
    _selectedWorkerId = existing?.workerId ?? widget.initialWorkerId;

    if (existing != null) {
      final startLocal = existing.startTime.toLocal();
      final endLocal = existing.endTime.toLocal();
      _selectedDate = DateFormatters.startOfDay(startLocal);
      _startTime = TimeOfDay(hour: startLocal.hour, minute: startLocal.minute);
      _endTime = TimeOfDay(hour: endLocal.hour, minute: endLocal.minute);
      final diffMins = endLocal.difference(startLocal).inMinutes;
      _activeDurationMinutes = diffMins > 0
          ? diffMins
          : AppConstants.defaultSlotDurationMinutes;
      _selectedContact = ContactEntity(
        id: existing.clientGoogleContactId,
        clientId: existing.clientId,
        clientSyncId: existing.clientSyncId,
        displayName: existing.clientName,
        rawPhone: existing.clientRawPhone,
        phoneE164: existing.clientPhoneE164,
        isGoogleAccount: existing.clientGoogleContactId != null,
      );
      _timeTouched = true;
    } else if (widget.initialStartTime != null) {
      final startMins = _toMinutesOfDay(widget.initialStartTime!);
      final dur =
          (widget.initialDurationMinutes != null &&
              widget.initialDurationMinutes! > 0)
          ? widget.initialDurationMinutes!
          : AppConstants.defaultSlotDurationMinutes;
      _selectedDate = DateFormatters.startOfDay(widget.initialDate);
      _startTime = _fromMinutesOfDay(startMins);
      _endTime = _fromMinutesOfDay(
        (startMins + dur).clamp(startMins + 5, 23 * 60 + 59),
      );
      _activeDurationMinutes = dur;
      _selectedContact = widget.initialContact;
      _timeTouched = true;
    } else {
      final now = DateTime.now();
      final base = DateFormatters.startOfDay(widget.initialDate);
      final defaultHour = DateFormatters.isSameDay(base, now)
          ? (now.hour + 1).clamp(8, 20)
          : 10;
      _selectedDate = base;
      _startTime = TimeOfDay(hour: defaultHour, minute: 0);
      _endTime = TimeOfDay(hour: (defaultHour + 1).clamp(1, 23), minute: 0);
      _selectedContact = widget.initialContact;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  DateTime _combine(DateTime day, TimeOfDay time) {
    return DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }

  int _toMinutesOfDay(TimeOfDay time) => time.hour * 60 + time.minute;

  TimeOfDay _fromMinutesOfDay(int minutes) {
    final clamped = minutes.clamp(0, 23 * 60 + 59);
    return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
  }

  void _applyStartAndDuration(int startMinutes, int durationMinutes) {
    final start = _fromMinutesOfDay(startMinutes);
    final endMinutes = (startMinutes + durationMinutes).clamp(
      startMinutes + 5,
      23 * 60 + 59,
    );
    setState(() {
      _startTime = start;
      _endTime = _fromMinutesOfDay(endMinutes);
      _activeDurationMinutes = durationMinutes;
      _timeTouched = true;
      _customTimeMode = false;
    });
  }

  Future<void> _pickContact() async {
    HapticFeedback.lightImpact();
    final picked = await ContactPickerSheet.show(context);
    if (picked != null && mounted) {
      setState(() => _selectedContact = picked);
    }
  }

  Future<void> _pickDate({String? workerFilterId}) async {
    HapticFeedback.lightImpact();
    final picked = await NudgeMonthCalendarDialog.show(
      context,
      initialDate: _selectedDate,
      workerFilterId: workerFilterId,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateFormatters.startOfDay(picked);
        _timeTouched = false;
      });
    }
  }

  Future<void> _pickStartTime() async {
    HapticFeedback.lightImpact();
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null && mounted) {
      setState(() {
        final previousStart = _combine(_selectedDate, _startTime);
        final previousEnd = _combine(_selectedDate, _endTime);
        final duration = previousEnd.isAfter(previousStart)
            ? previousEnd.difference(previousStart)
            : Duration(minutes: _activeDurationMinutes);

        _startTime = picked;
        final newStart = _combine(_selectedDate, picked);
        final adjustedEnd = newStart.add(duration);
        _endTime = TimeOfDay(
          hour: adjustedEnd.hour,
          minute: adjustedEnd.minute,
        );
        _timeTouched = true;
      });
    }
  }

  Future<void> _pickEndTime() async {
    HapticFeedback.lightImpact();
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked != null && mounted) {
      setState(() {
        _endTime = picked;
        _timeTouched = true;
      });
    }
  }

  Future<void> _toggleConfirmation(bool confirmed) async {
    final existing = widget.existing;
    if (existing == null) {
      return;
    }
    await HapticFeedback.lightImpact();
    setState(() => _reminderSent = confirmed);
    await ref
        .read(appointmentsControllerProvider.notifier)
        .markReminderSent(existing.id, sent: confirmed);
  }

  String? _resolveEffectiveWorkerId(AppPreferencesEntity prefs) {
    if (!prefs.isMultiWorkerActive) {
      return null;
    }
    if (_selectedWorkerId != null &&
        prefs.workerById(_selectedWorkerId) != null) {
      return _selectedWorkerId;
    }
    return _isEditing ? null : prefs.workers.first.id;
  }

  Future<void> _save(
    String singularLower,
    AppPreferencesEntity prefs,
    List<AppointmentEntity> dayAppointments,
  ) async {
    final l10n = context.l10n;
    if (_selectedContact == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.selectContactPrompt(singularLower))),
      );
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final start = _combine(_selectedDate, _startTime);
    final end = _combine(_selectedDate, _endTime);
    if (!end.isAfter(start)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.endAfterStartError)));
      return;
    }

    final isMultiWorker = prefs.isMultiWorkerActive;
    final effectiveWorkerId = _resolveEffectiveWorkerId(prefs);
    if (isMultiWorker && effectiveWorkerId != null) {
      final conflict = ScheduleConfig.findConflictingAppointment(
        startTime: start,
        endTime: end,
        dayAppointments: dayAppointments,
        excludeAppointmentId: widget.existing?.id,
        multiWorkerEnabled: true,
        workerId: effectiveWorkerId,
      );
      if (conflict != null) {
        final worker = prefs.workerById(effectiveWorkerId);
        final workerName = worker?.name ?? '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.workerOverlapError(
                workerName,
                DateFormatters.formatTimeRange(
                  conflict.startTime,
                  conflict.endTime,
                ),
              ),
            ),
          ),
        );
        return;
      }
    }

    final conflictingBreak = prefs.schedule.findConflictingBreak(
      startTime: start,
      endTime: end,
      multiWorkerEnabled: isMultiWorker,
      workerId: effectiveWorkerId,
    );
    if (conflictingBreak != null) {
      final breakRange =
          '${ScheduleConfig.formatMinutesOfDay(conflictingBreak.startMinutes)} - '
          '${conflictingBreak.endMinutes >= 24 * 60 ? '24:00' : ScheduleConfig.formatMinutesOfDay(conflictingBreak.endMinutes)}';
      final proceed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: Text(l10n.scheduleDuringBreakTitle),
            content: Text(
              l10n.scheduleDuringBreakBody(
                l10n.breakDisplayLabel(conflictingBreak),
                breakRange,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.scheduleAnywayButton),
              ),
            ],
          );
        },
      );
      if (proceed != true || !mounted) {
        return;
      }
    }

    setState(() => _isSubmitting = true);
    try {
      final contact = _selectedContact!;
      final input = AppointmentInput(
        clientId: contact.clientId,
        clientSyncId: contact.clientSyncId,
        clientName: contact.displayName,
        clientRawPhone: contact.rawPhone,
        clientPhoneE164: contact.phoneE164,
        clientGoogleContactId: contact.id,
        workerId: isMultiWorker ? effectiveWorkerId : widget.existing?.workerId,
        title: _titleController.text.trim(),
        notes: _notesController.text.trim(),
        startTime: start,
        endTime: end,
      );

      final controller = ref.read(appointmentsControllerProvider.notifier);
      if (_isEditing) {
        await controller.updateAppointment(widget.existing!, input);
      } else {
        await controller.createAppointment(input);
      }

      ref.read(selectedDateProvider.notifier).state = _selectedDate;
      await HapticFeedback.lightImpact();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existing;
    if (existing == null) {
      return;
    }

    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.deleteAppointmentTitle),
          content: Text(
            l10n.deleteAppointmentConfirmMessage(
              existing.title,
              existing.clientName,
            ),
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

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(appointmentsControllerProvider.notifier)
          .deleteAppointment(existing);
      await HapticFeedback.lightImpact();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _sendConfirmationWhatsApp() async {
    final existing = widget.existing;
    if (existing == null) {
      return;
    }
    final selected = _selectedContact;
    final targetAppointment =
        selected != null && selected.clientId == existing.clientId
        ? existing.copyWith(
            clientRawPhone: selected.rawPhone,
            clientPhoneE164: selected.phoneE164,
            clientGoogleContactId: selected.id,
          )
        : existing;
    if (!targetAppointment.hasValidWhatsAppPhone) {
      return;
    }

    await HapticFeedback.lightImpact();
    if (!mounted) {
      return;
    }
    final prefs = ref.read(appPreferencesProvider).valueOrNull;
    final workerName = (prefs != null && prefs.isMultiWorkerActive)
        ? (prefs.workerById(targetAppointment.workerId)?.name ?? '')
        : '';
    final launched = await SendMessageTemplateSheet.showForAppointment(
      context,
      appointment: targetAppointment,
      workerName: workerName,
    );
    if (!mounted) {
      return;
    }
    if (launched) {
      final latest = ref
          .read(allActiveAppointmentsProvider)
          .valueOrNull
          ?.where((a) => a.id == targetAppointment.id)
          .firstOrNull;
      if (latest != null) {
        setState(() => _reminderSent = latest.reminderSent);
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
    final singularLower = prefs.clientLabelSingular.toLowerCase();

    final dayAppointments =
        ref.watch(appointmentsForDateProvider(_selectedDate)).valueOrNull ??
        const <AppointmentEntity>[];

    final matchedService = prefs.services
        .where(
          (CustomServiceItem s) =>
              s.name.trim().toLowerCase() ==
              _titleController.text.trim().toLowerCase(),
        )
        .firstOrNull;

    final effectiveDuration = _isEditing
        ? _activeDurationMinutes
        : (matchedService?.durationMinutes ??
              prefs.schedule.defaultSlotDurationMinutes);

    final isMultiWorker = prefs.isMultiWorkerActive;
    final effectiveWorkerId = _resolveEffectiveWorkerId(prefs);
    final selectedWorker = isMultiWorker
        ? prefs.workerById(effectiveWorkerId)
        : null;
    final nonWorkingPeriod = prefs.nonWorkingPeriodForDate(_selectedDate);

    final availableSlots = prefs.schedule.availableSlotsForDay(
      day: _selectedDate,
      dayAppointments: dayAppointments,
      durationMinutes: effectiveDuration,
      excludeAppointmentId: widget.existing?.id,
      multiWorkerEnabled: isMultiWorker,
      workerId: effectiveWorkerId,
    );

    if (!_isEditing &&
        !_timeTouched &&
        !_customTimeMode &&
        availableSlots.isNotEmpty) {
      final firstSlot = availableSlots.first;
      if (_toMinutesOfDay(_startTime) != firstSlot) {
        _startTime = _fromMinutesOfDay(firstSlot);
        _endTime = _fromMinutesOfDay(firstSlot + effectiveDuration);
      }
    }

    final startDateTime = _combine(_selectedDate, _startTime);
    final endDateTime = _combine(_selectedDate, _endTime);
    final conflictingAppointment =
        (isMultiWorker &&
            effectiveWorkerId != null &&
            endDateTime.isAfter(startDateTime))
        ? ScheduleConfig.findConflictingAppointment(
            startTime: startDateTime,
            endTime: endDateTime,
            dayAppointments: dayAppointments,
            excludeAppointmentId: widget.existing?.id,
            multiWorkerEnabled: true,
            workerId: effectiveWorkerId,
          )
        : null;
    final conflictingBreak = endDateTime.isAfter(startDateTime)
        ? prefs.schedule.findConflictingBreak(
            startTime: startDateTime,
            endTime: endDateTime,
            multiWorkerEnabled: isMultiWorker,
            workerId: effectiveWorkerId,
          )
        : null;
    final selectedStartMinutes = _toMinutesOfDay(_startTime);
    final allSlots = prefs.schedule.slotMinutesFromMidnight;
    final availableSlotsSet = availableSlots.toSet();
    final occupiedSlotsCount = allSlots.length - availableSlots.length;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isEditing
                            ? l10n.editAppointmentTitle
                            : l10n.newAppointmentTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    if (_isEditing)
                      IconButton(
                        tooltip: l10n.deleteAppointmentTooltip,
                        onPressed: _isSubmitting ? null : _confirmDelete,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: colorScheme.error,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Card(
                  color: _selectedContact != null
                      ? colorScheme.primaryContainer.withValues(alpha: 0.45)
                      : colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.45,
                        ),
                  child: ListTile(
                    shape: PixelShapes.cardShape,
                    leading: CircleAvatar(
                      backgroundColor: colorScheme.primaryContainer,
                      foregroundColor: colorScheme.onPrimaryContainer,
                      child: Icon(
                        _selectedContact == null
                            ? Icons.person_add_alt_1_rounded
                            : Icons.person_rounded,
                      ),
                    ),
                    title: Text(
                      _selectedContact?.displayName ??
                          l10n.selectEntityLabel(singularLower),
                      style: theme.textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      _selectedContact == null
                          ? l10n.pickOrCreateContactHint
                          : (_selectedContact!.phoneE164.isEmpty
                                ? l10n.noWhatsAppPhoneHint
                                : PhoneSanitizer.formatForDisplay(
                                    _selectedContact!.phoneE164,
                                  )),
                      style: theme.textTheme.bodyMedium,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _isSubmitting ? null : _pickContact,
                  ),
                ),
                const SizedBox(height: 14),
                if (prefs.services.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.servicesOrReasons,
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          SettingsScreen.push(
                            context,
                            initialSection: SettingsSection.services,
                          );
                        },
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: Text(l10n.edit),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: prefs.services
                        .map((CustomServiceItem service) {
                          final selected =
                              _titleController.text.trim().toLowerCase() ==
                              service.name.trim().toLowerCase();
                          return ChoiceChip(
                            label: Text(
                              '${service.name} (${service.durationMinutes}m)',
                            ),
                            selected: selected,
                            onSelected: (_) {
                              HapticFeedback.lightImpact();
                              setState(() {
                                _titleController.text = service.name;
                                _activeDurationMinutes =
                                    service.durationMinutes;
                                final currentStartMin = _toMinutesOfDay(
                                  _startTime,
                                );
                                _endTime = _fromMinutesOfDay(
                                  currentStartMin + service.durationMinutes,
                                );
                              });
                            },
                          );
                        })
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 10),
                ] else ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        SettingsScreen.push(
                          context,
                          initialSection: SettingsSection.services,
                        );
                      },
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: Text(l10n.customizeServicesOrReasons),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.serviceOrReasonLabel,
                    hintText: l10n.serviceOrReasonHint,
                    prefixIcon: const Icon(Icons.work_outline_rounded),
                  ),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.serviceOrReasonRequired;
                    }
                    return null;
                  },
                ),
                if (isMultiWorker) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.assignedWorkerLabel,
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          SettingsScreen.push(
                            context,
                            initialSection: SettingsSection.workers,
                          );
                        },
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: Text(l10n.edit),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: prefs.workers
                        .map((WorkerProfile worker) {
                          final selected = effectiveWorkerId == worker.id;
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
                            onSelected: _isSubmitting
                                ? null
                                : (_) {
                                    HapticFeedback.lightImpact();
                                    setState(() {
                                      _selectedWorkerId = worker.id;
                                      if (!_isEditing && !_customTimeMode) {
                                        final workerSlots = prefs.schedule
                                            .availableSlotsForDay(
                                              day: _selectedDate,
                                              dayAppointments: dayAppointments,
                                              durationMinutes:
                                                  effectiveDuration,
                                              excludeAppointmentId:
                                                  widget.existing?.id,
                                              multiWorkerEnabled: true,
                                              workerId: worker.id,
                                            );
                                        final curStartMin = _toMinutesOfDay(
                                          _startTime,
                                        );
                                        if (workerSlots.isNotEmpty &&
                                            !workerSlots.contains(
                                              curStartMin,
                                            )) {
                                          final nextSlot = workerSlots.first;
                                          _startTime = _fromMinutesOfDay(
                                            nextSlot,
                                          );
                                          _endTime = _fromMinutesOfDay(
                                            nextSlot + effectiveDuration,
                                          );
                                        }
                                      }
                                    });
                                  },
                          );
                        })
                        .toList(growable: false),
                  ),
                  if (effectiveWorkerId == null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: PixelShapes.inputBorderRadius,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.person_off_outlined,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.unassignedFormHint,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ActionChip(
                      avatar: const Icon(
                        Icons.calendar_today_rounded,
                        size: 17,
                      ),
                      label: Text(
                        DateFormatters.formatShortDate(_selectedDate),
                      ),
                      onPressed: _isSubmitting
                          ? null
                          : () => _pickDate(
                              workerFilterId: isMultiWorker
                                  ? effectiveWorkerId
                                  : null,
                            ),
                    ),
                    if (prefs.schedule.hasConfiguredSlots)
                      FilterChip(
                        avatar: const Icon(
                          Icons.edit_calendar_outlined,
                          size: 16,
                        ),
                        label: Text(l10n.customTimeChip),
                        selected: _customTimeMode,
                        onSelected: (bool selected) {
                          HapticFeedback.lightImpact();
                          setState(() => _customTimeMode = selected);
                        },
                      )
                    else
                      TextButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          SettingsScreen.push(
                            context,
                            initialSection: SettingsSection.schedule,
                          );
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 16),
                        label: Text(l10n.configureSchedulesChip),
                      ),
                  ],
                ),
                if (nonWorkingPeriod != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.72,
                      ),
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.beach_access_rounded,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            nonWorkingPeriod.label.isNotEmpty
                                ? '${nonWorkingPeriod.label} — ${l10n.nonWorkingFormNotice}'
                                : l10n.nonWorkingFormNotice,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (prefs.schedule.hasConfiguredSlots && !_customTimeMode) ...[
                  Row(
                    children: [
                      Text(
                        l10n.availableTimeSlots,
                        style: theme.textTheme.labelLarge,
                      ),
                      if (occupiedSlotsCount > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          l10n.occupiedSlotsSuffix(occupiedSlotsCount),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: allSlots
                        .map((int slotMinutes) {
                          final isOccupied = !availableSlotsSet.contains(
                            slotMinutes,
                          );
                          final slotStart = DateTime(
                            _selectedDate.year,
                            _selectedDate.month,
                            _selectedDate.day,
                          ).add(Duration(minutes: slotMinutes));
                          final slotEnd = slotStart.add(
                            Duration(
                              minutes: effectiveDuration > 0
                                  ? effectiveDuration
                                  : AppConstants.defaultSlotDurationMinutes,
                            ),
                          );
                          final slotBreak = isOccupied
                              ? prefs.schedule.findConflictingBreak(
                                  startTime: slotStart,
                                  endTime: slotEnd,
                                  multiWorkerEnabled: isMultiWorker,
                                  workerId: effectiveWorkerId,
                                )
                              : null;
                          final selected =
                              !isOccupied &&
                              selectedStartMinutes == slotMinutes;
                          final chip = ChoiceChip(
                            avatar: slotBreak != null
                                ? Icon(
                                    Icons.free_breakfast_outlined,
                                    size: 14,
                                    color: colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.55),
                                  )
                                : null,
                            label: Text(
                              ScheduleConfig.formatMinutesOfDay(slotMinutes),
                              style: isOccupied
                                  ? theme.textTheme.labelLarge?.copyWith(
                                      color: colorScheme.onSurfaceVariant
                                          .withValues(alpha: 0.45),
                                      decoration: TextDecoration.lineThrough,
                                      decorationColor: colorScheme
                                          .onSurfaceVariant
                                          .withValues(alpha: 0.45),
                                    )
                                  : null,
                            ),
                            selected: selected,
                            disabledColor: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            side: isOccupied
                                ? BorderSide(
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: 0.35),
                                  )
                                : null,
                            onSelected: isOccupied
                                ? null
                                : (_) {
                                    HapticFeedback.lightImpact();
                                    _applyStartAndDuration(
                                      slotMinutes,
                                      effectiveDuration,
                                    );
                                  },
                          );
                          if (!isOccupied) {
                            return chip;
                          }
                          return Tooltip(
                            message: slotBreak != null
                                ? l10n.slotBreakTooltip(
                                    l10n.breakDisplayLabel(slotBreak),
                                  )
                                : l10n.slotOccupiedBadge,
                            child: chip,
                          );
                        })
                        .toList(growable: false),
                  ),
                  if (availableSlots.isEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.55,
                        ),
                        borderRadius: PixelShapes.inputBorderRadius,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.allConfiguredSlotsBooked,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          TextButton.icon(
                            onPressed: () =>
                                setState(() => _customTimeMode = true),
                            icon: const Icon(
                              Icons.access_time_rounded,
                              size: 16,
                            ),
                            label: Text(l10n.chooseCustomTime),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    l10n.selectedTimeRangeLabel(
                      DateFormatters.formatTimeRange(
                        startDateTime,
                        endDateTime,
                      ),
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ] else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.schedule_rounded, size: 17),
                        label: Text(
                          l10n.startTimeChip(
                            DateFormatters.formatTime(startDateTime),
                          ),
                        ),
                        onPressed: _isSubmitting ? null : _pickStartTime,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.timelapse_rounded, size: 17),
                        label: Text(
                          l10n.endTimeChip(
                            DateFormatters.formatTime(endDateTime),
                          ),
                        ),
                        onPressed: _isSubmitting ? null : _pickEndTime,
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
                if (conflictingBreak != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.free_breakfast_rounded,
                          size: 18,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.breakOverlapInlineNotice(
                              l10n.breakDisplayLabel(conflictingBreak),
                              '${ScheduleConfig.formatMinutesOfDay(conflictingBreak.startMinutes)} - '
                              '${conflictingBreak.endMinutes >= 24 * 60 ? '24:00' : ScheduleConfig.formatMinutesOfDay(conflictingBreak.endMinutes)}',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (conflictingAppointment != null &&
                    selectedWorker != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer,
                      borderRadius: PixelShapes.inputBorderRadius,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_busy_rounded,
                          size: 18,
                          color: colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.workerOverlapInlineWarning(
                              selectedWorker.name,
                              conflictingAppointment.title,
                              DateFormatters.formatTimeRange(
                                conflictingAppointment.startTime,
                                conflictingAppointment.endTime,
                              ),
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _notesController,
                  maxLines: 3,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.appointmentNotesOptional,
                    alignLabelWithHint: true,
                    prefixIcon: const Icon(Icons.notes_rounded),
                  ),
                ),
                if (_isEditing) ...[
                  const SizedBox(height: 14),
                  Card(
                    child: SwitchListTile(
                      value: _reminderSent,
                      onChanged: _isSubmitting ? null : _toggleConfirmation,
                      secondary: Icon(
                        _reminderSent
                            ? Icons.done_all_rounded
                            : Icons.schedule_rounded,
                        color: _reminderSent
                            ? colorScheme.tertiary
                            : colorScheme.onSurfaceVariant,
                      ),
                      title: Text(l10n.appointmentConfirmedLabel),
                      subtitle: Text(
                        _reminderSent
                            ? l10n.confirmedStatusSubtitle
                            : l10n.unconfirmedStatusSubtitle,
                      ),
                    ),
                  ),
                  if (_selectedContact?.phoneE164.isNotEmpty ??
                      widget.existing!.hasValidWhatsAppPhone) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _isSubmitting
                          ? null
                          : _sendConfirmationWhatsApp,
                      icon: const Icon(Icons.chat_outlined),
                      label: Text(l10n.sendWhatsAppConfirmationButton),
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.78),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              final existing = widget.existing!;
                              final updated =
                                  await NormalizeContactPhoneDialog.show(
                                    context,
                                    clientId:
                                        _selectedContact?.clientId ??
                                        existing.clientId,
                                    clientName:
                                        _selectedContact?.displayName ??
                                        existing.clientName,
                                    clientGoogleContactId:
                                        _selectedContact?.id ??
                                        existing.clientGoogleContactId,
                                    initialRawPhone:
                                        _selectedContact?.rawPhone ??
                                        existing.clientRawPhone,
                                    initialPhoneE164:
                                        _selectedContact?.phoneE164 ??
                                        existing.clientPhoneE164,
                                    appointment: existing,
                                    reminderTemplateBody: ref.read(
                                      responseTemplateBodyProvider,
                                    ),
                                  );
                              if (updated != null && mounted) {
                                setState(() {
                                  _selectedContact = ContactEntity(
                                    id: updated.googleContactId,
                                    clientId: updated.id,
                                    clientSyncId: updated.syncId,
                                    displayName: updated.name,
                                    rawPhone: updated.rawPhone,
                                    phoneE164: updated.phoneE164,
                                    isGoogleAccount:
                                        updated.googleContactId != null,
                                  );
                                });
                              }
                            },
                      icon: const Icon(Icons.comments_disabled_outlined),
                      label: Text(l10n.reminderDisabledNoPhoneHint),
                    ),
                  ],
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () => _save(singularLower, prefs, dayAppointments),
                  icon: _isSubmitting
                      ? const ExpressiveWavyCircularIndicator.compact(size: 18)
                      : const Icon(Icons.check_rounded),
                  label: Text(
                    _isEditing
                        ? l10n.saveChangesButton
                        : l10n.scheduleAppointmentButton,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
