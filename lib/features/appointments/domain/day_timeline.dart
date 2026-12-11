import 'dart:math' as math;

import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Contiguous free time window inside a day's timeline where appointments
/// can still be scheduled.
class AvailableTimeRange {
  const AvailableTimeRange({
    required this.startMinutes,
    required this.endMinutes,
    required this.slotCount,
  });

  final int startMinutes;
  final int endMinutes;

  /// Number of configured schedule slots inside this window (`0` when derived
  /// solely from gaps between unconfigured-schedule appointments).
  final int slotCount;

  int get durationMinutes => endMinutes - startMinutes;

  DateTime startDateTime(DateTime day) {
    final local = day.toLocal();
    return DateTime(
      local.year,
      local.month,
      local.day,
    ).add(Duration(minutes: startMinutes));
  }

  DateTime endDateTime(DateTime day) {
    final local = day.toLocal();
    return DateTime(
      local.year,
      local.month,
      local.day,
    ).add(Duration(minutes: endMinutes));
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AvailableTimeRange &&
        other.startMinutes == startMinutes &&
        other.endMinutes == endMinutes &&
        other.slotCount == slotCount;
  }

  @override
  int get hashCode => Object.hash(startMinutes, endMinutes, slotCount);
}

/// Polymorphic element in the Agenda day list: a booked appointment, a
/// configured worker break, or an empty card representing an available time
/// range.
sealed class DayTimelineItem {
  const DayTimelineItem();
}

final class DayAppointmentItem extends DayTimelineItem {
  const DayAppointmentItem(this.appointment);

  final AppointmentEntity appointment;
}

final class DayBreakItem extends DayTimelineItem {
  const DayBreakItem(this.scheduleBreak);

  final ScheduleBreak scheduleBreak;
}

final class DayAvailableGapItem extends DayTimelineItem {
  const DayAvailableGapItem(this.range);

  final AvailableTimeRange range;
}

/// Builds a chronological mix of booked [DayAppointmentItem]s, worker
/// [DayBreakItem]s, and empty [DayAvailableGapItem]s for a day that has at
/// least one appointment.
abstract final class DayTimelineBuilder {
  static List<DayTimelineItem> build({
    required DateTime day,
    required List<AppointmentEntity> dayAppointments,
    required ScheduleConfig schedule,
    bool multiWorkerEnabled = false,
    String? workerFilterId,
    Set<String>? activeWorkerIds,
  }) {
    final activeAppointments = dayAppointments
        .where((AppointmentEntity a) {
          if (a.syncStatus == AppointmentSyncStatus.pendingDelete) {
            return false;
          }
          if (!multiWorkerEnabled || workerFilterId == null) {
            return true;
          }
          if (workerFilterId == AppConstants.unassignedWorkerFilterId) {
            return a.workerId == null || a.workerId!.trim().isEmpty;
          }
          return a.workerId == workerFilterId;
        })
        .toList(growable: false);

    if (activeAppointments.isEmpty) {
      return const <DayTimelineItem>[];
    }

    final sortedAppointments = List<AppointmentEntity>.of(activeAppointments)
      ..sort((AppointmentEntity a, AppointmentEntity b) {
        final startCmp = a.startTime.compareTo(b.startTime);
        if (startCmp != 0) {
          return startCmp;
        }
        final endCmp = a.endTime.compareTo(b.endTime);
        if (endCmp != 0) {
          return endCmp;
        }
        return a.id.compareTo(b.id);
      });

    if (multiWorkerEnabled &&
        workerFilterId == AppConstants.unassignedWorkerFilterId) {
      return sortedAppointments
          .map(DayAppointmentItem.new)
          .toList(growable: false);
    }

    final localDay = day.toLocal();
    final dayStart = DateTime(localDay.year, localDay.month, localDay.day);

    int minutesFromDayStart(DateTime dt) {
      return dt.toLocal().difference(dayStart).inMinutes.clamp(0, 24 * 60);
    }

    final dayBreaks = schedule.breaksForDay(
      day: dayStart,
      multiWorkerEnabled: multiWorkerEnabled,
      workerId: workerFilterId,
      activeWorkerIds: activeWorkerIds,
    );
    final blockingBreaks = (multiWorkerEnabled && workerFilterId == null)
        ? dayBreaks
              .where((ScheduleBreak b) => b.workerId == null)
              .toList(growable: false)
        : dayBreaks;

    final ranges = schedule.hasConfiguredSlots
        ? _buildConfiguredGapRanges(
            day: dayStart,
            dayAppointments: sortedAppointments,
            schedule: schedule,
            multiWorkerEnabled: multiWorkerEnabled && workerFilterId != null,
            workerId: workerFilterId,
          )
        : _buildUnconfiguredGapRanges(
            sortedAppointments: sortedAppointments,
            blockingBreaks: blockingBreaks,
            minutesFromDayStart: minutesFromDayStart,
            minimumGapMinutes: schedule.defaultSlotDurationMinutes,
          );

    if (ranges.isEmpty && dayBreaks.isEmpty) {
      return sortedAppointments
          .map(DayAppointmentItem.new)
          .toList(growable: false);
    }

    final entries =
        <({int startMinutes, int order, DayTimelineItem item})>[
          for (final b in dayBreaks)
            (startMinutes: b.startMinutes, order: 0, item: DayBreakItem(b)),
          for (final appt in sortedAppointments)
            (
              startMinutes: minutesFromDayStart(appt.startTime),
              order: 1,
              item: DayAppointmentItem(appt),
            ),
          for (final range in ranges)
            (
              startMinutes: range.startMinutes,
              order: 2,
              item: DayAvailableGapItem(range),
            ),
        ]..sort((a, b) {
          final startCmp = a.startMinutes.compareTo(b.startMinutes);
          if (startCmp != 0) {
            return startCmp;
          }
          return a.order.compareTo(b.order);
        });

    return List<DayTimelineItem>.unmodifiable(entries.map((e) => e.item));
  }

  static List<AvailableTimeRange> _buildConfiguredGapRanges({
    required DateTime day,
    required List<AppointmentEntity> dayAppointments,
    required ScheduleConfig schedule,
    required bool multiWorkerEnabled,
    required String? workerId,
  }) {
    final freeSlots = schedule.availableSlotsForDay(
      day: day,
      dayAppointments: dayAppointments,
      multiWorkerEnabled: multiWorkerEnabled,
      workerId: workerId,
    );
    if (freeSlots.isEmpty) {
      return const <AvailableTimeRange>[];
    }

    final duration = schedule.defaultSlotDurationMinutes > 0
        ? schedule.defaultSlotDurationMinutes
        : AppConstants.defaultSlotDurationMinutes;
    final ranges = <AvailableTimeRange>[];

    var rangeStart = freeSlots.first;
    var rangeEnd = math.min(24 * 60, rangeStart + duration);
    var slotCount = 1;

    for (var i = 1; i < freeSlots.length; i++) {
      final slotStart = freeSlots[i];
      final slotEnd = math.min(24 * 60, slotStart + duration);
      if (slotStart <= rangeEnd) {
        rangeEnd = math.max(rangeEnd, slotEnd);
        slotCount++;
      } else {
        if (rangeEnd > rangeStart) {
          ranges.add(
            AvailableTimeRange(
              startMinutes: rangeStart,
              endMinutes: rangeEnd,
              slotCount: slotCount,
            ),
          );
        }
        rangeStart = slotStart;
        rangeEnd = slotEnd;
        slotCount = 1;
      }
    }

    if (rangeEnd > rangeStart) {
      ranges.add(
        AvailableTimeRange(
          startMinutes: rangeStart,
          endMinutes: rangeEnd,
          slotCount: slotCount,
        ),
      );
    }

    return ranges;
  }

  static List<AvailableTimeRange> _buildUnconfiguredGapRanges({
    required List<AppointmentEntity> sortedAppointments,
    required List<ScheduleBreak> blockingBreaks,
    required int Function(DateTime dt) minutesFromDayStart,
    required int minimumGapMinutes,
  }) {
    final busyIntervals =
        <({int start, int end})>[
          for (final appt in sortedAppointments)
            (
              start: minutesFromDayStart(appt.startTime),
              end: minutesFromDayStart(appt.endTime),
            ),
          for (final b in blockingBreaks)
            (start: b.startMinutes, end: b.endMinutes),
        ]..sort((a, b) {
          final startCmp = a.start.compareTo(b.start);
          return startCmp != 0 ? startCmp : a.end.compareTo(b.end);
        });

    if (busyIntervals.length < 2) {
      return const <AvailableTimeRange>[];
    }

    final threshold = minimumGapMinutes > 0 ? minimumGapMinutes : 15;
    final ranges = <AvailableTimeRange>[];
    var runningEnd = busyIntervals.first.end;

    for (var i = 1; i < busyIntervals.length; i++) {
      final interval = busyIntervals[i];
      if (interval.start - runningEnd >= threshold) {
        ranges.add(
          AvailableTimeRange(
            startMinutes: runningEnd,
            endMinutes: interval.start,
            slotCount: 0,
          ),
        );
      }
      if (interval.end > runningEnd) {
        runningEnd = interval.end;
      }
    }

    return ranges;
  }
}
