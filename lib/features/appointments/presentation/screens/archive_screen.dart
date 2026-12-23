import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/features/appointments/domain/archive_filter.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/appointments/presentation/widgets/appointment_card.dart';
import 'package:nudge/features/appointments/presentation/widgets/appointment_detail_sheet.dart';
import 'package:nudge/features/contacts/presentation/widgets/normalize_contact_phone_dialog.dart';
import 'package:nudge/features/exports/presentation/export_report_sheet.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/presentation/send_message_template_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Archive screen displaying past appointments and a chronological booking
/// archive of all scheduled appointments ordered from most recently booked.
class ArchiveScreen extends ConsumerStatefulWidget {
  const ArchiveScreen({super.key});

  @override
  ConsumerState<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends ConsumerState<ArchiveScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;
  ArchiveViewMode _viewMode = ArchiveViewMode.past;
  ArchivePeriodMode _mode = ArchivePeriodMode.allCurrentYear;
  DateTime _anchorDate = DateFormatters.startOfDay(DateTime.now());
  String _searchQuery = '';
  String? _selectedWorkerFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(_handleTabChange);
  }

  void _handleTabChange() {
    final nextView = _tabController.index == 0
        ? ArchiveViewMode.past
        : ArchiveViewMode.booked;
    if (nextView != _viewMode && mounted) {
      setState(() => _viewMode = nextView);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectMode(ArchivePeriodMode nextMode) {
    HapticFeedback.lightImpact();
    setState(() {
      _mode = nextMode;
      _anchorDate = DateFormatters.startOfDay(DateTime.now());
    });
  }

  void _stepPeriod(int delta) {
    HapticFeedback.lightImpact();
    setState(() {
      _anchorDate = ArchiveFilter.stepPeriod(
        mode: _mode,
        anchorDate: _anchorDate,
        delta: delta,
      );
    });
  }

  String _formatPeriodTitle(
    AppLocalizations l10n,
    ArchivePeriodMode mode,
    DateTime anchor,
  ) {
    return switch (mode) {
      ArchivePeriodMode.allCurrentYear => l10n.yearHeading(DateTime.now().year),
      ArchivePeriodMode.week =>
        '${DateFormatters.formatShortDate(ArchiveFilter.startOfWeek(anchor))} - '
            '${DateFormatters.formatShortDate(ArchiveFilter.endOfWeekInclusive(anchor))}',
      ArchivePeriodMode.month => DateFormatters.formatMonthYear(anchor),
      ArchivePeriodMode.year => '${anchor.year}',
    };
  }

  Future<void> _sendConfirmation(
    BuildContext context,
    AppointmentEntity appointment,
  ) async {
    final prefs = ref.read(appPreferencesProvider).valueOrNull;
    final workerName = (prefs != null && prefs.isMultiWorkerActive)
        ? (prefs.workerById(appointment.workerId)?.name ?? '')
        : '';
    await SendMessageTemplateSheet.showForAppointment(
      context,
      appointment: appointment,
      workerName: workerName,
    );
  }

  Future<void> _openAppointmentDetails(
    BuildContext context,
    AppointmentEntity appt,
  ) async {
    final toEdit = await AppointmentDetailSheet.show(
      context,
      appointment: appt,
    );
    if (toEdit != null && context.mounted) {
      await AppointmentFormSheet.show(
        context,
        initialDate: DateFormatters.startOfDay(toEdit.startTime),
        existing: toEdit,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final now = DateTime.now();
    final appointmentsAsync = ref.watch(allActiveAppointmentsProvider);
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final isMultiWorker = prefs.isMultiWorkerActive;
    final effectiveWorkerFilter =
        (isMultiWorker &&
            _selectedWorkerFilter != null &&
            (_selectedWorkerFilter == AppConstants.unassignedWorkerFilterId ||
                prefs.workerById(_selectedWorkerFilter) != null))
        ? _selectedWorkerFilter
        : null;

    final allAppointments =
        appointmentsAsync.valueOrNull ?? const <AppointmentEntity>[];
    final isBookedView = _viewMode == ArchiveViewMode.booked;
    final preWorker = isBookedView
        ? ArchiveFilter.filterBookedArchive(
            allAppointments: allAppointments,
            searchQuery: _searchQuery,
          )
        : ArchiveFilter.filterPast(
            allAppointments: allAppointments,
            mode: _mode,
            anchorDate: _anchorDate,
            now: now,
            searchQuery: _searchQuery,
          );
    final hasUnassignedInView =
        isMultiWorker &&
        preWorker.any(
          (AppointmentEntity a) => prefs.workerById(a.workerId) == null,
        );
    final filtered = effectiveWorkerFilter == null
        ? preWorker
        : preWorker
              .where(
                (AppointmentEntity a) =>
                    effectiveWorkerFilter ==
                        AppConstants.unassignedWorkerFilterId
                    ? prefs.workerById(a.workerId) == null
                    : a.workerId == effectiveWorkerFilter,
              )
              .toList(growable: false);
    final sections = isBookedView
        ? const <ArchiveSection>[]
        : ArchiveFilter.groupAppointments(filtered, _mode);
    final canGoForward = ArchiveFilter.canStepForward(
      mode: _mode,
      anchorDate: _anchorDate,
      now: now,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.archiveTitle),
        actions: [
          if (appointmentsAsync.hasValue) ...[
            IconButton(
              tooltip: l10n.exportReportTooltip,
              onPressed: filtered.isEmpty
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      final title = isBookedView
                          ? l10n.archiveBookedTab
                          : l10n.archivePastTab;
                      final subtitle = isBookedView
                          ? l10n.archiveTitle
                          : _formatPeriodTitle(l10n, _mode, _anchorDate);
                      ExportReportSheet.show(
                        context,
                        fileSlug: isBookedView
                            ? 'archivo-citas'
                            : 'pasadas-$subtitle',
                        reportTitle: '${l10n.archiveTitle} · $title',
                        reportSubtitle: subtitle,
                        appointments: filtered,
                        preferences: prefs,
                      );
                    },
              icon: const Icon(Icons.file_download_outlined),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: PixelShapes.pillBorderRadius,
                  ),
                  child: Text(
                    l10n.appointmentsCount(filtered.length),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
        bottom: TabBar(
          controller: _tabController,
          onTap: (_) => HapticFeedback.lightImpact(),
          tabs: [
            Tab(
              child: Text(
                l10n.archivePastTab,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Tab(
              child: Text(
                l10n.archiveBookedTab,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (String value) {
                setState(() => _searchQuery = value);
              },
              decoration: InputDecoration(
                hintText: l10n.searchArchiveHint,
                filled: true,
                fillColor: colorScheme.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: PixelShapes.pillBorderRadius,
                  borderSide: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: PixelShapes.pillBorderRadius,
                  borderSide: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: PixelShapes.pillBorderRadius,
                  borderSide: BorderSide(color: colorScheme.primary, width: 2),
                ),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: l10n.clearSearchTooltip,
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          if (!isBookedView)
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: math.max(0, constraints.maxWidth - 32),
                    ),
                    child: SegmentedButton<ArchivePeriodMode>(
                      showSelectedIcon: false,
                      segments: <ButtonSegment<ArchivePeriodMode>>[
                        ButtonSegment<ArchivePeriodMode>(
                          value: ArchivePeriodMode.allCurrentYear,
                          label: Text(l10n.allCurrentYearFilter(now.year)),
                        ),
                        ButtonSegment<ArchivePeriodMode>(
                          value: ArchivePeriodMode.week,
                          label: Text(l10n.weekFilter),
                        ),
                        ButtonSegment<ArchivePeriodMode>(
                          value: ArchivePeriodMode.month,
                          label: Text(l10n.monthFilter),
                        ),
                        ButtonSegment<ArchivePeriodMode>(
                          value: ArchivePeriodMode.year,
                          label: Text(l10n.yearFilter),
                        ),
                      ],
                      selected: <ArchivePeriodMode>{_mode},
                      onSelectionChanged: (Set<ArchivePeriodMode> selection) {
                        if (selection.isNotEmpty) {
                          _selectMode(selection.first);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          if (isMultiWorker) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: <Widget>[
                  ChoiceChip(
                    label: Text(l10n.allWorkersFilter),
                    selected: effectiveWorkerFilter == null,
                    onSelected: (_) {
                      HapticFeedback.lightImpact();
                      setState(() => _selectedWorkerFilter = null);
                    },
                  ),
                  for (final worker in prefs.workers) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      avatar: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(worker.colorValue),
                        ),
                      ),
                      label: Text(worker.name),
                      selected: effectiveWorkerFilter == worker.id,
                      onSelected: (_) {
                        HapticFeedback.lightImpact();
                        setState(() {
                          _selectedWorkerFilter =
                              effectiveWorkerFilter == worker.id
                              ? null
                              : worker.id;
                        });
                      },
                    ),
                  ],
                  if (hasUnassignedInView ||
                      effectiveWorkerFilter ==
                          AppConstants.unassignedWorkerFilterId) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(l10n.unassignedWorkerLabel),
                      selected:
                          effectiveWorkerFilter ==
                          AppConstants.unassignedWorkerFilterId,
                      onSelected: (_) {
                        HapticFeedback.lightImpact();
                        setState(() {
                          _selectedWorkerFilter =
                              effectiveWorkerFilter ==
                                  AppConstants.unassignedWorkerFilterId
                              ? null
                              : AppConstants.unassignedWorkerFilterId;
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (!isBookedView && _mode != ArchivePeriodMode.allCurrentYear) ...[
            const SizedBox(height: 10),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.cardSurfaceColor(colorScheme),
                borderRadius: PixelShapes.pillBorderRadius,
              ),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: l10n.previousPeriodTooltip,
                    onPressed: () => _stepPeriod(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      _formatPeriodTitle(l10n, _mode, _anchorDate),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: l10n.nextPeriodTooltip,
                    onPressed: canGoForward ? () => _stepPeriod(1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: appointmentsAsync.when(
              loading: () =>
                  const Center(child: ExpressiveWavyCircularIndicator()),
              error: (_, __) => Center(child: Text(l10n.archiveLoadError)),
              data: (_) {
                if (isBookedView) {
                  if (filtered.isEmpty) {
                    return _ArchiveEmptyState(
                      icon: Icons.event_note_rounded,
                      title: l10n.noBookedAppointmentsTitle,
                      subtitle: l10n.noBookedAppointmentsSubtitle,
                    );
                  }
                  return ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      4,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext context, int index) {
                      final appt = filtered[index];
                      final assignedWorker = isMultiWorker
                          ? prefs.workerById(appt.workerId)
                          : null;
                      return _BookedAppointmentCard(
                        appointment: appt,
                        worker: assignedWorker,
                        showUnassignedBadge:
                            isMultiWorker && assignedWorker == null,
                        now: now,
                        onTap: () => _openAppointmentDetails(context, appt),
                      );
                    },
                  );
                }

                if (sections.isEmpty) {
                  return _ArchiveEmptyState(
                    icon: Icons.history_rounded,
                    title: l10n.noPastAppointmentsTitle,
                    subtitle: l10n.noPastAppointmentsSubtitle,
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: sections.length,
                  itemBuilder: (BuildContext context, int sectionIndex) {
                    final section = sections[sectionIndex];
                    return Padding(
                      padding: EdgeInsets.only(top: sectionIndex == 0 ? 4 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    section.title,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                                Text(
                                  l10n.appointmentsCount(
                                    section.appointments.length,
                                  ),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (
                            var i = 0;
                            i < section.appointments.length;
                            i++
                          ) ...[
                            if (i > 0)
                              const SizedBox(height: PixelShapes.groupedGap),
                            Builder(
                              builder: (BuildContext context) {
                                final appt = section.appointments[i];
                                final assignedWorker = isMultiWorker
                                    ? prefs.workerById(appt.workerId)
                                    : null;
                                return AppointmentCard(
                                  appointment: appt,
                                  worker: assignedWorker,
                                  borderRadius: PixelShapes.segmentedItemRadius(
                                    i,
                                    section.appointments.length,
                                  ),
                                  showUnassignedBadge:
                                      isMultiWorker && assignedWorker == null,
                                  onTap: () =>
                                      _openAppointmentDetails(context, appt),
                                  onWhatsAppTap: () =>
                                      _sendConfirmation(context, appt),
                                  onMissingPhoneTap: () =>
                                      NormalizeContactPhoneDialog.show(
                                        context,
                                        clientId: appt.clientId,
                                        clientName: appt.clientName,
                                        clientGoogleContactId:
                                            appt.clientGoogleContactId,
                                        initialRawPhone: appt.clientRawPhone,
                                        initialPhoneE164: appt.clientPhoneE164,
                                        appointment: appt,
                                        reminderTemplateBody: ref.read(
                                          responseTemplateBodyProvider,
                                        ),
                                      ),
                                  onUnconfirmTap: appt.reminderSent
                                      ? () => AppointmentCard.unconfirmWithUndo(
                                          context,
                                          ref,
                                          appt,
                                        )
                                      : null,
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ArchiveEmptyState extends StatelessWidget {
  const _ArchiveEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              child: Icon(icon, size: 30),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _BookedAppointmentCard extends StatelessWidget {
  const _BookedAppointmentCard({
    required this.appointment,
    required this.now,
    required this.onTap,
    this.worker,
    this.showUnassignedBadge = false,
  });

  final AppointmentEntity appointment;
  final DateTime now;
  final VoidCallback onTap;
  final WorkerProfile? worker;
  final bool showUnassignedBadge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasPhone = appointment.hasValidWhatsAppPhone;
    final isPast = appointment.endTime.toLocal().isBefore(now.toLocal());

    return Material(
      color: AppTheme.cardSurfaceColor(colorScheme),
      borderRadius: PixelShapes.cardBorderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: PixelShapes.cardBorderRadius,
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
                height: 84,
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
                            color: isPast
                                ? colorScheme.surfaceContainerHighest
                                : colorScheme.primaryContainer,
                            borderRadius: PixelShapes.pillBorderRadius,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isPast
                                    ? Icons.history_rounded
                                    : Icons.upcoming_rounded,
                                size: 13,
                                color: isPast
                                    ? colorScheme.onSurfaceVariant
                                    : colorScheme.onPrimaryContainer,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isPast
                                    ? l10n.completedStatusBadge
                                    : l10n.upcomingStatusBadge,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isPast
                                      ? colorScheme.onSurfaceVariant
                                      : colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (appointment.reminderSent)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.tertiaryContainer,
                              borderRadius: PixelShapes.pillBorderRadius,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.done_all_rounded,
                                  size: 13,
                                  color: colorScheme.onTertiaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.confirmedBadge,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onTertiaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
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
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.edit_calendar_rounded,
                                size: 15,
                                color: colorScheme.secondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.bookedOnLegend(
                                    DateFormatters.formatShortDateTime(
                                      appointment.bookedAt,
                                    ),
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.event_rounded,
                                size: 15,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.scheduledForLegend(
                                    '${DateFormatters.formatShortDate(appointment.startTime)} · '
                                    '${DateFormatters.formatTimeRange(appointment.startTime, appointment.endTime)}',
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
