import 'dart:async';
import 'dart:math' as math;

import 'package:animations/animations.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/app_shell.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/day_timeline.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/appointments/presentation/controllers/sync_controller.dart';
import 'package:nudge/features/appointments/presentation/screens/appointment_form_sheet.dart';
import 'package:nudge/features/appointments/presentation/widgets/appointment_card.dart';
import 'package:nudge/features/appointments/presentation/widgets/available_slot_card.dart';
import 'package:nudge/features/appointments/presentation/widgets/break_card.dart';
import 'package:nudge/features/appointments/presentation/widgets/date_selector_strip.dart';
import 'package:nudge/features/appointments/presentation/widgets/tomorrow_reminders_sheet.dart';
import 'package:nudge/features/auth/domain/auth_repository.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/contacts/presentation/contacts_controller.dart';
import 'package:nudge/features/contacts/presentation/widgets/normalize_contact_phone_dialog.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/reminders/presentation/send_message_template_sheet.dart';
import 'package:nudge/features/reminders/presentation/template_editor_sheet.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';
import 'package:nudge/features/settings/presentation/screens/settings_screen.dart';
import 'package:nudge/features/settings/presentation/widgets/break_editor_sheet.dart';
import 'package:nudge/features/updates/domain/app_update_info.dart';
import 'package:nudge/features/updates/presentation/app_update_controller.dart';
import 'package:nudge/features/updates/presentation/widgets/app_update_dialog.dart';

/// Main offline-first Pixel M3 Expressive agenda screen.
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController _panelExpandController;
  final GlobalKey _collapsibleHeaderKey = GlobalKey();
  double _cachedHeaderHeight = 260.0;
  bool _isDraggingPanel = false;
  bool _gestureStartedExpanded = false;
  bool _isScrollDrivingPanel = false;
  int _lastScrollDirection = 0;

  @override
  void initState() {
    super.initState();
    _panelExpandController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _panelExpandController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  double _measureHeaderHeight() {
    final box =
        _collapsibleHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.height > 80) {
      _cachedHeaderHeight = box.size.height;
    }
    return _cachedHeaderHeight;
  }

  void _animatePanelTo(double target, {double velocity = 0.0}) {
    if (!mounted) {
      return;
    }
    final clampedTarget = target.clamp(0.0, 1.0);
    if (ExpressiveMotion.isReduced(context)) {
      _panelExpandController.value = clampedTarget;
      return;
    }
    final normalizedVelocity = velocity.clamp(-4.0, 4.0);
    unawaited(
      _panelExpandController.animateWith(
        SpringSimulation(
          ExpressiveMotion.spatialDefault,
          _panelExpandController.value,
          clampedTarget,
          normalizedVelocity,
          tolerance: const Tolerance(distance: 0.002, velocity: 0.01),
        ),
      ),
    );
  }

  void _togglePanelExpanded() {
    HapticFeedback.selectionClick();
    final expanded = _panelExpandController.value >= 0.5;
    _animatePanelTo(expanded ? 0.0 : 1.0);
  }

  void _handlePanelDragStart(DragStartDetails details) {
    _measureHeaderHeight();
    _panelExpandController.stop();
    setState(() => _isDraggingPanel = true);
  }

  void _handlePanelDragUpdate(DragUpdateDetails details) {
    final height = _measureHeaderHeight();
    final delta = -(details.primaryDelta ?? 0.0) / height;
    _panelExpandController.value = (_panelExpandController.value + delta).clamp(
      0.0,
      1.0,
    );
  }

  void _handlePanelDragEnd(DragEndDetails details) {
    final height = _measureHeaderHeight();
    final flingVelocity = -(details.primaryVelocity ?? 0.0) / height;
    final double target;
    if (flingVelocity.abs() > 0.6) {
      target = flingVelocity > 0 ? 1.0 : 0.0;
    } else {
      target = _panelExpandController.value >= 0.5 ? 1.0 : 0.0;
    }
    setState(() => _isDraggingPanel = false);
    HapticFeedback.selectionClick();
    _animatePanelTo(target, velocity: flingVelocity);
  }

  void _handlePanelDragCancel() {
    final target = _panelExpandController.value >= 0.5 ? 1.0 : 0.0;
    setState(() => _isDraggingPanel = false);
    _animatePanelTo(target);
  }

  bool _shouldAllowPullToRefresh(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (_isDraggingPanel ||
        _isScrollDrivingPanel ||
        _gestureStartedExpanded ||
        _panelExpandController.value > 0.02) {
      return false;
    }
    return true;
  }

  bool _handleListScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical ||
        _isDraggingPanel) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _gestureStartedExpanded = _panelExpandController.value > 0.02;
        _isScrollDrivingPanel = false;
        _lastScrollDirection = 0;
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0.0;
      if (delta == 0.0) {
        return false;
      }
      final t = _panelExpandController.value;
      final height = _measureHeaderHeight();
      if (delta > 0 && t < 1.0) {
        _isScrollDrivingPanel = true;
        _lastScrollDirection = 1;
        _panelExpandController.stop();
        _panelExpandController.value = (t + delta / height).clamp(0.0, 1.0);
      } else if (delta < 0) {
        if (notification.metrics.pixels < 0.0 &&
            t > 0.0 &&
            notification.dragDetails != null) {
          _isScrollDrivingPanel = true;
          _lastScrollDirection = -1;
          _panelExpandController.stop();
          _panelExpandController.value = (t + delta / height).clamp(0.0, 1.0);
        } else if (_isScrollDrivingPanel &&
            notification.dragDetails != null &&
            t > 0.0 &&
            t < 1.0) {
          _lastScrollDirection = -1;
          _panelExpandController.stop();
          _panelExpandController.value = (t + delta / height).clamp(0.0, 1.0);
        }
      }
      return false;
    }

    if (notification is OverscrollNotification) {
      final overscroll = notification.overscroll;
      final t = _panelExpandController.value;
      final height = _measureHeaderHeight();
      if (overscroll > 0 && t < 1.0) {
        _isScrollDrivingPanel = true;
        _lastScrollDirection = 1;
        _panelExpandController.stop();
        _panelExpandController.value = (t + overscroll / height).clamp(
          0.0,
          1.0,
        );
      } else if (overscroll < 0 && t > 0.0) {
        if (notification.dragDetails != null) {
          _isScrollDrivingPanel = true;
          _lastScrollDirection = -1;
          _panelExpandController.stop();
          _panelExpandController.value = (t + overscroll / height).clamp(
            0.0,
            1.0,
          );
        } else if (notification.velocity < -600) {
          _isScrollDrivingPanel = false;
          _lastScrollDirection = -1;
          _animatePanelTo(0.0);
        }
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      final t = _panelExpandController.value;
      if (t > 0.001 && t < 0.999) {
        final double target;
        if (_lastScrollDirection > 0) {
          target = t >= 0.25 ? 1.0 : 0.0;
        } else if (_lastScrollDirection < 0) {
          target = t <= 0.78 ? 0.0 : 1.0;
        } else {
          target = t >= 0.5 ? 1.0 : 0.0;
        }
        _animatePanelTo(target);
      }
      _gestureStartedExpanded = false;
      _isScrollDrivingPanel = false;
      _lastScrollDirection = 0;
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncInBackgroundIfReady();
    }
  }

  void _syncInBackgroundIfReady() {
    if (!mounted) {
      return;
    }
    final auth = ref.read(authControllerProvider);
    final sync = ref.read(syncControllerProvider);
    if (!auth.isSignedIn ||
        auth.isLoading ||
        !sync.isOnline ||
        sync.isSyncing) {
      return;
    }
    unawaited(ref.read(syncControllerProvider.notifier).syncNow(silent: true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final selectedDate = ref.watch(selectedDateProvider);
    final isPastDay = DateFormatters.startOfDay(selectedDate)
        .isBefore(DateFormatters.startOfDay(DateTime.now()));
    final prefs =
        ref.watch(appPreferencesProvider).valueOrNull ??
        AppPreferencesEntity(
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    final isMultiWorker = prefs.isMultiWorkerActive;
    final rawWorkerFilter = ref.watch(selectedWorkerFilterProvider);
    final effectiveWorkerFilter =
        (isMultiWorker &&
            rawWorkerFilter != null &&
            (rawWorkerFilter == AppConstants.unassignedWorkerFilterId ||
                prefs.workerById(rawWorkerFilter) != null))
        ? rawWorkerFilter
        : null;

    final dayAppointmentsAsync = ref.watch(selectedDayAppointmentsProvider);
    final tomorrowAppointmentsAsync = ref.watch(tomorrowAppointmentsProvider);
    final windowAppointments =
        ref.watch(agendaWindowAppointmentsProvider).valueOrNull ??
        const <AppointmentEntity>[];
    final pendingSyncCount =
        ref.watch(pendingSyncCountProvider).valueOrNull ?? 0;

    final authState = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final updateState = ref.watch(appUpdateControllerProvider);
    final upcomingDay =
        ref.watch(nextUpcomingDayProvider).valueOrNull ??
        (date: null, appointments: const <AppointmentEntity>[]);

    bool matchesWorkerFilter(AppointmentEntity appt) {
      if (effectiveWorkerFilter == null) {
        return true;
      }
      if (effectiveWorkerFilter == AppConstants.unassignedWorkerFilterId) {
        return prefs.workerById(appt.workerId) == null;
      }
      return appt.workerId == effectiveWorkerFilter;
    }

    final markedDates = <DateTime>{};
    final dateDotColors = <DateTime, List<Color>>{};
    final seenColorsByDay = <DateTime, Set<int>>{};
    for (final appt in windowAppointments) {
      if (!matchesWorkerFilter(appt)) {
        continue;
      }
      final dayKey = DateFormatters.startOfDay(appt.startTime);
      markedDates.add(dayKey);
      if (isMultiWorker) {
        final worker = prefs.workerById(appt.workerId);
        final color = worker != null
            ? Color(worker.colorValue)
            : colorScheme.tertiary;
        final colorSet = seenColorsByDay.putIfAbsent(dayKey, () => <int>{});
        if (colorSet.add(color.toARGB32())) {
          dateDotColors.putIfAbsent(dayKey, () => <Color>[]).add(color);
        }
      }
    }

    final nonWorkingPeriod = prefs.nonWorkingPeriodForDate(selectedDate);
    final activeWorkerIds = prefs.workers
        .map((WorkerProfile w) => w.id)
        .toSet();
    final dayBreaks = prefs.schedule.breaksForDay(
      day: selectedDate,
      multiWorkerEnabled: isMultiWorker,
      workerId: effectiveWorkerFilter,
      activeWorkerIds: activeWorkerIds,
    );
    final allDayAppointments =
        dayAppointmentsAsync.valueOrNull ?? const <AppointmentEntity>[];
    final filteredDayAppointments = effectiveWorkerFilter == null
        ? allDayAppointments
        : allDayAppointments.where(matchesWorkerFilter).toList(growable: false);

    final tomorrowList =
        tomorrowAppointmentsAsync.valueOrNull ?? const <AppointmentEntity>[];
    final tomorrowTotal = tomorrowList.length;
    final tomorrowPending = tomorrowList
        .where((AppointmentEntity a) => !a.reminderSent)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'NUDGE',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        actions: [
          IconButton.filledTonal(
            tooltip: l10n.responseTemplateTooltip,
            onPressed: () {
              HapticFeedback.lightImpact();
              TemplateEditorSheet.show(context);
            },
            icon: const Icon(Icons.sms_outlined),
          ),
          const SizedBox(width: 4),
          IconButton.filledTonal(
            tooltip: l10n.syncTooltip,
            onPressed: syncState.isSyncing
                ? null
                : () => _triggerManualSync(context),
            icon: syncState.isSyncing
                ? const ExpressiveWavyCircularIndicator.compact(size: 20)
                : Badge(
                    isLabelVisible: pendingSyncCount > 0,
                    label: Text('$pendingSyncCount'),
                    child: const Icon(Icons.sync_rounded),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: l10n.googleAccountTitle,
              onPressed: () {
                HapticFeedback.lightImpact();
                _showAccountSheet(context);
              },
              icon: _GoogleAccountAvatar(user: authState.user, radius: 16),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          AnimatedBuilder(
            animation: _panelExpandController,
            child: KeyedSubtree(
              key: _collapsibleHeaderKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (updateState.availableUpdate != null &&
                      (!updateState.dismissedBanner ||
                          updateState.isDownloading))
                    _AppUpdateAvailableBanner(
                      updateState: updateState,
                      onUpdateTap: () async {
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
                      onDismissTap: () {
                        HapticFeedback.lightImpact();
                        ref
                            .read(appUpdateControllerProvider.notifier)
                            .dismissBanner();
                      },
                    ),
                  if (!syncState.isOnline || pendingSyncCount > 0)
                    _OfflineOrPendingBanner(
                      isOnline: syncState.isOnline,
                      pendingCount: pendingSyncCount,
                      onSyncTap: syncState.isOnline && !syncState.isSyncing
                          ? () => _triggerManualSync(context)
                          : null,
                    ),
                  if (authState.isSignedIn && syncState.lastError != null)
                    _SyncErrorBanner(
                      errorMessage: syncState.lastError!,
                      onRetryTap: syncState.isSyncing
                          ? null
                          : () => _triggerManualSync(context),
                    ),
                  _TomorrowRemindersBanner(
                    totalCount: tomorrowTotal,
                    pendingCount: tomorrowPending,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      TomorrowRemindersSheet.show(context);
                    },
                  ),
                  DateSelectorStrip(
                    selectedDate: selectedDate,
                    markedDates: markedDates,
                    isNonWorkingDay: prefs.isNonWorkingDay,
                    dateDotColors: isMultiWorker ? dateDotColors : null,
                    workerFilterId: effectiveWorkerFilter,
                    onDateSelected: (DateTime day) {
                      ref.read(selectedDateProvider.notifier).state = day;
                    },
                    onAddBreakTap: () => BreakEditorSheet.show(
                      context,
                      initialDate: selectedDate,
                      initialWorkerId:
                          effectiveWorkerFilter ==
                              AppConstants.unassignedWorkerFilterId
                          ? null
                          : effectiveWorkerFilter,
                    ),
                  ),
                  if (isMultiWorker) ...[
                    const SizedBox(height: 8),
                    _WorkerFilterBar(
                      workers: prefs.workers,
                      selectedWorkerId: effectiveWorkerFilter,
                      dayAppointments: allDayAppointments,
                      onSelectWorker: (String? id) {
                        HapticFeedback.lightImpact();
                        ref.read(selectedWorkerFilterProvider.notifier).state =
                            id;
                      },
                      onManageTap: () {
                        HapticFeedback.lightImpact();
                        SettingsScreen.push(
                          context,
                          initialSection: SettingsSection.workers,
                        );
                      },
                    ),
                  ],
                  if (nonWorkingPeriod != null)
                    _NonWorkingDayBanner(period: nonWorkingPeriod),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            builder: (BuildContext context, Widget? headerChild) {
              final t = _panelExpandController.value.clamp(0.0, 1.0);
              final factor = (1.0 - t).clamp(0.0, 1.0);
              return ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: factor,
                  child: Opacity(
                    opacity: (1.0 - t * 1.15).clamp(0.0, 1.0),
                    child: IgnorePointer(ignoring: t > 0.4, child: headerChild),
                  ),
                ),
              );
            },
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: _panelExpandController,
              builder: (BuildContext context, Widget? listChild) {
                final t = _panelExpandController.value.clamp(0.0, 1.0);
                final isExpanded = t >= 0.5;
                final panelSurface = theme.brightness == Brightness.dark
                    ? colorScheme.surfaceContainerLow
                    : colorScheme.surfaceContainer;

                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: panelSurface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.35 + 0.25 * t,
                        ),
                      ),
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: colorScheme.shadow.withValues(
                          alpha:
                              (theme.brightness == Brightness.dark
                                  ? 0.24
                                  : 0.06) *
                              (0.4 + 0.6 * t),
                        ),
                        blurRadius: 16 + 8 * t,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    child: Column(
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _togglePanelExpanded,
                          onVerticalDragStart: _handlePanelDragStart,
                          onVerticalDragUpdate: _handlePanelDragUpdate,
                          onVerticalDragEnd: _handlePanelDragEnd,
                          onVerticalDragCancel: _handlePanelDragCancel,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 16, 10),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Semantics(
                                  button: true,
                                  label: isExpanded
                                      ? l10n.collapseAppointmentsPanel
                                      : l10n.expandAppointmentsPanel,
                                  onTap: _togglePanelExpanded,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 6,
                                    ),
                                    child: AnimatedContainer(
                                      key: const ValueKey<String>(
                                        'agenda_expand_pill',
                                      ),
                                      duration: ExpressiveMotion.duration(
                                        context,
                                        ExpressiveMotion.fastDuration,
                                      ),
                                      curve: ExpressiveMotion.curve(
                                        context,
                                        ExpressiveMotion.spatialCurve,
                                      ),
                                      width: (_isDraggingPanel || isExpanded)
                                          ? 52
                                          : 40,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: (_isDraggingPanel || isExpanded)
                                            ? colorScheme.primary
                                            : colorScheme.onSurfaceVariant
                                                  .withValues(alpha: 0.42),
                                        borderRadius:
                                            PixelShapes.pillBorderRadius,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        DateFormatters.formatFullDate(
                                          selectedDate,
                                        ),
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.3,
                                            ),
                                      ),
                                    ),
                                    dayAppointmentsAsync.maybeWhen(
                                      data: (_) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme.primaryContainer,
                                          borderRadius:
                                              PixelShapes.pillBorderRadius,
                                        ),
                                        child: Text(
                                          l10n.appointmentsCount(
                                            filteredDayAppointments.length,
                                          ),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colorScheme
                                                    .onPrimaryContainer,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                      orElse: () => const SizedBox.shrink(),
                                    ),
                                    const SizedBox(width: 4),
                                    Transform.rotate(
                                      angle: t * math.pi,
                                      child: Icon(
                                        Icons.keyboard_arrow_up_rounded,
                                        size: 22,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(child: listChild!),
                      ],
                    ),
                  ),
                );
              },
              child: ExpressiveRefreshIndicator(
                onRefresh: () => _triggerManualSync(context),
                notificationPredicate: _shouldAllowPullToRefresh,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _handleListScrollNotification,
                  child: PageTransitionSwitcher(
                    duration: ExpressiveMotion.duration(
                      context,
                      ExpressiveMotion.standardDuration,
                    ),
                    transitionBuilder:
                        (
                          Widget child,
                          Animation<double> primaryAnimation,
                          Animation<double> secondaryAnimation,
                        ) {
                          if (ExpressiveMotion.isReduced(context)) {
                            return child;
                          }
                          return FadeThroughTransition(
                            animation: primaryAnimation,
                            secondaryAnimation: secondaryAnimation,
                            child: child,
                          );
                        },
                    child: KeyedSubtree(
                      key: ValueKey<DateTime>(selectedDate),
                      child: dayAppointmentsAsync.when(
                        loading: () => const Center(
                          child: ExpressiveWavyCircularIndicator(),
                        ),
                        error: (_, __) => ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24),
                          children: [
                            Center(
                              child: Text(l10n.localAppointmentsLoadError),
                            ),
                          ],
                        ),
                        data: (_) {
                          final appointments = filteredDayAppointments;
                          if (appointments.isEmpty) {
                            return _EmptyDayView(
                              selectedDate: selectedDate,
                              isPastDay: isPastDay,
                              nonWorkingPeriod: nonWorkingPeriod,
                              dayBreaks: dayBreaks,
                              upcomingDate: isPastDay ? null : upcomingDay.date,
                              upcomingAppointments: isPastDay
                                  ? const <AppointmentEntity>[]
                                  : upcomingDay.appointments,
                              resolveWorker: isMultiWorker
                                  ? prefs.workerById
                                  : null,
                              onBreakTap: (ScheduleBreak item) =>
                                  BreakEditorSheet.show(
                                    context,
                                    existing: item,
                                  ),
                              onCreateTap: () {
                                HapticFeedback.lightImpact();
                                AppointmentFormSheet.show(
                                  context,
                                  initialDate: selectedDate,
                                  initialWorkerId:
                                      effectiveWorkerFilter ==
                                          AppConstants.unassignedWorkerFilterId
                                      ? null
                                      : effectiveWorkerFilter,
                                );
                              },
                              onJumpToUpcomingDate:
                                  (isPastDay || upcomingDay.date == null)
                                  ? null
                                  : () {
                                      HapticFeedback.lightImpact();
                                      ref
                                          .read(selectedDateProvider.notifier)
                                          .state = upcomingDay
                                          .date!;
                                    },
                              onEditUpcomingTap: (AppointmentEntity appt) =>
                                  AppointmentFormSheet.show(
                                    context,
                                    initialDate: DateFormatters.startOfDay(
                                      appt.startTime,
                                    ),
                                    existing: appt,
                                  ),
                              onWhatsAppUpcomingTap: (AppointmentEntity appt) =>
                                  _sendCardReminder(context, appt),
                              onMissingPhoneUpcomingTap: (
                                AppointmentEntity appt,
                              ) => _normalizeAppointmentContact(context, appt),
                              onUnconfirmUpcomingTap:
                                  (AppointmentEntity appt) =>
                                      AppointmentCard.unconfirmWithUndo(
                                        context,
                                        ref,
                                        appt,
                                      ),
                            );
                          }

                          final timelineItems = DayTimelineBuilder.build(
                            day: selectedDate,
                            dayAppointments: appointments,
                            schedule: prefs.schedule,
                            multiWorkerEnabled: isMultiWorker,
                            workerFilterId: effectiveWorkerFilter,
                            activeWorkerIds: activeWorkerIds,
                          );
                          final selectedFilterWorker =
                              (isMultiWorker &&
                                  effectiveWorkerFilter != null &&
                                  effectiveWorkerFilter !=
                                      AppConstants.unassignedWorkerFilterId)
                              ? prefs.workerById(effectiveWorkerFilter)
                              : null;

                          return ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              16,
                              4,
                              16,
                              96 + MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount: timelineItems.length,
                            separatorBuilder: (_, int index) {
                              final currentIsAppt =
                                  timelineItems[index] is DayAppointmentItem;
                              final nextIsAppt =
                                  index + 1 < timelineItems.length &&
                                  timelineItems[index + 1]
                                      is DayAppointmentItem;
                              return SizedBox(
                                height: (currentIsAppt && nextIsAppt) ? 4 : 10,
                              );
                            },
                            itemBuilder: (BuildContext context, int index) {
                              final item = timelineItems[index];
                              switch (item) {
                                case DayAppointmentItem(:final appointment):
                                  final assignedWorker = isMultiWorker
                                      ? prefs.workerById(appointment.workerId)
                                      : null;
                                  final prevIsAppt =
                                      index > 0 &&
                                      timelineItems[index - 1]
                                          is DayAppointmentItem;
                                  final nextIsAppt =
                                      index + 1 < timelineItems.length &&
                                      timelineItems[index + 1]
                                          is DayAppointmentItem;
                                  final cardRadius = BorderRadius.vertical(
                                    top: Radius.circular(
                                      prevIsAppt ? 8.0 : PixelShapes.cardRadius,
                                    ),
                                    bottom: Radius.circular(
                                      nextIsAppt ? 8.0 : PixelShapes.cardRadius,
                                    ),
                                  );
                                  return AppointmentCard(
                                    appointment: appointment,
                                    worker: assignedWorker,
                                    borderRadius: cardRadius,
                                    showUnassignedBadge:
                                        isMultiWorker && assignedWorker == null,
                                    onTap: () => AppointmentFormSheet.show(
                                      context,
                                      initialDate: selectedDate,
                                      existing: appointment,
                                    ),
                                    onWhatsAppTap: () =>
                                        _sendCardReminder(context, appointment),
                                    onMissingPhoneTap: () =>
                                        _normalizeAppointmentContact(
                                          context,
                                          appointment,
                                        ),
                                    onUnconfirmTap: appointment.reminderSent
                                        ? () =>
                                              AppointmentCard.unconfirmWithUndo(
                                                context,
                                                ref,
                                                appointment,
                                              )
                                        : null,
                                  );
                                case DayAvailableGapItem(:final range):
                                  return AvailableSlotCard(
                                    day: selectedDate,
                                    range: range,
                                    worker: selectedFilterWorker,
                                    onTap: () => AppointmentFormSheet.show(
                                      context,
                                      initialDate: selectedDate,
                                      initialWorkerId:
                                          effectiveWorkerFilter ==
                                              AppConstants
                                                  .unassignedWorkerFilterId
                                          ? null
                                          : effectiveWorkerFilter,
                                      initialStartTime: TimeOfDay(
                                        hour: range.startMinutes ~/ 60,
                                        minute: range.startMinutes % 60,
                                      ),
                                      initialDurationMinutes: prefs
                                          .schedule
                                          .defaultSlotDurationMinutes,
                                    ),
                                  );
                                case DayBreakItem(:final scheduleBreak):
                                  final breakWorker = isMultiWorker
                                      ? prefs.workerById(scheduleBreak.workerId)
                                      : null;
                                  return BreakCard(
                                    scheduleBreak: scheduleBreak,
                                    worker: breakWorker,
                                    showAllWorkersBadge:
                                        isMultiWorker &&
                                        scheduleBreak.workerId == null,
                                    onTap: () => BreakEditorSheet.show(
                                      context,
                                      existing: scheduleBreak,
                                    ),
                                  );
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: HomeShellScreen.floatingNavBarExtraBottomInset(context),
        ),
        child: FloatingActionButton.extended(
          onPressed: () {
            HapticFeedback.lightImpact();
            AppointmentFormSheet.show(
              context,
              initialDate: selectedDate,
              initialWorkerId:
                  effectiveWorkerFilter == AppConstants.unassignedWorkerFilterId
                  ? null
                  : effectiveWorkerFilter,
            );
          },
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.newAppointmentButton),
        ),
      ),
    );
  }

  Future<void> _triggerManualSync(BuildContext screenContext) async {
    final l10n = AppLocalizations.of(screenContext);
    await HapticFeedback.lightImpact();
    unawaited(
      ref
          .read(contactsControllerProvider.notifier)
          .refreshContacts(requestPermissionIfDenied: false),
    );
    unawaited(
      ref
          .read(appUpdateControllerProvider.notifier)
          .checkForUpdate(silent: true),
    );
    final result = await ref
        .read(syncControllerProvider.notifier)
        .syncNow(silent: false);
    if (!screenContext.mounted) {
      return;
    }

    if (result.hasError) {
      ScaffoldMessenger.of(screenContext)
          .showSnackBar(SnackBar(content: Text(result.errorMessage!)));
    } else if (result.wasSkipped) {
      ScaffoldMessenger.of(screenContext)
          .showSnackBar(SnackBar(content: Text(result.skippedReason!)));
    } else {
      ScaffoldMessenger.of(screenContext).showSnackBar(
        SnackBar(content: Text(_buildSyncSummaryMessage(l10n, result))),
      );
    }
  }

  String _buildSyncSummaryMessage(AppLocalizations l10n, SyncResult result) {
    final pushed =
        result.pushedCreated + result.pushedUpdated + result.pushedDeleted;
    final pulled = result.pulledUpserted + result.pulledDeleted;
    return l10n.syncSummaryMessage(
      pushed: pushed,
      pulled: pulled,
      calendarBackfilled: result.calendarBackfilled,
    );
  }

  Future<void> _sendCardReminder(
    BuildContext screenContext,
    AppointmentEntity appointment,
  ) async {
    final prefs = ref.read(appPreferencesProvider).valueOrNull;
    final workerName = (prefs != null && prefs.isMultiWorkerActive)
        ? (prefs.workerById(appointment.workerId)?.name ?? '')
        : '';
    await SendMessageTemplateSheet.showForAppointment(
      screenContext,
      appointment: appointment,
      workerName: workerName,
    );
  }

  Future<void> _normalizeAppointmentContact(
    BuildContext screenContext,
    AppointmentEntity appointment,
  ) {
    final template = ref.read(responseTemplateBodyProvider);
    return NormalizeContactPhoneDialog.show(
      screenContext,
      clientId: appointment.clientId,
      clientName: appointment.clientName,
      clientGoogleContactId: appointment.clientGoogleContactId,
      initialRawPhone: appointment.clientRawPhone,
      initialPhoneE164: appointment.clientPhoneE164,
      appointment: appointment,
      reminderTemplateBody: template,
    );
  }

  Future<void> _showAccountSheet(BuildContext screenContext) {
    return showExpressiveGlassBottomSheet<void>(
      context: screenContext,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return Consumer(
          builder: (BuildContext context, WidgetRef sheetRef, _) {
            final l10n = context.l10n;
            final theme = Theme.of(context);
            final colorScheme = theme.colorScheme;
            final auth = sheetRef.watch(authControllerProvider);
            final sync = sheetRef.watch(syncControllerProvider);
            final pending =
                sheetRef.watch(pendingSyncCountProvider).valueOrNull ?? 0;

            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.googleAccountTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: ListTile(
                        leading: _GoogleAccountAvatar(
                          user: auth.user,
                          radius: 22,
                        ),
                        title: Text(
                          auth.isSignedIn
                              ? (auth.user?.displayName ?? auth.user!.email)
                              : l10n.noAccountLinked,
                        ),
                        subtitle: Text(
                          auth.isSignedIn
                              ? '${auth.user!.email}\n'
                                    '${sync.lastSyncAt != null ? l10n.lastSyncLabel(DateFormatters.formatCompactDateTime(sync.lastSyncAt!)) : l10n.syncActive}'
                                    '${pending > 0 ? l10n.pendingSuffix(pending) : ''}'
                              : l10n.connectAccountSubtitle,
                        ),
                      ),
                    ),
                    if (auth.errorMessage != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        auth.errorMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.error,
                        ),
                      ),
                    ],
                    if (auth.isSignedIn && sync.lastError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        sync.lastError!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (auth.isSignedIn) ...[
                      FilledButton.icon(
                        onPressed: sync.isSyncing
                            ? null
                            : () async {
                                Navigator.of(context).pop();
                                await _triggerManualSync(screenContext);
                              },
                        icon: const Icon(Icons.sync_rounded),
                        label: Text(l10n.syncNow),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: auth.isLoading || sync.isSyncing
                            ? null
                            : () async {
                                HapticFeedback.lightImpact();
                                if (pending > 0) {
                                  final choice =
                                      await _confirmSwitchWithPending(
                                        context,
                                        pending,
                                      );
                                  if (choice == null || !context.mounted) {
                                    return;
                                  }
                                  if (choice ==
                                      _PendingSwitchAction.syncFirst) {
                                    await sheetRef
                                        .read(syncControllerProvider.notifier)
                                        .syncNow(silent: false);
                                    if (!context.mounted) {
                                      return;
                                    }
                                  }
                                }
                                final switched = await sheetRef
                                    .read(authControllerProvider.notifier)
                                    .switchAccount();
                                if (switched && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                        icon: const Icon(Icons.switch_account_outlined),
                        label: Text(l10n.switchAccount),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: auth.isLoading
                            ? null
                            : () async {
                                HapticFeedback.lightImpact();
                                await sheetRef
                                    .read(authControllerProvider.notifier)
                                    .signOut();
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.error,
                        ),
                        icon: const Icon(Icons.logout_rounded),
                        label: Text(l10n.disconnectAccount),
                      ),
                    ] else
                      FilledButton.icon(
                        onPressed: auth.isLoading
                            ? null
                            : () async {
                                HapticFeedback.lightImpact();
                                final signedIn = await sheetRef
                                    .read(authControllerProvider.notifier)
                                    .signIn();
                                if (signedIn && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                        icon: auth.isLoading
                            ? const ExpressiveWavyCircularIndicator.compact(
                                size: 18,
                              )
                            : const Icon(Icons.login_rounded),
                        label: Text(l10n.connectWithGoogle),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _OfflineOrPendingBanner extends StatelessWidget {
  const _OfflineOrPendingBanner({
    required this.isOnline,
    required this.pendingCount,
    this.onSyncTap,
  });

  final bool isOnline;
  final int pendingCount;
  final VoidCallback? onSyncTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isOnline
            ? colorScheme.secondaryContainer
            : colorScheme.surfaceContainerHighest,
        borderRadius: PixelShapes.inputBorderRadius,
      ),
      child: Row(
        children: [
          Icon(
            isOnline ? Icons.cloud_upload_outlined : Icons.wifi_off_rounded,
            size: 18,
            color: isOnline
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isOnline
                  ? l10n.pendingChangesBanner(pendingCount)
                  : l10n.offlineBanner(pendingCount),
              style: theme.textTheme.labelMedium?.copyWith(
                color: isOnline
                    ? colorScheme.onSecondaryContainer
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (onSyncTap != null)
            TextButton(onPressed: onSyncTap, child: Text(l10n.uploadAction)),
        ],
      ),
    );
  }
}

class _SyncErrorBanner extends StatelessWidget {
  const _SyncErrorBanner({required this.errorMessage, this.onRetryTap});

  final String errorMessage;
  final VoidCallback? onRetryTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: PixelShapes.inputBorderRadius,
      ),
      child: Row(
        children: [
          Icon(
            Icons.sync_problem_rounded,
            size: 18,
            color: colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              errorMessage,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onErrorContainer,
              ),
            ),
          ),
          if (onRetryTap != null)
            TextButton(
              onPressed: onRetryTap,
              child: Text(
                l10n.retry,
                style: TextStyle(color: colorScheme.onErrorContainer),
              ),
            ),
        ],
      ),
    );
  }
}

class _TomorrowRemindersBanner extends StatelessWidget {
  const _TomorrowRemindersBanner({
    required this.totalCount,
    required this.pendingCount,
    required this.onTap,
  });

  final int totalCount;
  final int pendingCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasAppointments = totalCount > 0;
    final titleText = l10n.tomorrowConfirmationsTitle(totalCount);
    final subtitleText = hasAppointments
        ? (pendingCount > 0
              ? l10n.tomorrowConfirmationsPending(pendingCount)
              : l10n.tomorrowConfirmationsAllSent)
        : l10n.tomorrowConfirmationsEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Semantics(
        button: true,
        label: '$titleText, $subtitleText',
        child: Material(
          color: hasAppointments
              ? colorScheme.tertiaryContainer
              : AppTheme.cardSurfaceColor(colorScheme),
          borderRadius: PixelShapes.cardBorderRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: PixelShapes.cardBorderRadius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  ExpressiveIconBadge(
                    icon: Icons.notifications_active_outlined,
                    backgroundColor: hasAppointments
                        ? colorScheme.tertiary
                        : colorScheme.surfaceContainerHighest,
                    foregroundColor: hasAppointments
                        ? colorScheme.onTertiary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titleText,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: hasAppointments
                                ? colorScheme.onTertiaryContainer
                                : colorScheme.onSurface,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          subtitleText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: hasAppointments
                                ? colorScheme.onTertiaryContainer.withValues(
                                    alpha: 0.85,
                                  )
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pendingCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.tertiary,
                        borderRadius: PixelShapes.pillBorderRadius,
                      ),
                      child: Text(
                        '$pendingCount',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onTertiary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: hasAppointments
                        ? colorScheme.onTertiaryContainer
                        : colorScheme.onSurfaceVariant,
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

class _GoogleAccountAvatar extends StatelessWidget {
  const _GoogleAccountAvatar({required this.user, required this.radius});

  final AuthUser? user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final photoUrl = user?.photoUrl?.trim();

    if (user == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: colorScheme.surfaceContainerHighest,
        foregroundColor: colorScheme.onSurfaceVariant,
        child: Icon(Icons.account_circle_outlined, size: radius * 1.25),
      );
    }

    final initial = (user!.displayName ?? user!.email).trim().isNotEmpty
        ? (user!.displayName ?? user!.email).trim()[0].toUpperCase()
        : 'G';

    final fallback = Text(initial, style: theme.textTheme.labelLarge);

    return CircleAvatar(
      radius: radius,
      backgroundColor: colorScheme.primaryContainer,
      foregroundColor: colorScheme.onPrimaryContainer,
      child: (photoUrl != null && photoUrl.isNotEmpty)
          ? ClipOval(
              child: Image.network(
                photoUrl,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            )
          : fallback,
    );
  }
}

class _WorkerFilterBar extends StatelessWidget {
  const _WorkerFilterBar({
    required this.workers,
    required this.selectedWorkerId,
    required this.dayAppointments,
    required this.onSelectWorker,
    required this.onManageTap,
  });

  final List<WorkerProfile> workers;
  final String? selectedWorkerId;
  final List<AppointmentEntity> dayAppointments;
  final ValueChanged<String?> onSelectWorker;
  final VoidCallback onManageTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final validIds = workers.map((WorkerProfile w) => w.id).toSet();
    final unassignedCount = dayAppointments
        .where(
          (AppointmentEntity a) =>
              a.workerId == null || !validIds.contains(a.workerId),
        )
        .length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                '${l10n.allWorkersFilter} (${dayAppointments.length})',
              ),
              selected: selectedWorkerId == null,
              onSelected: (_) => onSelectWorker(null),
            ),
          ),
          for (final worker in workers)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(worker.colorValue),
                  ),
                ),
                label: Text(
                  '${worker.name} (${dayAppointments.where((AppointmentEntity a) => a.workerId == worker.id).length})',
                ),
                selected: selectedWorkerId == worker.id,
                onSelected: (_) => onSelectWorker(
                  selectedWorkerId == worker.id ? null : worker.id,
                ),
              ),
            ),
          if (unassignedCount > 0 ||
              selectedWorkerId == AppConstants.unassignedWorkerFilterId)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${l10n.unassignedWorkerLabel} ($unassignedCount)'),
                selected:
                    selectedWorkerId == AppConstants.unassignedWorkerFilterId,
                onSelected: (_) => onSelectWorker(
                  selectedWorkerId == AppConstants.unassignedWorkerFilterId
                      ? null
                      : AppConstants.unassignedWorkerFilterId,
                ),
              ),
            ),
          IconButton.filledTonal(
            tooltip: l10n.manageWorkersTooltip,
            onPressed: onManageTap,
            icon: const Icon(Icons.tune_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

enum _PendingSwitchAction { syncFirst, switchWithoutSync }

Future<_PendingSwitchAction?> _confirmSwitchWithPending(
  BuildContext context,
  int pendingCount,
) {
  final l10n = context.l10n;
  return showDialog<_PendingSwitchAction>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text(l10n.switchAccountPendingTitle),
        content: Text(l10n.switchAccountPendingBody(pendingCount)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext)
                    .pop(_PendingSwitchAction.switchWithoutSync),
            child: Text(l10n.switchWithoutSyncing),
          ),
          FilledButton.icon(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_PendingSwitchAction.syncFirst),
            icon: const Icon(Icons.sync_rounded, size: 18),
            label: Text(l10n.syncFirstAndSwitch),
          ),
        ],
      );
    },
  );
}

class _AppUpdateAvailableBanner extends StatelessWidget {
  const _AppUpdateAvailableBanner({
    required this.updateState,
    required this.onUpdateTap,
    required this.onDismissTap,
  });

  final AppUpdateState updateState;
  final VoidCallback onUpdateTap;
  final VoidCallback onDismissTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final info = updateState.availableUpdate!;
    final versionLabel = info.version.display;

    final isDownloading = updateState.isDownloading;
    final isReady = updateState.isReadyToInstall;

    final backgroundColor = isDownloading
        ? colorScheme.secondaryContainer
        : (isReady
              ? colorScheme.tertiaryContainer
              : colorScheme.primaryContainer);
    final foregroundColor = isDownloading
        ? colorScheme.onSecondaryContainer
        : (isReady
              ? colorScheme.onTertiaryContainer
              : colorScheme.onPrimaryContainer);

    final totalBytes = updateState.totalBytes > 0
        ? updateState.totalBytes
        : info.apkSizeBytes;
    final downloadedMb = (updateState.receivedBytes / (1024 * 1024))
        .toStringAsFixed(1);
    final totalMb = totalBytes > 0
        ? (totalBytes / (1024 * 1024)).toStringAsFixed(1)
        : '?';

    final title = isDownloading
        ? l10n.downloadingUpdateBannerTitle(
            versionLabel,
            updateState.downloadPercent,
          )
        : (isReady
              ? l10n.updateReadyBannerTitle(versionLabel)
              : l10n.updateAvailableBannerTitle(versionLabel));
    final subtitle = isDownloading
        ? l10n.downloadingUpdateBannerSubtitle(downloadedMb, totalMb)
        : (isReady
              ? l10n.updateReadyBannerSubtitle
              : l10n.updateAvailableBannerSubtitle);
    final actionLabel = isDownloading
        ? l10n.viewProgressButton
        : (isReady ? l10n.installActionButton : l10n.updateActionButton);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: PixelShapes.inputBorderRadius,
      ),
      child: InkWell(
        borderRadius: PixelShapes.inputBorderRadius,
        onTap: onUpdateTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 10, isDownloading ? 10 : 6, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (isDownloading)
                    ExpressiveWavyCircularIndicator.compact(
                      size: 20,
                      color: foregroundColor,
                    )
                  else
                    Icon(
                      isReady
                          ? Icons.install_mobile_rounded
                          : Icons.system_update_rounded,
                      size: 20,
                      color: foregroundColor,
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: foregroundColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: foregroundColor.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onUpdateTap,
                    child: Text(
                      actionLabel,
                      style: TextStyle(color: foregroundColor),
                    ),
                  ),
                  if (!isDownloading)
                    IconButton(
                      tooltip: l10n.dismissTooltip,
                      onPressed: onDismissTap,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: foregroundColor,
                      ),
                    ),
                ],
              ),
              if (isDownloading) ...[
                const SizedBox(height: 8),
                ExpressiveWavyProgressIndicator(
                  value: updateState.downloadProgress,
                  animateWave: true,
                  height: 10,
                  strokeWidth: 3.5,
                  amplitude: 2.5,
                  color: foregroundColor,
                  trackColor: foregroundColor.withValues(alpha: 0.22),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NonWorkingDayBanner extends StatelessWidget {
  const _NonWorkingDayBanner({required this.period});

  final NonWorkingPeriod period;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.72),
        borderRadius: PixelShapes.inputBorderRadius,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.beach_access_rounded,
            size: 18,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.nonWorkingBannerTitle(period.label),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l10n.nonWorkingBannerSubtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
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

class _EmptyDayView extends StatelessWidget {
  const _EmptyDayView({
    required this.selectedDate,
    required this.onCreateTap,
    this.isPastDay = false,
    this.nonWorkingPeriod,
    this.dayBreaks = const <ScheduleBreak>[],
    this.upcomingDate,
    this.upcomingAppointments = const <AppointmentEntity>[],
    this.resolveWorker,
    this.onBreakTap,
    this.onJumpToUpcomingDate,
    this.onEditUpcomingTap,
    this.onWhatsAppUpcomingTap,
    this.onMissingPhoneUpcomingTap,
    this.onUnconfirmUpcomingTap,
  });

  final DateTime selectedDate;
  final bool isPastDay;
  final NonWorkingPeriod? nonWorkingPeriod;
  final List<ScheduleBreak> dayBreaks;
  final DateTime? upcomingDate;
  final List<AppointmentEntity> upcomingAppointments;
  final WorkerProfile? Function(String? workerId)? resolveWorker;
  final ValueChanged<ScheduleBreak>? onBreakTap;
  final VoidCallback onCreateTap;
  final VoidCallback? onJumpToUpcomingDate;
  final ValueChanged<AppointmentEntity>? onEditUpcomingTap;
  final ValueChanged<AppointmentEntity>? onWhatsAppUpcomingTap;
  final ValueChanged<AppointmentEntity>? onMissingPhoneUpcomingTap;
  final ValueChanged<AppointmentEntity>? onUnconfirmUpcomingTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isNonWorking = nonWorkingPeriod != null;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        96 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Card(
          color: isNonWorking
              ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.65)
              : AppTheme.cardSurfaceColor(colorScheme),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(28)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                ExpressiveIconBadge(
                  icon: isNonWorking
                      ? Icons.beach_access_rounded
                      : Icons.event_note_rounded,
                  backgroundColor: isNonWorking
                      ? colorScheme.surfaceContainerHighest
                      : colorScheme.primaryContainer,
                  foregroundColor: isNonWorking
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onPrimaryContainer,
                  size: 64,
                  iconSize: 30,
                  borderRadius: const BorderRadius.all(Radius.circular(22)),
                ),
                const SizedBox(height: 16),
                Text(
                  isNonWorking
                      ? l10n.nonWorkingBannerTitle(nonWorkingPeriod!.label)
                      : l10n.freeDayTitle,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  isNonWorking
                      ? l10n.nonWorkingBannerSubtitle
                      : (isPastDay
                            ? l10n.pastFreeDaySubtitle(
                                DateFormatters.formatShortDate(selectedDate),
                              )
                            : l10n.freeDaySubtitle(
                                DateFormatters.formatShortDate(selectedDate),
                              )),
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onCreateTap,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.scheduleFirstAppointment),
                ),
              ],
            ),
          ),
        ),
        if (dayBreaks.isNotEmpty) ...[
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              l10n.breaksTodayHeading,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final item in dayBreaks) ...[
            BreakCard(
              scheduleBreak: item,
              worker: resolveWorker?.call(item.workerId),
              showAllWorkersBadge:
                  resolveWorker != null && item.workerId == null,
              onTap: () => onBreakTap?.call(item),
            ),
            const SizedBox(height: 10),
          ],
        ],
        if (!isPastDay &&
            upcomingDate != null &&
            upcomingAppointments.isNotEmpty) ...[
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.upcomingAppointments,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_rounded, size: 15),
                  label: Text(DateFormatters.formatShortDate(upcomingDate!)),
                  onPressed: onJumpToUpcomingDate,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (final appointment in upcomingAppointments) ...[
            AppointmentCard(
              appointment: appointment,
              worker: resolveWorker?.call(appointment.workerId),
              showUnassignedBadge:
                  resolveWorker != null &&
                  resolveWorker!(appointment.workerId) == null,
              onTap: () => onEditUpcomingTap?.call(appointment),
              onWhatsAppTap: () => onWhatsAppUpcomingTap?.call(appointment),
              onMissingPhoneTap: () =>
                  onMissingPhoneUpcomingTap?.call(appointment),
              onUnconfirmTap: appointment.reminderSent
                  ? () => onUnconfirmUpcomingTap?.call(appointment)
                  : null,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}
