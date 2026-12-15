import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/database/app_database.dart';
import 'package:nudge/core/network/connectivity_service.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/data/appointments_repository_impl.dart';
import 'package:nudge/features/appointments/data/firestore_appointments_datasource.dart';
import 'package:nudge/features/appointments/data/google_calendar_datasource.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/appointments/domain/appointments_repository.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/auth/presentation/auth_controller.dart';
import 'package:nudge/features/reminders/data/whatsapp_launcher_service.dart';
import 'package:nudge/features/settings/data/settings_repository.dart';

final localAppointmentsDatasourceProvider =
    Provider<LocalAppointmentsDatasource>((Ref ref) {
      final db = ref.watch(appDatabaseProvider);
      return LocalAppointmentsDatasource(db);
    });

final googleCalendarDatasourceProvider = Provider<GoogleCalendarDatasource>((
  Ref ref,
) {
  final authRepository = ref.watch(authRepositoryProvider);
  return GoogleCalendarDatasourceImpl(authRepository);
});

final appointmentsRepositoryProvider = Provider<AppointmentsRepository>((
  Ref ref,
) {
  return AppointmentsRepositoryImpl(
    localDatasource: ref.watch(localAppointmentsDatasourceProvider),
    remoteDatasource: ref.watch(googleCalendarDatasourceProvider),
    firestoreDatasource: ref.watch(firestoreSyncDatasourceProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
    authRepository: ref.watch(authRepositoryProvider),
    preferencesProvider: () =>
        ref.read(settingsRepositoryProvider).getPreferences(),
  );
});

/// Selected worker filter in `AgendaScreen` (`null` = all workers).
final selectedWorkerFilterProvider = StateProvider<String?>((Ref ref) => null);

/// Currently selected calendar day in `AgendaScreen`.
final selectedDateProvider = StateProvider<DateTime>((Ref ref) {
  return DateFormatters.startOfDay(DateTime.now());
});

/// Reactive list of appointments for [selectedDateProvider].
final selectedDayAppointmentsProvider = StreamProvider<List<AppointmentEntity>>(
  (Ref ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final repository = ref.watch(appointmentsRepositoryProvider);
    return repository.watchAppointmentsForDay(selectedDate);
  },
);

/// Reactive list of appointments for any given local calendar day.
final appointmentsForDateProvider =
    StreamProvider.family<List<AppointmentEntity>, DateTime>((
      Ref ref,
      DateTime day,
    ) {
      final normalized = DateFormatters.startOfDay(day);
      final repository = ref.watch(appointmentsRepositoryProvider);
      return repository.watchAppointmentsForDay(normalized);
    });

/// Reactive earliest future day's appointments after [selectedDateProvider].
final nextUpcomingDayProvider =
    StreamProvider<({DateTime? date, List<AppointmentEntity> appointments})>((
      Ref ref,
    ) {
      final selectedDate = ref.watch(selectedDateProvider);
      final todayStart = DateFormatters.startOfDay(DateTime.now());
      if (DateFormatters.startOfDay(selectedDate).isBefore(todayStart)) {
        return Stream<
          ({DateTime? date, List<AppointmentEntity> appointments})
        >.value((date: null, appointments: const <AppointmentEntity>[]));
      }
      final repository = ref.watch(appointmentsRepositoryProvider);
      final prefs = ref.watch(appPreferencesProvider).valueOrNull;
      final rawWorkerFilter = ref.watch(selectedWorkerFilterProvider);
      final validWorkerIds = prefs == null
          ? const <String>{}
          : prefs.workers.map((w) => w.id).toSet();
      final isValidFilter =
          prefs != null &&
          prefs.isMultiWorkerActive &&
          rawWorkerFilter != null &&
          (rawWorkerFilter == AppConstants.unassignedWorkerFilterId ||
              validWorkerIds.contains(rawWorkerFilter));
      final effectiveWorkerFilter = isValidFilter ? rawWorkerFilter : null;
      return repository.watchNextUpcomingDayAppointments(
        selectedDate,
        workerId: effectiveWorkerFilter,
        validWorkerIds: validWorkerIds,
      );
    });

/// Reactive flag indicating whether the initial onboarding flow completed.
final onboardingCompletedProvider = StreamProvider<bool>((Ref ref) {
  return ref
      .watch(localAppointmentsDatasourceProvider)
      .watchOnboardingCompleted();
});

/// Reactive stream of all active appointments ordered newest first.
final allActiveAppointmentsProvider = StreamProvider<List<AppointmentEntity>>((
  Ref ref,
) {
  return ref.watch(appointmentsRepositoryProvider).watchAllActiveAppointments();
});

/// Reactive list of all appointments scheduled for tomorrow.
final tomorrowAppointmentsProvider = StreamProvider<List<AppointmentEntity>>((
  Ref ref,
) {
  final repository = ref.watch(appointmentsRepositoryProvider);
  final range = DateFormatters.tomorrowRange();
  return repository.watchAppointmentsForRange(range.start, range.end);
});

/// Reactive list of appointments within a 35-day window around [selectedDateProvider].
final agendaWindowAppointmentsProvider =
    StreamProvider<List<AppointmentEntity>>((Ref ref) {
      final selectedDate = ref.watch(selectedDateProvider);
      final repository = ref.watch(appointmentsRepositoryProvider);
      final start = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day - 14,
      );
      final end = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day + 21,
      );
      return repository.watchAppointmentsForRange(start, end);
    });

/// Reactive list of appointments for any given local calendar month.
final appointmentsForMonthProvider =
    StreamProvider.family<List<AppointmentEntity>, DateTime>((
      Ref ref,
      DateTime month,
    ) {
      final repository = ref.watch(appointmentsRepositoryProvider);
      final monthStart = DateTime(month.year, month.month, 1);
      final nextMonthStart = DateTime(month.year, month.month + 1, 1);
      return repository.watchAppointmentsForRange(monthStart, nextMonthStart);
    });

/// Reactive set of dates within a 35-day window around [selectedDateProvider]
/// that have at least one scheduled appointment.
final agendaMarkedDatesProvider = StreamProvider<Set<DateTime>>((Ref ref) {
  final selectedDate = ref.watch(selectedDateProvider);
  final repository = ref.watch(appointmentsRepositoryProvider);
  final start = DateTime(
    selectedDate.year,
    selectedDate.month,
    selectedDate.day - 14,
  );
  final end = DateTime(
    selectedDate.year,
    selectedDate.month,
    selectedDate.day + 21,
  );
  return repository.watchAppointmentDatesInRange(start, end);
});

/// Reactive count of pending local mutations awaiting Calendar sync.
final pendingSyncCountProvider = StreamProvider<int>((Ref ref) {
  final repository = ref.watch(appointmentsRepositoryProvider);
  return repository.watchPendingSyncCount();
});

/// Controller exposing offline-first CRUD actions for appointments.
class AppointmentsController extends Notifier<void> {
  @override
  void build() {}

  AppointmentsRepository get _repository =>
      ref.read(appointmentsRepositoryProvider);

  Future<AppointmentEntity> createAppointment(AppointmentInput input) {
    return _repository.createAppointment(input);
  }

  Future<AppointmentEntity> updateAppointment(
    AppointmentEntity existing,
    AppointmentInput input,
  ) {
    return _repository.updateAppointment(existing, input);
  }

  Future<void> deleteAppointment(AppointmentEntity appointment) {
    return _repository.deleteAppointment(appointment);
  }

  Future<void> markReminderSent(int appointmentId, {bool sent = true}) {
    return _repository.markReminderSent(appointmentId, sent: sent);
  }

  Future<bool> sendWhatsAppReminder({
    required AppointmentEntity appointment,
    required String templateBody,
    bool markSent = true,
  }) async {
    final launched = await ref
        .read(whatsappLauncherServiceProvider)
        .sendAppointmentReminder(
          appointment: appointment,
          templateBody: templateBody,
        );
    if (launched && markSent && !appointment.reminderSent) {
      await markReminderSent(appointment.id);
    }
    return launched;
  }
}

final appointmentsControllerProvider =
    NotifierProvider<AppointmentsController, void>(AppointmentsController.new);
