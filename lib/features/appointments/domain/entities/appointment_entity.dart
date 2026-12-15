import 'dart:math';

import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';

/// Generates a globally unique, Firestore-safe appointment sync identifier.
String generateAppointmentSyncId([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    if (i == 4 || i == 6 || i == 8 || i == 10) {
      buffer.write('-');
    }
    buffer.write(bytes[i].toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// Synchronization state for an appointment stored in SQLite.
enum AppointmentSyncStatus {
  synced(AppConstants.syncStatusSynced),
  pendingCreate(AppConstants.syncStatusPendingCreate),
  pendingUpdate(AppConstants.syncStatusPendingUpdate),
  pendingDelete(AppConstants.syncStatusPendingDelete);

  const AppointmentSyncStatus(this.dbValue);

  final String dbValue;

  bool get isPending => this != AppointmentSyncStatus.synced;

  static AppointmentSyncStatus fromDbValue(String value) {
    for (final status in AppointmentSyncStatus.values) {
      if (status.dbValue == value) {
        return status;
      }
    }
    return AppointmentSyncStatus.synced;
  }
}

/// Complete domain view of an appointment joined with its client.
class AppointmentEntity {
  const AppointmentEntity({
    required this.id,
    required this.syncId,
    this.googleCalendarEventId,
    this.workerId,
    required this.clientId,
    this.clientSyncId,
    required this.clientName,
    required this.clientRawPhone,
    required this.clientPhoneE164,
    this.clientGoogleContactId,
    required this.title,
    this.notes,
    required this.startTime,
    required this.endTime,
    required this.reminderSent,
    required this.syncStatus,
    this.createdAt,
    required this.lastModified,
  });

  final int id;
  final String syncId;
  final String? googleCalendarEventId;
  final String? workerId;
  final int clientId;
  final String? clientSyncId;
  final String clientName;
  final String clientRawPhone;
  final String clientPhoneE164;
  final String? clientGoogleContactId;
  final String title;
  final String? notes;
  final DateTime startTime;
  final DateTime endTime;
  final bool reminderSent;
  final AppointmentSyncStatus syncStatus;
  final DateTime? createdAt;
  final DateTime lastModified;

  bool get hasValidWhatsAppPhone => clientPhoneE164.isNotEmpty;

  /// Timestamp when this appointment was originally booked, falling back to
  /// [lastModified] for legacy records created before schema v8.
  DateTime get bookedAt => createdAt ?? lastModified;

  AppointmentEntity copyWith({
    int? id,
    String? syncId,
    String? googleCalendarEventId,
    bool clearGoogleCalendarEventId = false,
    String? workerId,
    bool clearWorkerId = false,
    int? clientId,
    String? clientSyncId,
    String? clientName,
    String? clientRawPhone,
    String? clientPhoneE164,
    String? clientGoogleContactId,
    String? title,
    String? notes,
    bool clearNotes = false,
    DateTime? startTime,
    DateTime? endTime,
    bool? reminderSent,
    AppointmentSyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? lastModified,
  }) {
    return AppointmentEntity(
      id: id ?? this.id,
      syncId: syncId ?? this.syncId,
      googleCalendarEventId: clearGoogleCalendarEventId
          ? null
          : (googleCalendarEventId ?? this.googleCalendarEventId),
      workerId: clearWorkerId ? null : (workerId ?? this.workerId),
      clientId: clientId ?? this.clientId,
      clientSyncId: clientSyncId ?? this.clientSyncId,
      clientName: clientName ?? this.clientName,
      clientRawPhone: clientRawPhone ?? this.clientRawPhone,
      clientPhoneE164: clientPhoneE164 ?? this.clientPhoneE164,
      clientGoogleContactId:
          clientGoogleContactId ?? this.clientGoogleContactId,
      title: title ?? this.title,
      notes: clearNotes ? null : (notes ?? this.notes),
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      reminderSent: reminderSent ?? this.reminderSent,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
    );
  }
}

/// Decoded structured metadata extracted from a Google Calendar event.
class DecodedCalendarMetadata {
  const DecodedCalendarMetadata({
    required this.title,
    required this.clientName,
    required this.clientPhoneE164,
    this.notes,
    this.workerName,
    this.workerId,
  });

  final String title;
  final String clientName;
  final String clientPhoneE164;
  final String? notes;
  final String? workerName;
  final String? workerId;
}

/// Encodes and decodes discrete `[Nudge]` client metadata inside Google Calendar
/// event descriptions so appointments can be reconstructed losslessly.
abstract final class CalendarEventMetadataCodec {
  static const String _summarySeparator = ' — ';
  static const String _serviceKey = 'servicio:';
  static const String _workerKey = 'agente:';
  static const String _workerIdKey = 'agente_id:';

  /// Builds the event summary shown in Google Calendar.
  static String buildEventSummary({
    required String title,
    required String clientName,
    String? workerName,
  }) {
    final cleanTitle = title.trim();
    final cleanClient = clientName.trim();
    final baseSummary = cleanClient.isEmpty
        ? cleanTitle
        : '$cleanTitle$_summarySeparator$cleanClient';
    final cleanWorker = workerName?.trim() ?? '';
    if (cleanWorker.isEmpty) {
      return baseSummary;
    }
    return '[$cleanWorker] $baseSummary';
  }

  /// Serializes user notes and discrete `[Nudge]` client metadata.
  static String encodeDescription({
    required String clientName,
    required String clientPhoneE164,
    required String title,
    String? notes,
    String? workerName,
    String? workerId,
  }) {
    final cleanNotes = stripMetadata(notes);
    final lines = <String>[
      AppConstants.metadataHeader,
      '${AppConstants.metadataClientKey} ${clientName.trim()}',
      '${AppConstants.metadataPhoneKey} ${clientPhoneE164.trim()}',
      '$_serviceKey ${title.trim()}',
    ];
    final cleanWorkerName = workerName?.trim() ?? '';
    if (cleanWorkerName.isNotEmpty) {
      lines.add('$_workerKey $cleanWorkerName');
    }
    final cleanWorkerId = workerId?.trim() ?? '';
    if (cleanWorkerId.isNotEmpty) {
      lines.add('$_workerIdKey $cleanWorkerId');
    }
    final metadataLines = lines.join('\n');

    if (cleanNotes == null || cleanNotes.isEmpty) {
      return metadataLines;
    }
    return '$cleanNotes\n\n$metadataLines';
  }

  /// Strips any embedded `[Nudge]` block from [description].
  static String? stripMetadata(String? description) {
    if (description == null) {
      return null;
    }
    final markerIndex = description.indexOf(AppConstants.metadataHeader);
    if (markerIndex == -1) {
      final trimmed = description.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final beforeMarker = description.substring(0, markerIndex).trim();
    return beforeMarker.isEmpty ? null : beforeMarker;
  }

  /// Reconstructs appointment title, client info, and clean notes from a
  /// Google Calendar event `summary` and `description`.
  static DecodedCalendarMetadata decodeEvent({
    required String? summary,
    required String? description,
  }) {
    final rawSummary = (summary ?? '').trim();
    final cleanNotes = stripMetadata(description);

    String? parsedClient;
    String? parsedPhone;
    String? parsedService;
    String? parsedWorkerName;
    String? parsedWorkerId;

    if (description != null) {
      final markerIndex = description.indexOf(AppConstants.metadataHeader);
      if (markerIndex != -1) {
        final block = description.substring(markerIndex);
        for (final rawLine in block.split('\n')) {
          final line = rawLine.trim();
          if (line.startsWith(AppConstants.metadataClientKey)) {
            parsedClient = line
                .substring(AppConstants.metadataClientKey.length)
                .trim();
          } else if (line.startsWith(AppConstants.metadataPhoneKey)) {
            final candidate = line
                .substring(AppConstants.metadataPhoneKey.length)
                .trim();
            parsedPhone =
                PhoneSanitizer.sanitizeToE164Digits(candidate) ??
                candidate.replaceAll(RegExp(r'[^0-9]'), '');
          } else if (line.startsWith(_serviceKey)) {
            parsedService = line.substring(_serviceKey.length).trim();
          } else if (line.startsWith(_workerIdKey)) {
            final idVal = line.substring(_workerIdKey.length).trim();
            if (idVal.isNotEmpty) {
              parsedWorkerId = idVal;
            }
          } else if (line.startsWith(_workerKey)) {
            final nameVal = line.substring(_workerKey.length).trim();
            if (nameVal.isNotEmpty) {
              parsedWorkerName = nameVal;
            }
          }
        }
      }
    }

    final resolvedClient = (parsedClient != null && parsedClient.isNotEmpty)
        ? parsedClient
        : 'Google Calendar';

    var summaryWithoutWorker = rawSummary;
    if (parsedWorkerName != null && parsedWorkerName.isNotEmpty) {
      final prefix = '[$parsedWorkerName] ';
      if (summaryWithoutWorker.startsWith(prefix)) {
        summaryWithoutWorker = summaryWithoutWorker
            .substring(prefix.length)
            .trim();
      }
    }

    String resolvedTitle;
    if (parsedService != null && parsedService.isNotEmpty) {
      resolvedTitle = parsedService;
    } else if (summaryWithoutWorker.isNotEmpty) {
      final suffix = '$_summarySeparator$resolvedClient';
      if (parsedClient != null && summaryWithoutWorker.endsWith(suffix)) {
        resolvedTitle = summaryWithoutWorker
            .substring(0, summaryWithoutWorker.length - suffix.length)
            .trim();
      } else {
        resolvedTitle = summaryWithoutWorker;
      }
    } else {
      resolvedTitle = 'Cita';
    }

    return DecodedCalendarMetadata(
      title: resolvedTitle,
      clientName: resolvedClient,
      clientPhoneE164: parsedPhone ?? '',
      notes: cleanNotes,
      workerName: parsedWorkerName,
      workerId: parsedWorkerId,
    );
  }
}
