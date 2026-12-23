import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/appearance_controller.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/security/data/biometric_auth_service.dart';
import 'package:nudge/features/security/domain/security_preferences.dart';
import 'package:nudge/features/security/presentation/security_controller.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/data/worker_attachments_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/screens/worker_detail_screen.dart';
import 'package:nudge/features/settings/presentation/widgets/break_editor_sheet.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:nudge/features/updates/presentation/widgets/app_update_dialog.dart';
import 'package:nudge/features/widgets/home_widget_sync_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared Pixel Material 3 customization section cards used by BOTH
/// [SettingsScreen] and [OnboardingScreen] so new features and setting changes
/// remain automatically consistent across onboarding and settings.
class SettingsSectionCard extends StatelessWidget {
  const SettingsSectionCard({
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
                ExpressiveIconBadge(
                  icon: icon,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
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

/// Customizable contact terminology card (e.g. Clientes / Pacientes / Alumnos).
class ClientLabelCustomizationCard extends ConsumerStatefulWidget {
  const ClientLabelCustomizationCard({super.key});

  @override
  ConsumerState<ClientLabelCustomizationCard> createState() =>
      _ClientLabelCustomizationCardState();
}

class _ClientLabelCustomizationCardState
    extends ConsumerState<ClientLabelCustomizationCard> {
  final FocusNode _pluralFocusNode = FocusNode();
  final FocusNode _singularFocusNode = FocusNode();
  late final TextEditingController _pluralController;
  late final TextEditingController _singularController;

  String? _lastSyncedPrefsSignature;
  bool _customLabelMode = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _pluralController = TextEditingController();
    _singularController = TextEditingController();
  }

  @override
  void dispose() {
    _pluralFocusNode.dispose();
    _singularFocusNode.dispose();
    _pluralController.dispose();
    _singularController.dispose();
    super.dispose();
  }

  void _syncFromPreferences(AppPreferencesEntity prefs, AppLocalizations l10n) {
    final signature =
        '${prefs.updatedAt.millisecondsSinceEpoch}|'
        '${prefs.clientLabelPlural}|${prefs.clientLabelSingular}';
    if (_lastSyncedPrefsSignature == signature) {
      return;
    }
    if (_pluralFocusNode.hasFocus || _singularFocusNode.hasFocus) {
      return;
    }

    _pluralController.text = prefs.clientLabelPlural;
    _singularController.text = prefs.clientLabelSingular;
    final matchesPreset = l10n.clientLabelPresets.any(
      ((String, String) preset) =>
          preset.$1.toLowerCase() == prefs.clientLabelPlural.toLowerCase() &&
          preset.$2.toLowerCase() == prefs.clientLabelSingular.toLowerCase(),
    );
    _customLabelMode = !matchesPreset;
    _lastSyncedPrefsSignature = signature;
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
    setState(() => _isSaving = true);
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
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _applyPreset(String plural, String singular) async {
    await HapticFeedback.lightImpact();
    setState(() => _customLabelMode = false);
    _pluralController.text = plural;
    _singularController.text = singular;
    await _saveLabels();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    _syncFromPreferences(prefs, l10n);

    return SettingsSectionCard(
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
                  onSelected: (_) => _applyPreset(preset.$1, preset.$2),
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
                    focusNode: _singularFocusNode,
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
                onPressed: _isSaving ? null : _saveLabels,
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.saveNameButton),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Customizable multi-worker / solo mode card with worker editor & Calendar colors.
class MultiWorkerCustomizationCard extends ConsumerWidget {
  const MultiWorkerCustomizationCard({super.key});

  void _triggerCalendarReconcileInBackground(WidgetRef ref) {
    final auth = ref.read(authControllerProvider);
    final sync = ref.read(syncControllerProvider);
    if (!auth.isSignedIn || !sync.isOnline || sync.isSyncing) {
      return;
    }
    unawaited(ref.read(syncControllerProvider.notifier).syncNow(silent: true));
  }

  Future<void> _toggleMultiWorker(
    BuildContext context,
    WidgetRef ref,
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
    if (!enabled) {
      ref.read(selectedWorkerFilterProvider.notifier).state = null;
    }
    await ref
        .read(settingsRepositoryProvider)
        .saveMultiWorkerSettings(enabled: enabled, workers: workers);
    _triggerCalendarReconcileInBackground(ref);
  }

  Future<void> _addDefaultWorker(
    BuildContext context,
    WidgetRef ref,
    AppPreferencesEntity prefs,
  ) async {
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
    BuildContext context,
    WidgetRef ref,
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
                      spacing: 4,
                      runSpacing: 4,
                      children: WorkerColorPalette.options
                          .map((WorkerColorOption option) {
                            final selected = option.colorId == selectedColorId;
                            return Semantics(
                              label: l10n.workerColorName(option),
                              selected: selected,
                              button: true,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setDialogState(
                                    () => selectedColorId = option.colorId,
                                  );
                                },
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Center(
                                    child: AnimatedContainer(
                                      duration: ExpressiveMotion.duration(
                                        dialogContext,
                                        const Duration(milliseconds: 160),
                                      ),
                                      curve: ExpressiveMotion.curve(
                                        dialogContext,
                                      ),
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
                        notes: existing?.notes ?? '',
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
      _triggerCalendarReconcileInBackground(ref);
    }
  }

  Future<void> _deleteWorker(
    BuildContext context,
    WidgetRef ref,
    AppPreferencesEntity prefs,
    WorkerProfile worker,
  ) async {
    if (prefs.workers.length <= 1) {
      return;
    }
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    if (!context.mounted) {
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
    if (ref.read(selectedWorkerFilterProvider) == worker.id) {
      ref.read(selectedWorkerFilterProvider.notifier).state = null;
    }
    final updated = prefs.workers
        .where((WorkerProfile w) => w.id != worker.id)
        .toList(growable: false);
    await ref
        .read(workerAttachmentsRepositoryProvider)
        .deleteAttachmentsForWorker(worker.id);
    await ref
        .read(settingsRepositoryProvider)
        .saveMultiWorkerSettings(
          enabled: prefs.multiWorkerEnabled,
          workers: updated,
        );
    final remainingBreaks = prefs.schedule.breaks
        .where((ScheduleBreak b) => b.workerId != worker.id)
        .toList(growable: false);
    if (remainingBreaks.length != prefs.schedule.breaks.length) {
      await ref
          .read(settingsRepositoryProvider)
          .saveSchedule(prefs.schedule.copyWith(breaks: remainingBreaks));
    }
    _triggerCalendarReconcileInBackground(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final attachmentCounts =
        ref.watch(workerAttachmentCountsProvider).valueOrNull ??
        const <String, int>{};

    return SettingsSectionCard(
      icon: Icons.groups_outlined,
      title: l10n.multiWorkerSectionTitle,
      subtitle: l10n.multiWorkerSectionSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: prefs.multiWorkerEnabled,
            onChanged: (bool val) =>
                _toggleMultiWorker(context, ref, prefs, val),
            title: Text(l10n.enableMultiWorkerTitle),
            subtitle: Text(l10n.enableMultiWorkerSubtitle),
          ),
          if (prefs.multiWorkerEnabled) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        : () => _deleteWorker(
                            context,
                            ref,
                            prefs,
                            prefs.workers.last,
                          ),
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
                        : () => _addDefaultWorker(context, ref, prefs),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final worker in prefs.workers)
              Builder(
                builder: (BuildContext context) {
                  final fileCount = attachmentCounts[worker.id] ?? 0;
                  final subtitleParts = <String>[
                    l10n.workerColorName(
                      WorkerColorPalette.byColorId(worker.colorId),
                    ),
                    if (fileCount > 0) l10n.attachmentsCount(fileCount),
                    if (worker.notes.trim().isNotEmpty)
                      l10n.workerHasNotesBadge,
                  ];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      WorkerDetailScreen.push(context, worker.id);
                    },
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
                    subtitle: Text(subtitleParts.join(' · ')),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: l10n.workerNotesAndFilesTooltip,
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            WorkerDetailScreen.push(context, worker.id);
                          },
                          icon: const Icon(Icons.folder_outlined),
                        ),
                        IconButton(
                          tooltip: l10n.edit,
                          onPressed: () => _openWorkerDialog(
                            context,
                            ref,
                            prefs,
                            existing: worker,
                          ),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: l10n.delete,
                          onPressed: prefs.workers.length <= 1
                              ? null
                              : () =>
                                    _deleteWorker(context, ref, prefs, worker),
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
                  );
                },
              ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: prefs.workers.length >= 20
                    ? null
                    : () => _openWorkerDialog(context, ref, prefs),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: Text(l10n.addWorkerButton),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Customizable services / appointment reasons card.
class ServicesCustomizationCard extends ConsumerWidget {
  const ServicesCustomizationCard({super.key});

  Future<void> _openServiceDialog(
    BuildContext context,
    WidgetRef ref,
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
    WidgetRef ref,
    AppPreferencesEntity prefs,
    CustomServiceItem item,
  ) async {
    await HapticFeedback.lightImpact();
    final updated = prefs.services
        .where((CustomServiceItem s) => s.id != item.id)
        .toList(growable: false);
    await ref.read(settingsRepositoryProvider).saveServices(updated);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );

    return SettingsSectionCard(
      icon: Icons.medical_services_outlined,
      title: l10n.servicesSectionTitle,
      subtitle: l10n.servicesSectionSubtitle,
      trailing: FilledButton.tonalIcon(
        onPressed: () => _openServiceDialog(context, ref, prefs),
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
                            onPressed: () => _openServiceDialog(
                              context,
                              ref,
                              prefs,
                              existing: item,
                            ),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: l10n.delete,
                            onPressed: () => _deleteService(ref, prefs, item),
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
    );
  }
}

/// Customizable appointment hours & slot intervals card.
class ScheduleCustomizationCard extends ConsumerStatefulWidget {
  const ScheduleCustomizationCard({super.key});

  @override
  ConsumerState<ScheduleCustomizationCard> createState() =>
      _ScheduleCustomizationCardState();
}

class _ScheduleCustomizationCardState
    extends ConsumerState<ScheduleCustomizationCard> {
  TimeOfDay _rangeStart = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _rangeEnd = const TimeOfDay(hour: 18, minute: 0);
  int _intervalMinutes = AppConstants.defaultSlotDurationMinutes;
  int? _lastSyncedDuration;

  void _syncDuration(AppPreferencesEntity prefs) {
    final duration = prefs.schedule.defaultSlotDurationMinutes;
    if (_lastSyncedDuration != duration) {
      _intervalMinutes = duration;
      _lastSyncedDuration = duration;
    }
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

  Future<void> _deleteBreak(
    AppPreferencesEntity prefs,
    ScheduleBreak item,
  ) async {
    await HapticFeedback.lightImpact();
    final updated = prefs.schedule.breaks
        .where((ScheduleBreak b) => b.id != item.id)
        .toList(growable: false);
    await ref
        .read(settingsRepositoryProvider)
        .saveSchedule(prefs.schedule.copyWith(breaks: updated));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    _syncDuration(prefs);

    final previewCount = ScheduleConfig.generateSlots(
      startMinutes: _rangeStart.hour * 60 + _rangeStart.minute,
      endMinutes: _rangeEnd.hour * 60 + _rangeEnd.minute,
      intervalMinutes: _intervalMinutes,
    ).length;

    return SettingsSectionCard(
      icon: Icons.schedule_rounded,
      title: l10n.schedulesSectionTitle,
      subtitle: l10n.schedulesSectionSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.quickGeneratorTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(l10n.fromTimeChip(_rangeStart.format(context))),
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
          Text(l10n.slotDurationLabel, style: theme.textTheme.labelMedium),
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
                    ? () =>
                          _generateScheduleSlots(prefs, mergeWithExisting: true)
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
                      label: Text(ScheduleConfig.formatMinutesOfDay(mins)),
                      onDeleted: () => _removeSlot(prefs, mins),
                    );
                  })
                  .toList(growable: false),
            ),
          const Divider(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  prefs.schedule.breaks.isEmpty
                      ? l10n.breaksSectionTitle
                      : '${l10n.breaksSectionTitle} (${prefs.schedule.breaks.length})',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => BreakEditorSheet.show(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.add),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.breaksSectionSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          if (prefs.schedule.breaks.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                borderRadius: PixelShapes.inputBorderRadius,
              ),
              child: Text(
                l10n.noBreaksConfiguredMessage,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            Column(
              children: [
                for (final item in prefs.schedule.breaks)
                  Builder(
                    builder: (BuildContext context) {
                      final assignedWorker = prefs.isMultiWorkerActive
                          ? prefs.workerById(item.workerId)
                          : null;
                      final startStr = ScheduleConfig.formatMinutesOfDay(
                        item.startMinutes,
                      );
                      final endStr = item.endMinutes >= 24 * 60
                          ? '24:00'
                          : ScheduleConfig.formatMinutesOfDay(item.endMinutes);
                      final scopeSuffix = prefs.isMultiWorkerActive
                          ? ' · ${assignedWorker?.name ?? l10n.allWorkersBreakOption}'
                          : '';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ExpressiveIconBadge(
                          icon: Icons.free_breakfast_rounded,
                          backgroundColor: assignedWorker != null
                              ? Color(assignedWorker.colorValue)
                                    .withValues(alpha: 0.16)
                              : colorScheme.secondaryContainer,
                          foregroundColor: assignedWorker != null
                              ? Color(assignedWorker.colorValue)
                              : colorScheme.onSecondaryContainer,
                          size: 38,
                          iconSize: 18,
                        ),
                        title: Text(
                          '$startStr - $endStr · ${l10n.breakDisplayLabel(item)}',
                        ),
                        subtitle: Text(
                          '${l10n.formatBreakRecurrence(item)}$scopeSuffix',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l10n.edit,
                              onPressed: () => BreakEditorSheet.show(
                                context,
                                existing: item,
                              ),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: l10n.delete,
                              onPressed: () => _deleteBreak(prefs, item),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Customizable vacations and non-working days card.
class NonWorkingPeriodsCustomizationCard extends ConsumerWidget {
  const NonWorkingPeriodsCustomizationCard({super.key});

  Future<void> _openPeriodDialog(
    BuildContext context,
    WidgetRef ref,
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

  Future<void> _deletePeriod(
    WidgetRef ref,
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );

    return SettingsSectionCard(
      icon: Icons.beach_access_outlined,
      title: l10n.nonWorkingSectionTitle,
      subtitle: l10n.nonWorkingSectionSubtitle,
      trailing: FilledButton.tonalIcon(
        onPressed: () => _openPeriodDialog(context, ref, prefs),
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
                        ? DateFormatters.formatShortDate(period.startDateTime)
                        : '${DateFormatters.formatShortDate(period.startDateTime)} – '
                              '${DateFormatters.formatShortDate(period.endDateTime)}';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        foregroundColor: colorScheme.onSurfaceVariant,
                        child: const Icon(Icons.beach_access_rounded, size: 18),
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
                            onPressed: () => _openPeriodDialog(
                              context,
                              ref,
                              prefs,
                              existing: period,
                            ),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: l10n.delete,
                            onPressed: () => _deletePeriod(ref, prefs, period),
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
    );
  }
}

/// Shared app updates configuration card used by BOTH [SettingsScreen] and
/// [OnboardingScreen] so the automatic-updates toggle stays consistent
/// between first-run onboarding and Settings.
class AppUpdatesCustomizationCard extends ConsumerWidget {
  const AppUpdatesCustomizationCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final updateState = ref.watch(appUpdateControllerProvider);
    final available = updateState.availableUpdate;
    final totalBytes = available == null
        ? updateState.totalBytes
        : (updateState.totalBytes > 0
              ? updateState.totalBytes
              : available.apkSizeBytes);
    final downloadedMb = (updateState.receivedBytes / (1024 * 1024))
        .toStringAsFixed(1);
    final totalMb = totalBytes > 0
        ? (totalBytes / (1024 * 1024)).toStringAsFixed(1)
        : '?';

    return SettingsSectionCard(
      icon: Icons.system_update_outlined,
      title: l10n.appUpdatesSectionTitle,
      subtitle: l10n.appUpdatesSectionSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: updateState.autoDownloadEnabled,
            onChanged: (bool value) {
              HapticFeedback.lightImpact();
              unawaited(
                ref
                    .read(appUpdateControllerProvider.notifier)
                    .setAutoDownloadEnabled(value),
              );
            },
            title: Text(
              l10n.autoUpdatesToggleTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              l10n.autoUpdatesToggleSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (!compact) ...[
            const Divider(height: 20),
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
                    backgroundColor: updateState.isReadyToInstall
                        ? colorScheme.tertiaryContainer
                        : colorScheme.secondaryContainer,
                    labelStyle: theme.textTheme.labelMedium?.copyWith(
                      color: updateState.isReadyToInstall
                          ? colorScheme.onTertiaryContainer
                          : colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            if (updateState.isDownloading) ...[
              const SizedBox(height: 12),
              ExpressiveWavyProgressIndicator(
                value: updateState.downloadProgress,
                animateWave: true,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.downloadingUpdateProgress(
                  updateState.downloadPercent,
                  downloadedMb,
                  totalMb,
                ),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.downloadContinuesInBackgroundHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ] else if (updateState.isReadyToInstall) ...[
              const SizedBox(height: 8),
              Text(
                l10n.updateDownloadedReadyMessage,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.tertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ] else if (updateState.checkedUpToDate && available == null) ...[
              const SizedBox(height: 6),
              Text(
                l10n.appUpToDateMessage,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              l10n.apkStorageAutoCleanNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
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
                if (updateState.isDownloading) ...[
                  FilledButton.tonalIcon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      AppUpdateDialog.show(context);
                    },
                    icon: const Icon(Icons.downloading_rounded, size: 18),
                    label: Text(l10n.viewProgressButton),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      ref
                          .read(appUpdateControllerProvider.notifier)
                          .cancelDownload();
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: Text(l10n.cancelDownloadButton),
                  ),
                ] else ...[
                  if (available != null)
                    FilledButton.icon(
                      onPressed: () async {
                        await HapticFeedback.lightImpact();
                        if (!context.mounted) {
                          return;
                        }
                        if (updateState.isReadyToInstall) {
                          final outcome = await ref
                              .read(appUpdateControllerProvider.notifier)
                              .retryInstallDownloadedApk();
                          if (outcome != ApkInstallLaunchResult.launched &&
                              context.mounted) {
                            await AppUpdateDialog.show(
                              context,
                              installReadyPrompt: true,
                            );
                          }
                        } else {
                          await AppUpdateDialog.show(context);
                        }
                      },
                      icon: Icon(
                        updateState.isReadyToInstall
                            ? Icons.install_mobile_rounded
                            : Icons.download_rounded,
                        size: 18,
                      ),
                      label: Text(
                        updateState.isReadyToInstall
                            ? l10n.installNowButton
                            : l10n.updateDialogTitle(available.version.display),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: updateState.isChecking
                        ? null
                        : () async {
                            await HapticFeedback.lightImpact();
                            final hasUpdate = await ref
                                .read(appUpdateControllerProvider.notifier)
                                .checkForUpdate(silent: false);
                            if (hasUpdate && context.mounted) {
                              final current = ref.read(
                                appUpdateControllerProvider,
                              );
                              if (!current.isDownloading) {
                                await AppUpdateDialog.show(
                                  context,
                                  installReadyPrompt: current.isReadyToInstall,
                                );
                              }
                            }
                          },
                    icon: updateState.isChecking
                        ? const ExpressiveWavyCircularIndicator.compact(
                            size: 18,
                          )
                        : const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      updateState.isChecking
                          ? l10n.checkingForUpdates
                          : l10n.checkForUpdatesButton,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared customization card for theme mode, system Material You colors, accent
/// color presets, and pitch-black AMOLED surfaces.
class AppearanceCustomizationCard extends ConsumerWidget {
  const AppearanceCustomizationCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final prefs = ref.watch(appearanceControllerProvider);
    final controller = ref.read(appearanceControllerProvider.notifier);

    return SettingsSectionCard(
      icon: Icons.palette_outlined,
      title: l10n.personalizationSectionTitle,
      subtitle: l10n.personalizationSectionSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact) ...[
            _AppearanceLivePreview(prefs: prefs, isDark: isDark),
            const SizedBox(height: 16),
          ],
          Text(
            l10n.themeModeLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: math.max(0, constraints.maxWidth),
                  ),
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: <ButtonSegment<ThemeMode>>[
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text(l10n.themeModeSystem),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text(l10n.themeModeLight),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text(l10n.themeModeDark),
                      ),
                    ],
                    selected: <ThemeMode>{prefs.themeMode},
                    onSelectionChanged: (Set<ThemeMode> selection) {
                      if (selection.isEmpty) {
                        return;
                      }
                      HapticFeedback.lightImpact();
                      controller.setThemeMode(selection.first);
                    },
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          ExpressiveGroupedSection(
            itemColor: colorScheme.surfaceContainerHighest.withValues(
              alpha: isDark ? 0.55 : 0.45,
            ),
            children: [
              SwitchListTile(
                secondary: Icon(
                  Icons.auto_awesome_rounded,
                  color: prefs.useDynamicColor
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  l10n.dynamicColorTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(l10n.dynamicColorSubtitle),
                value: prefs.useDynamicColor,
                onChanged: (bool value) {
                  HapticFeedback.lightImpact();
                  controller.setUseDynamicColor(value);
                },
              ),
              SwitchListTile(
                secondary: Icon(
                  Icons.contrast_rounded,
                  color: prefs.useAmoledBlack
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  l10n.amoledBlackTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  prefs.useAmoledBlack && prefs.themeMode == ThemeMode.light
                      ? l10n.amoledBlackLightModeNote
                      : l10n.amoledBlackSubtitle,
                ),
                value: prefs.useAmoledBlack,
                onChanged: (bool value) {
                  HapticFeedback.lightImpact();
                  controller.setUseAmoledBlack(value);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l10n.accentColorPaletteLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            prefs.useDynamicColor
                ? l10n.accentColorDynamicHint
                : l10n.accentColorCustomHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final preset in AppearancePreferences.colorPresets)
                _ThemeColorSwatch(
                  preset: preset,
                  label: preset.labelFor(isEnglish: l10n.isEnglish),
                  isSelected:
                      !prefs.useDynamicColor &&
                      prefs.seedColorValue == preset.colorValue,
                  dimmed: prefs.useDynamicColor,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    controller.selectSeedColor(preset.colorValue);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppearanceLivePreview extends StatelessWidget {
  const _AppearanceLivePreview({required this.prefs, required this.isDark});

  final AppearancePreferences prefs;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.canvasColor(colorScheme),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.personalizationPreviewTitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (isDark && prefs.useAmoledBlack)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: PixelShapes.pillBorderRadius,
                  ),
                  child: Text(
                    l10n.amoledActiveBadge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.cardSurfaceColor(colorScheme),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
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
                    '10:00',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.personalizationPreviewSampleAppointment,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 14,
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  child: const Icon(Icons.check_rounded, size: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeColorSwatch extends StatelessWidget {
  const _ThemeColorSwatch({
    required this.preset,
    required this.label,
    required this.isSelected,
    required this.dimmed,
    required this.onTap,
  });

  final AppThemeColorPreset preset;
  final String label;
  final bool isSelected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final swatchBrightness = ThemeData.estimateBrightnessForColor(preset.color);
    final checkColor = swatchBrightness == Brightness.dark
        ? Colors.white
        : Colors.black;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: AnimatedContainer(
              duration: ExpressiveMotion.duration(
                context,
                ExpressiveMotion.fastDuration,
              ),
              width: 48,
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.outlineVariant.withValues(alpha: 0.45),
                  width: isSelected ? 2.5 : 1,
                ),
              ),
              child: Opacity(
                opacity: dimmed ? 0.8 : 1.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: preset.color,
                  ),
                  child: isSelected
                      ? Icon(Icons.check_rounded, size: 20, color: checkColor)
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared biometric app lock card allowing Mercado Pago-style instant face
/// unlock (default) or explicit touch confirmation, fallback PIN, re-lock delay,
/// and widget privacy protection.
class SecurityCustomizationCard extends ConsumerWidget {
  const SecurityCustomizationCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final lockState = ref.watch(securityLockControllerProvider);
    final controller = ref.read(securityLockControllerProvider.notifier);
    final prefs = lockState.prefs;
    final capability = lockState.capability;
    final isDark = theme.brightness == Brightness.dark;

    void showUnchangedSnack() {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.biometricSettingUnchangedMessage)),
      );
    }

    return SettingsSectionCard(
      icon: Icons.lock_outline_rounded,
      title: l10n.securitySectionTitle,
      subtitle: l10n.securitySectionSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (capability != null && capability.isEnrolled) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color:
                    (capability.hasBiometricReady
                            ? colorScheme.primaryContainer
                            : colorScheme.secondaryContainer)
                        .withValues(alpha: 0.55),
                borderRadius: PixelShapes.inputBorderRadius,
              ),
              child: Row(
                children: [
                  Icon(
                    capability.hasBiometricReady
                        ? Icons.face_retouching_natural_rounded
                        : Icons.pin_outlined,
                    size: 18,
                    color: capability.hasBiometricReady
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      capability.hasBiometricReady
                          ? l10n.biometricCapabilityBiometricAndPin
                          : l10n.biometricCapabilityPinOnly,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: capability.hasBiometricReady
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          ExpressiveGroupedSection(
            itemColor: colorScheme.surfaceContainerHighest.withValues(
              alpha: isDark ? 0.55 : 0.45,
            ),
            children: [
              SwitchListTile(
                secondary: Icon(
                  prefs.biometricLockEnabled
                      ? Icons.verified_user_rounded
                      : Icons.shield_outlined,
                  color: prefs.biometricLockEnabled
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  l10n.biometricLockToggleTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(l10n.biometricLockToggleSubtitle),
                value: prefs.biometricLockEnabled,
                onChanged: lockState.isAuthenticating
                    ? null
                    : (bool enable) async {
                        await HapticFeedback.lightImpact();
                        final result = await controller.setBiometricLockEnabled(
                          enable,
                          l10n: l10n,
                        );
                        if (!context.mounted) {
                          return;
                        }
                        if (enable &&
                            (result.status == BiometricAuthStatus.notEnrolled ||
                                result.status ==
                                    BiometricAuthStatus.unavailable)) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.biometricUnavailableError),
                            ),
                          );
                        } else if (!result.succeeded) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.biometricAuthFailedMessage),
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                enable
                                    ? l10n.biometricLockEnabledMessage
                                    : l10n.biometricLockDisabledMessage,
                              ),
                            ),
                          );
                        }
                      },
              ),
              if (prefs.biometricLockEnabled)
                SwitchListTile(
                  secondary: Icon(
                    Icons.visibility_off_outlined,
                    color: prefs.hideWidgetDetailsWhenLocked
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    l10n.hideWidgetsWhenLockedTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(l10n.hideWidgetsWhenLockedSubtitle),
                  value: prefs.hideWidgetDetailsWhenLocked,
                  onChanged: lockState.isAuthenticating
                      ? null
                      : (bool value) async {
                          await HapticFeedback.lightImpact();
                          final updated = await controller
                              .setHideWidgetDetailsWhenLocked(
                                value,
                                l10n: l10n,
                              );
                          if (!updated) {
                            showUnchangedSnack();
                          }
                        },
                ),
            ],
          ),
          if (prefs.biometricLockEnabled || !compact) ...[
            const SizedBox(height: 14),
            Text(
              l10n.biometricModeLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            RadioGroup<BiometricConfirmationMode>(
              groupValue: prefs.confirmationMode,
              onChanged: (BiometricConfirmationMode? value) async {
                if (value == null || lockState.isAuthenticating) {
                  return;
                }
                await HapticFeedback.lightImpact();
                final updated = await controller.setConfirmationMode(
                  value,
                  l10n: l10n,
                );
                if (!updated) {
                  showUnchangedSnack();
                }
              },
              child: ExpressiveGroupedSection(
                itemColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.5 : 0.4,
                ),
                children: [
                  RadioListTile<BiometricConfirmationMode>(
                    value: BiometricConfirmationMode.instant,
                    title: Text(
                      l10n.biometricModeInstantTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(l10n.biometricModeInstantSubtitle),
                  ),
                  RadioListTile<BiometricConfirmationMode>(
                    value: BiometricConfirmationMode.confirmButton,
                    title: Text(
                      l10n.biometricModeConfirmTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(l10n.biometricModeConfirmSubtitle),
                  ),
                ],
              ),
            ),
            if (!compact) ...[
              const SizedBox(height: 14),
              Text(
                l10n.biometricTimeoutLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final sec in SecurityPreferences.timeoutOptionsSeconds)
                    ChoiceChip(
                      label: Text(l10n.biometricTimeoutSecondsLabel(sec)),
                      selected: prefs.lockTimeoutSeconds == sec,
                      onSelected: lockState.isAuthenticating
                          ? null
                          : (_) async {
                              await HapticFeedback.lightImpact();
                              final updated = await controller
                                  .setLockTimeoutSeconds(sec, l10n: l10n);
                              if (!updated) {
                                showUnchangedSnack();
                              }
                            },
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Shared card allowing users to pin Nudge's Android home screen widgets.
class WidgetsCustomizationCard extends ConsumerWidget {
  const WidgetsCustomizationCard({super.key});

  Future<void> _pin(
    BuildContext context,
    WidgetRef ref,
    NudgeHomeWidgetKind kind,
  ) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    final requested = await ref
        .read(homeWidgetSyncServiceProvider)
        .requestPinWidget(kind);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          requested
              ? l10n.widgetPinRequestedMessage
              : l10n.widgetPinUnsupportedMessage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SettingsSectionCard(
      icon: Icons.widgets_outlined,
      title: l10n.widgetsSectionTitle,
      subtitle: l10n.widgetsSectionSubtitle,
      child: ExpressiveGroupedSection(
        children: [
          ListTile(
            leading: ExpressiveIconBadge(
              icon: Icons.schedule_rounded,
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
            ),
            title: Text(
              l10n.widgetNextTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: Text(l10n.widgetNextSubtitle),
            trailing: FilledButton.tonal(
              onPressed: () =>
                  _pin(context, ref, NudgeHomeWidgetKind.nextAppointment),
              child: Text(l10n.addWidgetButton),
            ),
          ),
          ListTile(
            leading: ExpressiveIconBadge(
              icon: Icons.view_agenda_outlined,
              backgroundColor: colorScheme.secondaryContainer,
              foregroundColor: colorScheme.onSecondaryContainer,
            ),
            title: Text(
              l10n.widgetTodayTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: Text(l10n.widgetTodaySubtitle),
            trailing: FilledButton.tonal(
              onPressed: () =>
                  _pin(context, ref, NudgeHomeWidgetKind.todayAgenda),
              child: Text(l10n.addWidgetButton),
            ),
          ),
          ListTile(
            leading: ExpressiveIconBadge(
              icon: Icons.dashboard_outlined,
              backgroundColor: colorScheme.tertiaryContainer,
              foregroundColor: colorScheme.onTertiaryContainer,
            ),
            title: Text(
              l10n.widgetSummaryTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: Text(l10n.widgetSummarySubtitle),
            trailing: FilledButton.tonal(
              onPressed: () =>
                  _pin(context, ref, NudgeHomeWidgetKind.remindersSummary),
              child: Text(l10n.addWidgetButton),
            ),
          ),
        ],
      ),
    );
  }
}

/// Voluntary PayPal supporter badge card linking strictly to the configured
/// HTTPS PayPal QR URL.
class SupporterBadgeCard extends ConsumerWidget {
  const SupporterBadgeCard({super.key});

  Future<void> _openPayPal(BuildContext context) async {
    final l10n = context.l10n;
    await HapticFeedback.lightImpact();
    final uri = Uri.parse(AppConstants.supportPayPalUrl);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.supporterOpenError)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final lockState = ref.watch(securityLockControllerProvider);
    final badgeActive = lockState.prefs.supporterBadgeEnabled;
    final controller = ref.read(securityLockControllerProvider.notifier);

    return SettingsSectionCard(
      icon: Icons.favorite_outline_rounded,
      title: l10n.supporterSectionTitle,
      subtitle: l10n.supporterSectionSubtitle,
      trailing: badgeActive
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer,
                borderRadius: PixelShapes.pillBorderRadius,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    size: 14,
                    color: colorScheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    l10n.supporterBadgeLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onTertiaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: () => _openPayPal(context),
            icon: const Icon(Icons.volunteer_activism_rounded, size: 18),
            label: Text(l10n.supporterPayPalButton),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(
              Icons.workspace_premium_outlined,
              color: badgeActive
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            title: Text(
              l10n.supporterToggleTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(l10n.supporterToggleSubtitle),
            value: badgeActive,
            onChanged: (bool value) {
              HapticFeedback.lightImpact();
              controller.setSupporterBadgeEnabled(value);
            },
          ),
        ],
      ),
    );
  }
}

/// Companion Web overview card describing how the desktop web app connects to
/// the exact same Firestore workspace.
class WebCompanionCard extends StatelessWidget {
  const WebCompanionCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SettingsSectionCard(
      icon: Icons.laptop_mac_rounded,
      title: l10n.webCompanionSectionTitle,
      subtitle: l10n.webCompanionSectionSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: PixelShapes.inputBorderRadius,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.webCompanionHowItWorks,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.webCompanionFolderHint,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
