import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';
import 'package:nudge/features/security/presentation/security_controller.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Deep-link action received when tapping an Android home screen widget.
enum HomeWidgetAction {
  openAgenda('open_agenda'),
  newAppointment('new_appointment'),
  tomorrowReminders('tomorrow_reminders');

  const HomeWidgetAction(this.wireValue);
  final String wireValue;

  static HomeWidgetAction? parse(String? raw) {
    for (final action in HomeWidgetAction.values) {
      if (action.wireValue == raw) {
        return action;
      }
    }
    return null;
  }
}

/// Supported Android home screen widget types that can be pinned from Settings.
enum NudgeHomeWidgetKind {
  nextAppointment('next'),
  todayAgenda('today'),
  remindersSummary('summary');

  const NudgeHomeWidgetKind(this.wireValue);
  final String wireValue;
}

/// Bridge pushing sanitized agenda snapshots to Android AppWidgets and
/// delivering widget tap actions back to Flutter.
class HomeWidgetSyncService {
  const HomeWidgetSyncService();

  static const MethodChannel _channel = MethodChannel(
    'com.midknight.nudge/home_widgets',
  );

  /// Builds the compact JSON payload consumed by Kotlin `AppWidgetProvider`s.
  static Map<String, dynamic> buildPayload({
    required List<AppointmentEntity> allAppointments,
    required AppPreferencesEntity preferences,
    required bool privacyMode,
    required AppLocalizations l10n,
    required DateTime now,
  }) {
    final localNow = now.toLocal();
    final todayStart = DateFormatters.startOfDay(localNow);
    final tomorrowStart = DateTime(
      todayStart.year,
      todayStart.month,
      todayStart.day + 1,
    );
    final dayAfterTomorrow = DateTime(
      tomorrowStart.year,
      tomorrowStart.month,
      tomorrowStart.day + 1,
    );

    final active = allAppointments
        .where(
          (AppointmentEntity a) =>
              a.syncStatus != AppointmentSyncStatus.pendingDelete,
        )
        .toList(growable: false);

    final todayAppointments =
        active.where((AppointmentEntity a) {
          final start = a.startTime.toLocal();
          return !start.isBefore(todayStart) && start.isBefore(tomorrowStart);
        }).toList()..sort(
          (AppointmentEntity a, AppointmentEntity b) =>
              a.startTime.compareTo(b.startTime),
        );

    final tomorrowAppointments = active
        .where((AppointmentEntity a) {
          final start = a.startTime.toLocal();
          return !start.isBefore(tomorrowStart) &&
              start.isBefore(dayAfterTomorrow);
        })
        .toList(growable: false);

    final todayConfirmed = todayAppointments
        .where((AppointmentEntity a) => a.reminderSent)
        .length;
    final tomorrowPending = tomorrowAppointments
        .where((AppointmentEntity a) => !a.reminderSent)
        .length;

    final upcomingToday = todayAppointments
        .where((AppointmentEntity a) => !a.endTime.toLocal().isBefore(localNow))
        .toList(growable: false);
    final nextAppointment = upcomingToday.isNotEmpty
        ? upcomingToday.first
        : null;

    final displaySource = upcomingToday.isNotEmpty
        ? upcomingToday
        : todayAppointments;
    final items = displaySource
        .take(5)
        .map((AppointmentEntity appt) {
          final worker = preferences.isMultiWorkerActive
              ? preferences.workerById(appt.workerId)
              : null;
          return <String, dynamic>{
            'time': DateFormatters.formatTime(appt.startTime),
            'title': privacyMode ? l10n.widgetPrivateLabel : appt.title,
            'client': privacyMode ? l10n.widgetPrivateLabel : appt.clientName,
            'confirmed': appt.reminderSent,
            'workerColor': worker?.colorValue ?? 0xFF1A73E8,
          };
        })
        .toList(growable: false);

    Map<String, dynamic>? nextMap;
    if (nextAppointment != null) {
      final worker = preferences.isMultiWorkerActive
          ? preferences.workerById(nextAppointment.workerId)
          : null;
      nextMap = <String, dynamic>{
        'time': DateFormatters.formatTimeRange(
          nextAppointment.startTime,
          nextAppointment.endTime,
        ),
        'title': privacyMode ? l10n.widgetPrivateLabel : nextAppointment.title,
        'client': privacyMode
            ? l10n.widgetPrivateLabel
            : nextAppointment.clientName,
        'confirmed': nextAppointment.reminderSent,
        'workerColor': worker?.colorValue ?? 0xFF1A73E8,
      };
    }

    return <String, dynamic>{
      'dateLabel': DateFormatters.formatShortDate(todayStart),
      'todayTotal': todayAppointments.length,
      'todayConfirmed': todayConfirmed,
      'tomorrowTotal': tomorrowAppointments.length,
      'tomorrowPending': tomorrowPending,
      'privacyMode': privacyMode,
      'next': nextMap,
      'items': items,
      'labels': <String, String>{
        'emptyToday': l10n.widgetNoAppointmentsToday,
        'nextBadge': l10n.widgetNextBadge,
        'todayTitle': l10n.widgetTodayTitle,
        'summaryTitle': l10n.widgetSummaryTitle,
        'todayLabel': l10n.widgetTodayLabel,
        'pendingTomorrowLabel': l10n.widgetPendingTomorrowLabel,
        'confirmedTodayLabel': l10n.widgetConfirmedTodayLabel,
        'newBtn': l10n.widgetNewButton,
        'remindersBtn': l10n.widgetRemindersButton,
      },
      'updatedAtMs': localNow.millisecondsSinceEpoch,
    };
  }

  Future<void> pushSnapshot(Map<String, dynamic> payload) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('updateWidgets', <String, dynamic>{
        'payloadJson': jsonEncode(payload),
      });
    } on MissingPluginException {
      // Ignored in tests or unsupported platforms.
    } on PlatformException {
      // Non-critical widget update error.
    }
  }

  Future<void> clearWidgets() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('clearWidgets');
    } on MissingPluginException {
      // Ignored in tests.
    } on PlatformException {
      // Non-critical.
    }
  }

  Future<bool> requestPinWidget(NudgeHomeWidgetKind kind) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestPinWidget',
        <String, dynamic>{'kind': kind.wireValue},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<HomeWidgetAction?> consumePendingAction() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final raw = await _channel.invokeMethod<String>('consumePendingAction');
      return HomeWidgetAction.parse(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  void listenForActions(void Function(HomeWidgetAction action) onAction) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onWidgetAction') {
        final action = HomeWidgetAction.parse(call.arguments as String?);
        if (action != null) {
          onAction(action);
        }
      }
    });
  }
}

final homeWidgetSyncServiceProvider = Provider<HomeWidgetSyncService>((
  Ref ref,
) {
  return const HomeWidgetSyncService();
});

/// Keeps Android home screen widgets continuously synchronized whenever active
/// appointments, workspace preferences, or privacy lock options change.
final homeWidgetAutoSyncProvider = Provider<void>((Ref ref) {
  final service = ref.watch(homeWidgetSyncServiceProvider);
  final appointments = ref.watch(allActiveAppointmentsProvider).valueOrNull;
  final prefs = ref.watch(appPreferencesProvider).valueOrNull;
  final security = ref.watch(securityLockControllerProvider).prefs;

  if (appointments == null || prefs == null) {
    return;
  }

  final payload = HomeWidgetSyncService.buildPayload(
    allAppointments: appointments,
    preferences: prefs,
    privacyMode:
        security.biometricLockEnabled && security.hideWidgetDetailsWhenLocked,
    l10n: AppLocalizations.current,
    now: DateTime.now(),
  );
  unawaited(service.pushSnapshot(payload));
});
