import 'dart:convert';

import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';

/// Official Google Calendar API v3 event color option mapped to a worker color.
class WorkerColorOption {
  const WorkerColorOption({
    required this.colorId,
    required this.colorValue,
    required this.nameEs,
    required this.nameEn,
  });

  final String colorId;
  final int colorValue;
  final String nameEs;
  final String nameEn;
}

/// Official 11-color Google Calendar event palette ordered for maximum contrast.
abstract final class WorkerColorPalette {
  static const String defaultColorId = '7';

  static const List<WorkerColorOption> options = <WorkerColorOption>[
    WorkerColorOption(
      colorId: '7',
      colorValue: 0xFF039BE5,
      nameEs: 'Azul cielo',
      nameEn: 'Peacock',
    ),
    WorkerColorOption(
      colorId: '2',
      colorValue: 0xFF33B679,
      nameEs: 'Salvia',
      nameEn: 'Sage',
    ),
    WorkerColorOption(
      colorId: '6',
      colorValue: 0xFFF4511E,
      nameEs: 'Mandarina',
      nameEn: 'Tangerine',
    ),
    WorkerColorOption(
      colorId: '3',
      colorValue: 0xFF8E24AA,
      nameEs: 'Uva',
      nameEn: 'Grape',
    ),
    WorkerColorOption(
      colorId: '9',
      colorValue: 0xFF3F51B5,
      nameEs: 'Arándano',
      nameEn: 'Blueberry',
    ),
    WorkerColorOption(
      colorId: '4',
      colorValue: 0xFFE67C73,
      nameEs: 'Flamenco',
      nameEn: 'Flamingo',
    ),
    WorkerColorOption(
      colorId: '5',
      colorValue: 0xFFF6BF26,
      nameEs: 'Plátano',
      nameEn: 'Banana',
    ),
    WorkerColorOption(
      colorId: '10',
      colorValue: 0xFF0B8043,
      nameEs: 'Albahaca',
      nameEn: 'Basil',
    ),
    WorkerColorOption(
      colorId: '11',
      colorValue: 0xFFD50000,
      nameEs: 'Tomate',
      nameEn: 'Tomato',
    ),
    WorkerColorOption(
      colorId: '1',
      colorValue: 0xFF7986CB,
      nameEs: 'Lavanda',
      nameEn: 'Lavender',
    ),
    WorkerColorOption(
      colorId: '8',
      colorValue: 0xFF616161,
      nameEs: 'Grafito',
      nameEn: 'Graphite',
    ),
  ];

  static bool isValidColorId(String? colorId) {
    if (colorId == null || colorId.trim().isEmpty) {
      return false;
    }
    final clean = colorId.trim();
    return options.any((WorkerColorOption o) => o.colorId == clean);
  }

  static WorkerColorOption byColorId(String? colorId) {
    final clean = colorId?.trim();
    for (final option in options) {
      if (option.colorId == clean) {
        return option;
      }
    }
    return options.first;
  }

  static String nextUnusedColorId(Iterable<String> usedColorIds) {
    final used = usedColorIds.map((String e) => e.trim()).toList();
    final usedSet = used.toSet();
    for (final option in options) {
      if (!usedSet.contains(option.colorId)) {
        return option.colorId;
      }
    }
    return options[used.length % options.length].colorId;
  }
}

/// Configurable worker/agent profile in multi-worker mode.
class WorkerProfile {
  const WorkerProfile({
    required this.id,
    required this.name,
    this.colorId = WorkerColorPalette.defaultColorId,
    this.notes = '',
  });

  factory WorkerProfile.fromMap(Map<String, dynamic> map) {
    final rawColorId = (map['colorId'] as String?)?.trim();
    return WorkerProfile(
      id: (map['id'] as String?)?.trim() ?? '',
      name: (map['name'] as String?)?.trim() ?? '',
      colorId: WorkerColorPalette.byColorId(rawColorId).colorId,
      notes: (map['notes'] as String?)?.trim() ?? '',
    );
  }

  final String id;
  final String name;
  final String colorId;
  final String notes;

  int get colorValue => WorkerColorPalette.byColorId(colorId).colorValue;

  WorkerProfile copyWith({
    String? id,
    String? name,
    String? colorId,
    String? notes,
  }) {
    return WorkerProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      colorId: WorkerColorPalette.byColorId(colorId ?? this.colorId).colorId,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'name': name,
    'colorId': colorId,
    if (notes.isNotEmpty) 'notes': notes,
  };

  static List<WorkerProfile> decodeList(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List<dynamic>) {
        return const <WorkerProfile>[];
      }
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (Map<dynamic, dynamic> e) =>
                WorkerProfile.fromMap(Map<String, dynamic>.from(e)),
          )
          .where((WorkerProfile w) => w.id.isNotEmpty && w.name.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <WorkerProfile>[];
    }
  }

  static String encodeList(List<WorkerProfile> items) =>
      jsonEncode(items.map((e) => e.toMap()).toList(growable: false));

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WorkerProfile &&
        other.id == id &&
        other.name == name &&
        other.colorId == colorId &&
        other.notes == notes;
  }

  @override
  int get hashCode => Object.hash(id, name, colorId, notes);
}

/// Configurable non-working day or inclusive vacation date range.
/// Dates are persisted as `YYYY-MM-DD` local calendar keys.
class NonWorkingPeriod {
  const NonWorkingPeriod({
    required this.id,
    this.label = '',
    required this.startDate,
    required this.endDate,
  });

  factory NonWorkingPeriod.fromDates({
    required String id,
    String label = '',
    required DateTime start,
    required DateTime end,
  }) {
    final startLocal = DateTime(
      start.toLocal().year,
      start.toLocal().month,
      start.toLocal().day,
    );
    final endLocal = DateTime(
      end.toLocal().year,
      end.toLocal().month,
      end.toLocal().day,
    );
    final orderedStart = endLocal.isBefore(startLocal) ? endLocal : startLocal;
    final orderedEnd = endLocal.isBefore(startLocal) ? startLocal : endLocal;
    return NonWorkingPeriod(
      id: id.trim(),
      label: label.trim(),
      startDate: formatDateKey(orderedStart),
      endDate: formatDateKey(orderedEnd),
    );
  }

  factory NonWorkingPeriod.fromMap(Map<String, dynamic> map) {
    final rawStart = (map['startDate'] as String?)?.trim() ?? '';
    final rawEnd = (map['endDate'] as String?)?.trim() ?? '';
    final parsedStart = parseDateKey(rawStart);
    final parsedEnd = parseDateKey(rawEnd);
    if (parsedStart == null && parsedEnd == null) {
      return const NonWorkingPeriod(id: '', startDate: '', endDate: '');
    }
    final effectiveStart = parsedStart ?? parsedEnd!;
    final effectiveEnd = parsedEnd ?? parsedStart!;
    return NonWorkingPeriod.fromDates(
      id: (map['id'] as String?)?.trim() ?? '',
      label: (map['label'] as String?)?.trim() ?? '',
      start: effectiveStart,
      end: effectiveEnd,
    );
  }

  final String id;
  final String label;
  final String startDate;
  final String endDate;

  DateTime get startDateTime =>
      parseDateKey(startDate) ?? DateTime.fromMillisecondsSinceEpoch(0);

  DateTime get endDateTime => parseDateKey(endDate) ?? startDateTime;

  bool get isSingleDay => startDate == endDate;

  bool containsDate(DateTime day) {
    if (startDate.isEmpty || endDate.isEmpty) {
      return false;
    }
    final key = formatDateKey(day);
    return key.compareTo(startDate) >= 0 && key.compareTo(endDate) <= 0;
  }

  NonWorkingPeriod copyWith({
    String? id,
    String? label,
    String? startDate,
    String? endDate,
  }) {
    final nextStart = startDate ?? this.startDate;
    final nextEnd = endDate ?? this.endDate;
    final parsedStart = parseDateKey(nextStart);
    final parsedEnd = parseDateKey(nextEnd);
    if (parsedStart != null && parsedEnd != null) {
      return NonWorkingPeriod.fromDates(
        id: id ?? this.id,
        label: label ?? this.label,
        start: parsedStart,
        end: parsedEnd,
      );
    }
    return NonWorkingPeriod(
      id: id ?? this.id,
      label: label ?? this.label,
      startDate: nextStart,
      endDate: nextEnd,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'label': label,
    'startDate': startDate,
    'endDate': endDate,
  };

  static String formatDateKey(DateTime day) {
    final local = day.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? parseDateKey(String raw) {
    final trimmed = raw.trim();
    final parts = trimmed.split('-');
    if (parts.length != 3) {
      return null;
    }
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null || m < 1 || m > 12 || d < 1) {
      return null;
    }
    final dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) {
      return null;
    }
    return dt;
  }

  static List<NonWorkingPeriod> decodeList(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List<dynamic>) {
        return const <NonWorkingPeriod>[];
      }
      final parsed = decoded
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (Map<dynamic, dynamic> e) =>
                NonWorkingPeriod.fromMap(Map<String, dynamic>.from(e)),
          )
          .where(
            (NonWorkingPeriod p) =>
                p.startDate.isNotEmpty && p.endDate.isNotEmpty,
          )
          .toList();
      parsed.sort((NonWorkingPeriod a, NonWorkingPeriod b) {
        final cmp = a.startDate.compareTo(b.startDate);
        return cmp != 0 ? cmp : a.endDate.compareTo(b.endDate);
      });
      return List<NonWorkingPeriod>.unmodifiable(parsed);
    } catch (_) {
      return const <NonWorkingPeriod>[];
    }
  }

  static String encodeList(List<NonWorkingPeriod> items) =>
      jsonEncode(items.map((e) => e.toMap()).toList(growable: false));

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NonWorkingPeriod &&
        other.id == id &&
        other.label == label &&
        other.startDate == startDate &&
        other.endDate == endDate;
  }

  @override
  int get hashCode => Object.hash(id, label, startDate, endDate);
}

/// Custom service or appointment reason configurable in Settings.
class CustomServiceItem {
  const CustomServiceItem({
    required this.id,
    required this.name,
    required this.durationMinutes,
  });

  factory CustomServiceItem.fromMap(Map<String, dynamic> map) {
    final rawDuration = (map['durationMinutes'] as num?)?.toInt();
    return CustomServiceItem(
      id: (map['id'] as String?)?.trim() ?? '',
      name: (map['name'] as String?)?.trim() ?? '',
      durationMinutes: (rawDuration != null && rawDuration > 0)
          ? rawDuration
          : AppConstants.defaultSlotDurationMinutes,
    );
  }

  final String id;
  final String name;
  final int durationMinutes;

  CustomServiceItem copyWith({String? id, String? name, int? durationMinutes}) {
    return CustomServiceItem(
      id: id ?? this.id,
      name: name ?? this.name,
      durationMinutes: durationMinutes ?? this.durationMinutes,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'name': name,
    'durationMinutes': durationMinutes,
  };

  static List<CustomServiceItem> decodeList(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List<dynamic>) {
        return const <CustomServiceItem>[];
      }
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (Map<dynamic, dynamic> e) =>
                CustomServiceItem.fromMap(Map<String, dynamic>.from(e)),
          )
          .where((CustomServiceItem item) => item.name.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <CustomServiceItem>[];
    }
  }

  static String encodeList(List<CustomServiceItem> items) =>
      jsonEncode(items.map((e) => e.toMap()).toList(growable: false));

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CustomServiceItem &&
        other.id == id &&
        other.name == name &&
        other.durationMinutes == durationMinutes;
  }

  @override
  int get hashCode => Object.hash(id, name, durationMinutes);
}

/// Configurable break window belonging either to solo mode / all workers
/// (`workerId == null`) or to a specific worker (`workerId != null`).
class ScheduleBreak {
  const ScheduleBreak({
    required this.id,
    this.label = '',
    required this.startMinutes,
    required this.endMinutes,
    this.workerId,
    this.weekdays = const <int>[],
    this.specificDate,
  });

  factory ScheduleBreak.fromMap(Map<String, dynamic> map) {
    final rawStart = (map['startMinutes'] as num?)?.toInt() ?? -1;
    final rawEnd = (map['endMinutes'] as num?)?.toInt() ?? -1;
    final rawWorkerId = (map['workerId'] as String?)?.trim();
    final rawSpecificDate = (map['specificDate'] as String?)?.trim();
    final parsedSpecificDate =
        (rawSpecificDate != null && rawSpecificDate.isNotEmpty)
        ? NonWorkingPeriod.parseDateKey(rawSpecificDate)
        : null;
    final normalizedSpecificDate = parsedSpecificDate != null
        ? NonWorkingPeriod.formatDateKey(parsedSpecificDate)
        : null;

    final weekdaySet = <int>{};
    if (normalizedSpecificDate == null && map['weekdays'] is List<dynamic>) {
      for (final value in map['weekdays'] as List<dynamic>) {
        final day = (value as num?)?.toInt();
        if (day != null && day >= 1 && day <= 7) {
          weekdaySet.add(day);
        }
      }
    }
    final sortedWeekdays = weekdaySet.toList()..sort();

    return ScheduleBreak(
      id: (map['id'] as String?)?.trim() ?? '',
      label: (map['label'] as String?)?.trim() ?? '',
      startMinutes: rawStart,
      endMinutes: rawEnd,
      workerId: (rawWorkerId != null && rawWorkerId.isNotEmpty)
          ? rawWorkerId
          : null,
      weekdays: List<int>.unmodifiable(sortedWeekdays),
      specificDate: normalizedSpecificDate,
    );
  }

  final String id;
  final String label;
  final int startMinutes;
  final int endMinutes;
  final String? workerId;
  final List<int> weekdays;
  final String? specificDate;

  DateTime? get specificDateTime => specificDate != null
      ? NonWorkingPeriod.parseDateKey(specificDate!)
      : null;

  bool get isSpecificDate => specificDate != null && specificDate!.isNotEmpty;

  bool get isDaily =>
      !isSpecificDate && (weekdays.isEmpty || weekdays.length == 7);

  bool get isValid =>
      id.trim().isNotEmpty &&
      startMinutes >= 0 &&
      startMinutes < 24 * 60 &&
      endMinutes > startMinutes &&
      endMinutes <= 24 * 60;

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

  bool appliesToDate(DateTime day) {
    if (!isValid) {
      return false;
    }
    if (isSpecificDate) {
      return specificDate == NonWorkingPeriod.formatDateKey(day);
    }
    if (weekdays.isNotEmpty) {
      return weekdays.contains(day.toLocal().weekday);
    }
    return true;
  }

  bool overlapsRange(DateTime startTime, DateTime endTime) {
    final startLocal = startTime.toLocal();
    final endLocal = endTime.toLocal();
    if (!isValid || !endLocal.isAfter(startLocal)) {
      return false;
    }
    var currentDay = DateTime(
      startLocal.year,
      startLocal.month,
      startLocal.day,
    );
    final lastDay = DateTime(endLocal.year, endLocal.month, endLocal.day);
    while (!currentDay.isAfter(lastDay)) {
      if (appliesToDate(currentDay)) {
        final breakStart = startDateTime(currentDay);
        final breakEnd = endDateTime(currentDay);
        if (startLocal.isBefore(breakEnd) && endLocal.isAfter(breakStart)) {
          return true;
        }
      }
      currentDay = DateTime(
        currentDay.year,
        currentDay.month,
        currentDay.day + 1,
      );
    }
    return false;
  }

  ScheduleBreak copyWith({
    String? id,
    String? label,
    int? startMinutes,
    int? endMinutes,
    String? workerId,
    bool clearWorkerId = false,
    List<int>? weekdays,
    String? specificDate,
    bool clearSpecificDate = false,
  }) {
    final nextSpecific = clearSpecificDate
        ? null
        : (specificDate ?? this.specificDate);
    final nextWeekdays = (nextSpecific != null && nextSpecific.isNotEmpty)
        ? const <int>[]
        : List<int>.unmodifiable(
            ((weekdays ?? this.weekdays)
                  .where((int d) => d >= 1 && d <= 7)
                  .toSet()
                  .toList())
              ..sort(),
          );
    return ScheduleBreak(
      id: (id ?? this.id).trim(),
      label: (label ?? this.label).trim(),
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      workerId: clearWorkerId ? null : (workerId ?? this.workerId),
      weekdays: nextWeekdays,
      specificDate: (nextSpecific != null && nextSpecific.isNotEmpty)
          ? nextSpecific
          : null,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id.trim(),
    if (label.trim().isNotEmpty) 'label': label.trim(),
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
    if (workerId != null && workerId!.trim().isNotEmpty)
      'workerId': workerId!.trim(),
    if (specificDate != null && specificDate!.isNotEmpty)
      'specificDate': specificDate
    else if (weekdays.isNotEmpty)
      'weekdays': weekdays,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ScheduleBreak ||
        other.id != id ||
        other.label != label ||
        other.startMinutes != startMinutes ||
        other.endMinutes != endMinutes ||
        other.workerId != workerId ||
        other.specificDate != specificDate ||
        other.weekdays.length != weekdays.length) {
      return false;
    }
    for (var i = 0; i < weekdays.length; i++) {
      if (other.weekdays[i] != weekdays[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    label,
    startMinutes,
    endMinutes,
    workerId,
    specificDate,
    Object.hashAll(weekdays),
  );
}

/// Configurable appointment time slots & default duration.
class ScheduleConfig {
  const ScheduleConfig({
    this.defaultSlotDurationMinutes = AppConstants.defaultSlotDurationMinutes,
    this.slotMinutesFromMidnight = const <int>[],
    this.breaks = const <ScheduleBreak>[],
  });

  factory ScheduleConfig.fromMap(Map<String, dynamic> map) {
    final rawDuration = (map['defaultSlotDurationMinutes'] as num?)?.toInt();
    final rawSlots = map['slotMinutesFromMidnight'];
    final slots = <int>{};
    if (rawSlots is List<dynamic>) {
      for (final value in rawSlots) {
        final mins = (value as num?)?.toInt();
        if (mins != null && mins >= 0 && mins < 24 * 60) {
          slots.add(mins);
        }
      }
    }
    final sortedSlots = slots.toList()..sort();

    final parsedBreaks = <ScheduleBreak>[];
    final rawBreaks = map['breaks'];
    if (rawBreaks is List<dynamic>) {
      for (final item in rawBreaks) {
        if (item is Map<dynamic, dynamic>) {
          final parsed = ScheduleBreak.fromMap(Map<String, dynamic>.from(item));
          if (parsed.isValid) {
            parsedBreaks.add(parsed);
          }
        }
      }
    }

    return ScheduleConfig(
      defaultSlotDurationMinutes: (rawDuration != null && rawDuration > 0)
          ? rawDuration
          : AppConstants.defaultSlotDurationMinutes,
      slotMinutesFromMidnight: List<int>.unmodifiable(sortedSlots),
      breaks: _normalizeBreaks(parsedBreaks),
    );
  }

  factory ScheduleConfig.fromJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map<dynamic, dynamic>) {
        return ScheduleConfig.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return const ScheduleConfig();
  }

  final int defaultSlotDurationMinutes;
  final List<int> slotMinutesFromMidnight;
  final List<ScheduleBreak> breaks;

  bool get hasConfiguredSlots => slotMinutesFromMidnight.isNotEmpty;

  ScheduleConfig copyWith({
    int? defaultSlotDurationMinutes,
    List<int>? slotMinutesFromMidnight,
    List<ScheduleBreak>? breaks,
  }) {
    final normalized =
        (slotMinutesFromMidnight ?? this.slotMinutesFromMidnight)
            .where((int m) => m >= 0 && m < 24 * 60)
            .toSet()
            .toList()
          ..sort();
    return ScheduleConfig(
      defaultSlotDurationMinutes:
          defaultSlotDurationMinutes ?? this.defaultSlotDurationMinutes,
      slotMinutesFromMidnight: List<int>.unmodifiable(normalized),
      breaks: _normalizeBreaks(breaks ?? this.breaks),
    );
  }

  static List<ScheduleBreak> _normalizeBreaks(Iterable<ScheduleBreak> raw) {
    final list = raw.where((ScheduleBreak b) => b.isValid).toList()
      ..sort((ScheduleBreak a, ScheduleBreak b) {
        final startCmp = a.startMinutes.compareTo(b.startMinutes);
        if (startCmp != 0) {
          return startCmp;
        }
        final endCmp = a.endMinutes.compareTo(b.endMinutes);
        if (endCmp != 0) {
          return endCmp;
        }
        return a.id.compareTo(b.id);
      });
    return List<ScheduleBreak>.unmodifiable(list);
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'defaultSlotDurationMinutes': defaultSlotDurationMinutes,
    'slotMinutesFromMidnight': slotMinutesFromMidnight,
    if (breaks.isNotEmpty)
      'breaks': breaks.map((ScheduleBreak b) => b.toMap()).toList(),
  };

  String toJson() => jsonEncode(toMap());

  /// Generates sorted slot start minutes in `[startMinutes, endMinutes]`,
  /// ensuring `slot + intervalMinutes` never overflows 24h cleanly.
  static List<int> generateSlots({
    required int startMinutes,
    required int endMinutes,
    required int intervalMinutes,
  }) {
    if (intervalMinutes <= 0 || endMinutes < startMinutes) {
      return const <int>[];
    }
    final slots = <int>[];
    for (
      var current = startMinutes;
      current <= endMinutes;
      current += intervalMinutes
    ) {
      if (current >= 0 && current < 24 * 60) {
        slots.add(current);
      }
    }
    return List<int>.unmodifiable(slots);
  }

  /// Filters [slotMinutesFromMidnight] to exclude slots that overlap any
  /// existing appointment on [day] (excluding [excludeAppointmentId]) or any
  /// configured [ScheduleBreak].
  /// When [multiWorkerEnabled] is true, only appointments/breaks affecting
  /// [workerId] block the slot so different workers keep independent breaks.
  List<int> availableSlotsForDay({
    required DateTime day,
    required List<AppointmentEntity> dayAppointments,
    int? durationMinutes,
    int? excludeAppointmentId,
    bool multiWorkerEnabled = false,
    String? workerId,
  }) {
    if (slotMinutesFromMidnight.isEmpty) {
      return const <int>[];
    }

    final slotDuration = Duration(
      minutes: (durationMinutes != null && durationMinutes > 0)
          ? durationMinutes
          : defaultSlotDurationMinutes,
    );
    final baseDay = DateTime(day.year, day.month, day.day);

    return slotMinutesFromMidnight
        .where((int slotMinutes) {
          final slotStart = baseDay.add(Duration(minutes: slotMinutes));
          final slotEnd = slotStart.add(slotDuration);
          final hasApptConflict =
              findConflictingAppointment(
                startTime: slotStart,
                endTime: slotEnd,
                dayAppointments: dayAppointments,
                excludeAppointmentId: excludeAppointmentId,
                multiWorkerEnabled: multiWorkerEnabled,
                workerId: workerId,
              ) !=
              null;
          if (hasApptConflict) {
            return false;
          }
          return findConflictingBreak(
                startTime: slotStart,
                endTime: slotEnd,
                multiWorkerEnabled: multiWorkerEnabled,
                workerId: workerId,
              ) ==
              null;
        })
        .toList(growable: false);
  }

  /// Returns all valid breaks active on [day] matching the current mode and
  /// optional [workerId] filter.
  List<ScheduleBreak> breaksForDay({
    required DateTime day,
    bool multiWorkerEnabled = false,
    String? workerId,
    Set<String>? activeWorkerIds,
  }) {
    if (breaks.isEmpty) {
      return const <ScheduleBreak>[];
    }
    if (multiWorkerEnabled &&
        workerId == AppConstants.unassignedWorkerFilterId) {
      return const <ScheduleBreak>[];
    }
    final matching = breaks.where((ScheduleBreak b) {
      if (!b.isValid || !b.appliesToDate(day)) {
        return false;
      }
      if (!multiWorkerEnabled) {
        return b.workerId == null;
      }
      if (workerId != null) {
        return b.workerId == null || b.workerId == workerId;
      }
      return b.workerId == null ||
          activeWorkerIds == null ||
          activeWorkerIds.contains(b.workerId);
    });
    return _normalizeBreaks(matching);
  }

  /// Returns the first active [ScheduleBreak] overlapping `[startTime, endTime)`.
  ScheduleBreak? findConflictingBreak({
    required DateTime startTime,
    required DateTime endTime,
    bool multiWorkerEnabled = false,
    String? workerId,
  }) {
    if (breaks.isEmpty || !endTime.isAfter(startTime)) {
      return null;
    }
    for (final b in breaks) {
      if (!b.isValid) {
        continue;
      }
      if (!multiWorkerEnabled) {
        if (b.workerId != null) {
          continue;
        }
      } else if (workerId == null) {
        if (b.workerId != null) {
          continue;
        }
      } else {
        if (b.workerId != null && b.workerId != workerId) {
          continue;
        }
      }
      if (b.overlapsRange(startTime, endTime)) {
        return b;
      }
    }
    return null;
  }

  /// Returns the first active appointment in [dayAppointments] overlapping
  /// `[startTime, endTime)`. When [multiWorkerEnabled] is true, only
  /// appointments assigned to [workerId] are checked.
  static AppointmentEntity? findConflictingAppointment({
    required DateTime startTime,
    required DateTime endTime,
    required List<AppointmentEntity> dayAppointments,
    int? excludeAppointmentId,
    bool multiWorkerEnabled = false,
    String? workerId,
  }) {
    final startLocal = startTime.toLocal();
    final endLocal = endTime.toLocal();
    if (!endLocal.isAfter(startLocal)) {
      return null;
    }

    for (final appt in dayAppointments) {
      if (excludeAppointmentId != null && appt.id == excludeAppointmentId) {
        continue;
      }
      if (appt.syncStatus == AppointmentSyncStatus.pendingDelete) {
        continue;
      }
      if (multiWorkerEnabled && appt.workerId != workerId) {
        continue;
      }
      final apptStart = appt.startTime.toLocal();
      final apptEnd = appt.endTime.toLocal();
      final overlaps =
          startLocal.isBefore(apptEnd) && endLocal.isAfter(apptStart);
      if (overlaps) {
        return appt;
      }
    }
    return null;
  }

  static String formatMinutesOfDay(int minutesFromMidnight) {
    final hour = (minutesFromMidnight ~/ 60).toString().padLeft(2, '0');
    final minute = (minutesFromMidnight % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ScheduleConfig ||
        other.defaultSlotDurationMinutes != defaultSlotDurationMinutes ||
        other.slotMinutesFromMidnight.length !=
            slotMinutesFromMidnight.length ||
        other.breaks.length != breaks.length) {
      return false;
    }
    for (var i = 0; i < slotMinutesFromMidnight.length; i++) {
      if (other.slotMinutesFromMidnight[i] != slotMinutesFromMidnight[i]) {
        return false;
      }
    }
    for (var i = 0; i < breaks.length; i++) {
      if (other.breaks[i] != breaks[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    defaultSlotDurationMinutes,
    Object.hashAll(slotMinutesFromMidnight),
    Object.hashAll(breaks),
  );
}

/// Complete domain view of user preferences stored locally and synced in Firestore.
class AppPreferencesEntity {
  const AppPreferencesEntity({
    this.clientLabelPlural = AppConstants.defaultClientLabelPlural,
    this.clientLabelSingular = AppConstants.defaultClientLabelSingular,
    this.services = const <CustomServiceItem>[],
    this.schedule = const ScheduleConfig(),
    this.nonWorkingPeriods = const <NonWorkingPeriod>[],
    this.multiWorkerEnabled = false,
    this.workers = const <WorkerProfile>[],
    required this.updatedAt,
  });

  final String clientLabelPlural;
  final String clientLabelSingular;
  final List<CustomServiceItem> services;
  final ScheduleConfig schedule;
  final List<NonWorkingPeriod> nonWorkingPeriods;
  final bool multiWorkerEnabled;
  final List<WorkerProfile> workers;
  final DateTime updatedAt;

  bool get isMultiWorkerActive => multiWorkerEnabled && workers.isNotEmpty;

  WorkerProfile? workerById(String? id) {
    if (id == null || id.trim().isEmpty) {
      return null;
    }
    final clean = id.trim();
    for (final worker in workers) {
      if (worker.id == clean) {
        return worker;
      }
    }
    return null;
  }

  NonWorkingPeriod? nonWorkingPeriodForDate(DateTime day) {
    for (final period in nonWorkingPeriods) {
      if (period.containsDate(day)) {
        return period;
      }
    }
    return null;
  }

  bool isNonWorkingDay(DateTime day) => nonWorkingPeriodForDate(day) != null;

  AppPreferencesEntity copyWith({
    String? clientLabelPlural,
    String? clientLabelSingular,
    List<CustomServiceItem>? services,
    ScheduleConfig? schedule,
    List<NonWorkingPeriod>? nonWorkingPeriods,
    bool? multiWorkerEnabled,
    List<WorkerProfile>? workers,
    DateTime? updatedAt,
  }) {
    return AppPreferencesEntity(
      clientLabelPlural: clientLabelPlural ?? this.clientLabelPlural,
      clientLabelSingular: clientLabelSingular ?? this.clientLabelSingular,
      services: services ?? this.services,
      schedule: schedule ?? this.schedule,
      nonWorkingPeriods: nonWorkingPeriods ?? this.nonWorkingPeriods,
      multiWorkerEnabled: multiWorkerEnabled ?? this.multiWorkerEnabled,
      workers: workers ?? this.workers,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
