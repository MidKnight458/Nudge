import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/firebase/firebase_bootstrap.dart';
import 'package:nudge/features/appointments/domain/entities/appointment_entity.dart';
import 'package:nudge/features/reminders/domain/reminder_template.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Appointment payload stored in `users/{uid}/appointments/{syncId}`.
class CloudAppointmentDocument {
  const CloudAppointmentDocument({
    required this.syncId,
    this.googleCalendarEventId,
    this.workerId,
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
    required this.deleted,
    this.createdAt,
    required this.lastModified,
  });

  factory CloudAppointmentDocument.fromEntity(
    AppointmentEntity entity, {
    bool deleted = false,
  }) {
    return CloudAppointmentDocument(
      syncId: entity.syncId,
      googleCalendarEventId: entity.googleCalendarEventId,
      workerId: entity.workerId,
      clientSyncId: entity.clientSyncId,
      clientName: entity.clientName,
      clientRawPhone: entity.clientRawPhone,
      clientPhoneE164: entity.clientPhoneE164,
      clientGoogleContactId: entity.clientGoogleContactId,
      title: entity.title,
      notes: entity.notes,
      startTime: entity.startTime.toUtc(),
      endTime: entity.endTime.toUtc(),
      reminderSent: entity.reminderSent,
      deleted: deleted,
      createdAt: entity.createdAt?.toUtc(),
      lastModified: entity.lastModified.toUtc(),
    );
  }

  factory CloudAppointmentDocument.fromMap(
    Map<String, dynamic> data, {
    String? documentId,
  }) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawSyncId = (data['syncId'] as String?)?.trim();
    final resolvedSyncId = (rawSyncId != null && rawSyncId.isNotEmpty)
        ? rawSyncId
        : (documentId ?? '');

    final startTime = _parseUtcDateTime(data['startTime']) ?? epoch;
    final endTime =
        _parseUtcDateTime(data['endTime']) ??
        startTime.add(const Duration(hours: 1));
    final createdAt = _parseUtcDateTime(data['createdAt']);
    final lastModified = _parseUtcDateTime(data['lastModified']) ?? epoch;

    return CloudAppointmentDocument(
      syncId: resolvedSyncId,
      googleCalendarEventId: _trimOrNull(
        data['googleCalendarEventId'] as String?,
      ),
      workerId: _trimOrNull(data['workerId'] as String?),
      clientSyncId: _trimOrNull(data['clientSyncId'] as String?),
      clientName: (data['clientName'] as String?) ?? '',
      clientRawPhone: (data['clientRawPhone'] as String?) ?? '',
      clientPhoneE164: (data['clientPhoneE164'] as String?) ?? '',
      clientGoogleContactId: _trimOrNull(
        data['clientGoogleContactId'] as String?,
      ),
      title: (data['title'] as String?) ?? '',
      notes: _trimOrNull(data['notes'] as String?),
      startTime: startTime,
      endTime: endTime,
      reminderSent: (data['reminderSent'] as bool?) ?? false,
      deleted: (data['deleted'] as bool?) ?? false,
      createdAt: createdAt,
      lastModified: lastModified,
    );
  }

  final String syncId;
  final String? googleCalendarEventId;
  final String? workerId;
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
  final bool deleted;
  final DateTime? createdAt;
  final DateTime lastModified;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'syncId': syncId,
      'googleCalendarEventId': googleCalendarEventId,
      'workerId': workerId,
      'clientSyncId': clientSyncId,
      'clientName': clientName,
      'clientRawPhone': clientRawPhone,
      'clientPhoneE164': clientPhoneE164,
      'clientGoogleContactId': clientGoogleContactId,
      'title': title,
      'notes': notes,
      'startTime': Timestamp.fromDate(startTime.toUtc()),
      'endTime': Timestamp.fromDate(endTime.toUtc()),
      'reminderSent': reminderSent,
      'deleted': deleted,
      'createdAt': createdAt == null
          ? null
          : Timestamp.fromDate(createdAt!.toUtc()),
      'lastModified': Timestamp.fromDate(lastModified.toUtc()),
    };
  }
}

/// Reminder template payload stored in `users/{uid}/templates/{templateId}`.
class CloudTemplateDocument {
  const CloudTemplateDocument({
    required this.id,
    required this.name,
    required this.body,
    this.isDefault = false,
    this.deleted = false,
    this.sortOrder = 0,
    required this.updatedAt,
  });

  factory CloudTemplateDocument.fromEntity(
    ReminderTemplateEntity entity, {
    bool deleted = false,
  }) {
    return CloudTemplateDocument(
      id: entity.id,
      name: entity.name,
      body: entity.body,
      isDefault: entity.isDefault,
      deleted: deleted,
      sortOrder: entity.sortOrder,
      updatedAt: entity.updatedAt.toUtc(),
    );
  }

  factory CloudTemplateDocument.fromMap(
    Map<String, dynamic> data, {
    String? documentId,
  }) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawId = (data['id'] as String?)?.trim();
    return CloudTemplateDocument(
      id: (rawId != null && rawId.isNotEmpty) ? rawId : (documentId ?? ''),
      name: (data['name'] as String?) ?? '',
      body: (data['body'] as String?) ?? '',
      isDefault: (data['isDefault'] as bool?) ?? false,
      deleted: (data['deleted'] as bool?) ?? false,
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
      updatedAt: _parseUtcDateTime(data['updatedAt']) ?? epoch,
    );
  }

  final String id;
  final String name;
  final String body;
  final bool isDefault;
  final bool deleted;
  final int sortOrder;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'body': body,
      'isDefault': isDefault,
      'deleted': deleted,
      'sortOrder': sortOrder,
      'updatedAt': Timestamp.fromDate(updatedAt.toUtc()),
    };
  }
}

/// Client profile payload stored in `users/{uid}/clients/{syncId}`.
class CloudClientDocument {
  const CloudClientDocument({
    required this.syncId,
    this.googleContactId,
    required this.name,
    required this.rawPhone,
    required this.phoneE164,
    this.generalNotes,
    required this.deleted,
    required this.lastModified,
  });

  factory CloudClientDocument.fromMap(
    Map<String, dynamic> data, {
    String? documentId,
  }) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawSyncId = (data['syncId'] as String?)?.trim();
    return CloudClientDocument(
      syncId: (rawSyncId != null && rawSyncId.isNotEmpty)
          ? rawSyncId
          : (documentId ?? ''),
      googleContactId: _trimOrNull(data['googleContactId'] as String?),
      name: (data['name'] as String?) ?? '',
      rawPhone: (data['rawPhone'] as String?) ?? '',
      phoneE164: (data['phoneE164'] as String?) ?? '',
      generalNotes: _trimOrNull(data['generalNotes'] as String?),
      deleted: (data['deleted'] as bool?) ?? false,
      lastModified: _parseUtcDateTime(data['lastModified']) ?? epoch,
    );
  }

  final String syncId;
  final String? googleContactId;
  final String name;
  final String rawPhone;
  final String phoneE164;
  final String? generalNotes;
  final bool deleted;
  final DateTime lastModified;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'syncId': syncId,
      'googleContactId': googleContactId,
      'name': name,
      'rawPhone': rawPhone,
      'phoneE164': phoneE164,
      'generalNotes': generalNotes,
      'deleted': deleted,
      'lastModified': Timestamp.fromDate(lastModified.toUtc()),
    };
  }
}

/// Client attachment metadata stored in `users/{uid}/client_attachments/{syncId}`.
class CloudAttachmentDocument {
  const CloudAttachmentDocument({
    required this.syncId,
    required this.clientSyncId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    this.driveFileId,
    required this.deleted,
    required this.createdAt,
    required this.lastModified,
  });

  factory CloudAttachmentDocument.fromMap(
    Map<String, dynamic> data, {
    String? documentId,
  }) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawSyncId = (data['syncId'] as String?)?.trim();
    return CloudAttachmentDocument(
      syncId: (rawSyncId != null && rawSyncId.isNotEmpty)
          ? rawSyncId
          : (documentId ?? ''),
      clientSyncId: (data['clientSyncId'] as String?)?.trim() ?? '',
      fileName: (data['fileName'] as String?) ?? '',
      mimeType: (data['mimeType'] as String?) ?? 'application/octet-stream',
      sizeBytes: (data['sizeBytes'] as num?)?.toInt() ?? 0,
      driveFileId: _trimOrNull(data['driveFileId'] as String?),
      deleted: (data['deleted'] as bool?) ?? false,
      createdAt: _parseUtcDateTime(data['createdAt']) ?? epoch,
      lastModified: _parseUtcDateTime(data['lastModified']) ?? epoch,
    );
  }

  final String syncId;
  final String clientSyncId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String? driveFileId;
  final bool deleted;
  final DateTime createdAt;
  final DateTime lastModified;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'syncId': syncId,
      'clientSyncId': clientSyncId,
      'fileName': fileName,
      'mimeType': mimeType,
      'sizeBytes': sizeBytes,
      'driveFileId': driveFileId,
      'deleted': deleted,
      'createdAt': Timestamp.fromDate(createdAt.toUtc()),
      'lastModified': Timestamp.fromDate(lastModified.toUtc()),
    };
  }
}

/// Worker/agent attachment metadata stored in `users/{uid}/worker_attachments/{syncId}`.
class CloudWorkerAttachmentDocument {
  const CloudWorkerAttachmentDocument({
    required this.syncId,
    required this.workerId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    this.driveFileId,
    required this.deleted,
    required this.createdAt,
    required this.lastModified,
  });

  factory CloudWorkerAttachmentDocument.fromMap(
    Map<String, dynamic> data, {
    String? documentId,
  }) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawSyncId = (data['syncId'] as String?)?.trim();
    return CloudWorkerAttachmentDocument(
      syncId: (rawSyncId != null && rawSyncId.isNotEmpty)
          ? rawSyncId
          : (documentId ?? ''),
      workerId: (data['workerId'] as String?)?.trim() ?? '',
      fileName: (data['fileName'] as String?) ?? '',
      mimeType: (data['mimeType'] as String?) ?? 'application/octet-stream',
      sizeBytes: (data['sizeBytes'] as num?)?.toInt() ?? 0,
      driveFileId: _trimOrNull(data['driveFileId'] as String?),
      deleted: (data['deleted'] as bool?) ?? false,
      createdAt: _parseUtcDateTime(data['createdAt']) ?? epoch,
      lastModified: _parseUtcDateTime(data['lastModified']) ?? epoch,
    );
  }

  final String syncId;
  final String workerId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String? driveFileId;
  final bool deleted;
  final DateTime createdAt;
  final DateTime lastModified;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'syncId': syncId,
      'workerId': workerId,
      'fileName': fileName,
      'mimeType': mimeType,
      'sizeBytes': sizeBytes,
      'driveFileId': driveFileId,
      'deleted': deleted,
      'createdAt': Timestamp.fromDate(createdAt.toUtc()),
      'lastModified': Timestamp.fromDate(lastModified.toUtc()),
    };
  }
}

/// User settings payload stored in `users/{uid}/settings/preferences`.
class CloudSettingsDocument {
  const CloudSettingsDocument({
    required this.clientLabelPlural,
    required this.clientLabelSingular,
    required this.services,
    required this.schedule,
    this.nonWorkingPeriods = const <NonWorkingPeriod>[],
    this.multiWorkerEnabled = false,
    this.workers = const <WorkerProfile>[],
    required this.updatedAt,
  });

  factory CloudSettingsDocument.fromEntity(AppPreferencesEntity entity) {
    return CloudSettingsDocument(
      clientLabelPlural: entity.clientLabelPlural,
      clientLabelSingular: entity.clientLabelSingular,
      services: entity.services,
      schedule: entity.schedule,
      nonWorkingPeriods: entity.nonWorkingPeriods,
      multiWorkerEnabled: entity.multiWorkerEnabled,
      workers: entity.workers,
      updatedAt: entity.updatedAt.toUtc(),
    );
  }

  factory CloudSettingsDocument.fromMap(Map<String, dynamic> data) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawServices = data['services'];
    final services = <CustomServiceItem>[];
    if (rawServices is List<dynamic>) {
      for (final item in rawServices) {
        if (item is Map<dynamic, dynamic>) {
          final parsed = CustomServiceItem.fromMap(
            Map<String, dynamic>.from(item),
          );
          if (parsed.name.isNotEmpty) {
            services.add(parsed);
          }
        }
      }
    }

    final rawSchedule = data['schedule'];
    final schedule = rawSchedule is Map<dynamic, dynamic>
        ? ScheduleConfig.fromMap(Map<String, dynamic>.from(rawSchedule))
        : const ScheduleConfig();

    final rawPeriods = data['nonWorkingPeriods'];
    final nonWorkingPeriods = <NonWorkingPeriod>[];
    if (rawPeriods is List<dynamic>) {
      for (final item in rawPeriods) {
        if (item is Map<dynamic, dynamic>) {
          final parsed = NonWorkingPeriod.fromMap(
            Map<String, dynamic>.from(item),
          );
          if (parsed.startDate.isNotEmpty && parsed.endDate.isNotEmpty) {
            nonWorkingPeriods.add(parsed);
          }
        }
      }
      nonWorkingPeriods.sort((NonWorkingPeriod a, NonWorkingPeriod b) {
        final cmp = a.startDate.compareTo(b.startDate);
        return cmp != 0 ? cmp : a.endDate.compareTo(b.endDate);
      });
    }

    final rawWorkers = data['workers'];
    final workers = <WorkerProfile>[];
    if (rawWorkers is List<dynamic>) {
      for (final item in rawWorkers) {
        if (item is Map<dynamic, dynamic>) {
          final parsed = WorkerProfile.fromMap(Map<String, dynamic>.from(item));
          if (parsed.id.isNotEmpty && parsed.name.isNotEmpty) {
            workers.add(parsed);
          }
        }
      }
    }

    final multiWorkerEnabled = (data['multiWorkerEnabled'] as bool?) ?? false;

    final plural = _trimOrNull(data['clientLabelPlural'] as String?);
    final singular = _trimOrNull(data['clientLabelSingular'] as String?);

    return CloudSettingsDocument(
      clientLabelPlural: plural ?? AppConstants.defaultClientLabelPlural,
      clientLabelSingular: singular ?? AppConstants.defaultClientLabelSingular,
      services: List<CustomServiceItem>.unmodifiable(services),
      schedule: schedule,
      nonWorkingPeriods: List<NonWorkingPeriod>.unmodifiable(nonWorkingPeriods),
      multiWorkerEnabled: multiWorkerEnabled,
      workers: List<WorkerProfile>.unmodifiable(workers),
      updatedAt: _parseUtcDateTime(data['updatedAt']) ?? epoch,
    );
  }

  final String clientLabelPlural;
  final String clientLabelSingular;
  final List<CustomServiceItem> services;
  final ScheduleConfig schedule;
  final List<NonWorkingPeriod> nonWorkingPeriods;
  final bool multiWorkerEnabled;
  final List<WorkerProfile> workers;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'clientLabelPlural': clientLabelPlural,
      'clientLabelSingular': clientLabelSingular,
      'services': services.map((CustomServiceItem e) => e.toMap()).toList(),
      'schedule': schedule.toMap(),
      'nonWorkingPeriods': nonWorkingPeriods
          .map((NonWorkingPeriod e) => e.toMap())
          .toList(),
      'multiWorkerEnabled': multiWorkerEnabled,
      'workers': workers.map((WorkerProfile e) => e.toMap()).toList(),
      'updatedAt': Timestamp.fromDate(updatedAt.toUtc()),
    };
  }
}

/// Real-time Cloud Firestore datasource scoped per authenticated user (`uid`).
abstract interface class FirestoreSyncDatasource {
  Stream<List<CloudAppointmentDocument>> watchAppointments(String userId);

  Future<List<CloudAppointmentDocument>> fetchAppointments(String userId);

  Future<void> upsertAppointment(
    String userId,
    CloudAppointmentDocument document,
  );

  Future<void> markAppointmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? googleCalendarEventId,
  });

  Stream<List<CloudTemplateDocument>> watchTemplates(String userId);

  Future<List<CloudTemplateDocument>> fetchTemplates(String userId);

  Future<void> upsertTemplate(String userId, CloudTemplateDocument document);

  Future<void> markTemplateDeleted(
    String userId, {
    required String templateId,
    required DateTime deletedAt,
  }) async {}

  Stream<List<CloudClientDocument>> watchClients(String userId);

  Future<List<CloudClientDocument>> fetchClients(String userId);

  Future<void> upsertClient(String userId, CloudClientDocument document);

  Future<void> markClientDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
  });

  Stream<List<CloudAttachmentDocument>> watchClientAttachments(String userId);

  Future<List<CloudAttachmentDocument>> fetchClientAttachments(String userId);

  Future<void> upsertClientAttachment(
    String userId,
    CloudAttachmentDocument document,
  );

  Future<void> markClientAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  });

  Stream<List<CloudWorkerAttachmentDocument>> watchWorkerAttachments(
    String userId,
  );

  Future<List<CloudWorkerAttachmentDocument>> fetchWorkerAttachments(
    String userId,
  );

  Future<void> upsertWorkerAttachment(
    String userId,
    CloudWorkerAttachmentDocument document,
  );

  Future<void> markWorkerAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  });

  Stream<CloudSettingsDocument?> watchSettings(String userId);

  Future<CloudSettingsDocument?> fetchSettings(String userId);

  Future<void> upsertSettings(String userId, CloudSettingsDocument document);
}

/// Cloud Firestore implementation of [FirestoreSyncDatasource].
class FirestoreSyncDatasourceImpl implements FirestoreSyncDatasource {
  FirestoreSyncDatasourceImpl({
    FirebaseFirestore? firestore,
    bool Function()? isFirebaseReady,
  }) : _firestoreOverride = firestore,
       _isFirebaseReady =
           isFirebaseReady ?? (() => FirebaseBootstrap.isInitialized);

  final FirebaseFirestore? _firestoreOverride;
  final bool Function() _isFirebaseReady;

  FirebaseFirestore? get _firestore {
    if (_firestoreOverride != null) {
      return _firestoreOverride;
    }
    if (!_isFirebaseReady()) {
      return null;
    }
    return FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> _appointmentsCollection(
    FirebaseFirestore firestore,
    String userId,
  ) {
    return firestore.collection('users').doc(userId).collection('appointments');
  }

  CollectionReference<Map<String, dynamic>> _templatesCollection(
    FirebaseFirestore firestore,
    String userId,
  ) {
    return firestore.collection('users').doc(userId).collection('templates');
  }

  CollectionReference<Map<String, dynamic>> _clientsCollection(
    FirebaseFirestore firestore,
    String userId,
  ) {
    return firestore.collection('users').doc(userId).collection('clients');
  }

  CollectionReference<Map<String, dynamic>> _attachmentsCollection(
    FirebaseFirestore firestore,
    String userId,
  ) {
    return firestore
        .collection('users')
        .doc(userId)
        .collection('client_attachments');
  }

  CollectionReference<Map<String, dynamic>> _workerAttachmentsCollection(
    FirebaseFirestore firestore,
    String userId,
  ) {
    return firestore
        .collection('users')
        .doc(userId)
        .collection('worker_attachments');
  }

  DocumentReference<Map<String, dynamic>> _settingsDoc(
    FirebaseFirestore firestore,
    String userId,
  ) {
    return firestore
        .collection('users')
        .doc(userId)
        .collection('settings')
        .doc('preferences');
  }

  @override
  Stream<List<CloudAppointmentDocument>> watchAppointments(String userId) {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const Stream<List<CloudAppointmentDocument>>.empty();
    }

    return _appointmentsCollection(firestore, userId).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
          .map(
            (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                CloudAppointmentDocument.fromMap(
                  doc.data(),
                  documentId: doc.id,
                ),
          )
          .where((CloudAppointmentDocument doc) => doc.syncId.isNotEmpty)
          .toList(growable: false),
    );
  }

  @override
  Future<List<CloudAppointmentDocument>> fetchAppointments(
    String userId,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const <CloudAppointmentDocument>[];
    }

    final snapshot = await _appointmentsCollection(firestore, userId).get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              CloudAppointmentDocument.fromMap(doc.data(), documentId: doc.id),
        )
        .where((CloudAppointmentDocument doc) => doc.syncId.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> upsertAppointment(
    String userId,
    CloudAppointmentDocument document,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _appointmentsCollection(
      firestore,
      userId,
    ).doc(document.syncId).set(document.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> markAppointmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? googleCalendarEventId,
  }) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _appointmentsCollection(firestore, userId).doc(syncId).set(
      <String, dynamic>{
        'syncId': syncId,
        'deleted': true,
        'lastModified': Timestamp.fromDate(deletedAt.toUtc()),
        if (googleCalendarEventId != null)
          'googleCalendarEventId': googleCalendarEventId,
      },
      SetOptions(merge: true),
    );
  }

  @override
  Stream<List<CloudTemplateDocument>> watchTemplates(String userId) {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const Stream<List<CloudTemplateDocument>>.empty();
    }

    return _templatesCollection(firestore, userId).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
          .map(
            (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                CloudTemplateDocument.fromMap(doc.data(), documentId: doc.id),
          )
          .where((CloudTemplateDocument doc) => doc.id.isNotEmpty)
          .toList(growable: false),
    );
  }

  @override
  Future<List<CloudTemplateDocument>> fetchTemplates(String userId) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const <CloudTemplateDocument>[];
    }

    final snapshot = await _templatesCollection(firestore, userId).get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              CloudTemplateDocument.fromMap(doc.data(), documentId: doc.id),
        )
        .where((CloudTemplateDocument doc) => doc.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> upsertTemplate(
    String userId,
    CloudTemplateDocument document,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _templatesCollection(
      firestore,
      userId,
    ).doc(document.id).set(document.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> markTemplateDeleted(
    String userId, {
    required String templateId,
    required DateTime deletedAt,
  }) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _templatesCollection(firestore, userId).doc(templateId).set(
      <String, dynamic>{
        'id': templateId,
        'deleted': true,
        'isDefault': false,
        'updatedAt': Timestamp.fromDate(deletedAt.toUtc()),
      },
      SetOptions(merge: true),
    );
  }

  @override
  Stream<List<CloudClientDocument>> watchClients(String userId) {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const Stream<List<CloudClientDocument>>.empty();
    }

    return _clientsCollection(firestore, userId).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
          .map(
            (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                CloudClientDocument.fromMap(doc.data(), documentId: doc.id),
          )
          .where((CloudClientDocument doc) => doc.syncId.isNotEmpty)
          .toList(growable: false),
    );
  }

  @override
  Future<List<CloudClientDocument>> fetchClients(String userId) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const <CloudClientDocument>[];
    }

    final snapshot = await _clientsCollection(firestore, userId).get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              CloudClientDocument.fromMap(doc.data(), documentId: doc.id),
        )
        .where((CloudClientDocument doc) => doc.syncId.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> upsertClient(String userId, CloudClientDocument document) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _clientsCollection(
      firestore,
      userId,
    ).doc(document.syncId).set(document.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> markClientDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
  }) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _clientsCollection(firestore, userId).doc(syncId).set(
      <String, dynamic>{
        'syncId': syncId,
        'deleted': true,
        'lastModified': Timestamp.fromDate(deletedAt.toUtc()),
      },
      SetOptions(merge: true),
    );
  }

  @override
  Stream<List<CloudAttachmentDocument>> watchClientAttachments(String userId) {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const Stream<List<CloudAttachmentDocument>>.empty();
    }

    return _attachmentsCollection(firestore, userId).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
          .map(
            (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                CloudAttachmentDocument.fromMap(doc.data(), documentId: doc.id),
          )
          .where((CloudAttachmentDocument doc) => doc.syncId.isNotEmpty)
          .toList(growable: false),
    );
  }

  @override
  Future<List<CloudAttachmentDocument>> fetchClientAttachments(
    String userId,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const <CloudAttachmentDocument>[];
    }

    final snapshot = await _attachmentsCollection(firestore, userId).get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              CloudAttachmentDocument.fromMap(doc.data(), documentId: doc.id),
        )
        .where((CloudAttachmentDocument doc) => doc.syncId.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> upsertClientAttachment(
    String userId,
    CloudAttachmentDocument document,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _attachmentsCollection(
      firestore,
      userId,
    ).doc(document.syncId).set(document.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> markClientAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  }) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _attachmentsCollection(firestore, userId).doc(syncId).set(
      <String, dynamic>{
        'syncId': syncId,
        'deleted': true,
        'lastModified': Timestamp.fromDate(deletedAt.toUtc()),
        if (driveFileId != null && driveFileId.isNotEmpty)
          'driveFileId': driveFileId,
      },
      SetOptions(merge: true),
    );
  }

  @override
  Stream<List<CloudWorkerAttachmentDocument>> watchWorkerAttachments(
    String userId,
  ) {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const Stream<List<CloudWorkerAttachmentDocument>>.empty();
    }

    return _workerAttachmentsCollection(firestore, userId).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
          .map(
            (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                CloudWorkerAttachmentDocument.fromMap(
                  doc.data(),
                  documentId: doc.id,
                ),
          )
          .where((CloudWorkerAttachmentDocument doc) => doc.syncId.isNotEmpty)
          .toList(growable: false),
    );
  }

  @override
  Future<List<CloudWorkerAttachmentDocument>> fetchWorkerAttachments(
    String userId,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const <CloudWorkerAttachmentDocument>[];
    }

    final snapshot = await _workerAttachmentsCollection(
      firestore,
      userId,
    ).get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              CloudWorkerAttachmentDocument.fromMap(
                doc.data(),
                documentId: doc.id,
              ),
        )
        .where((CloudWorkerAttachmentDocument doc) => doc.syncId.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> upsertWorkerAttachment(
    String userId,
    CloudWorkerAttachmentDocument document,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _workerAttachmentsCollection(
      firestore,
      userId,
    ).doc(document.syncId).set(document.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> markWorkerAttachmentDeleted(
    String userId, {
    required String syncId,
    required DateTime deletedAt,
    String? driveFileId,
  }) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _workerAttachmentsCollection(firestore, userId).doc(syncId).set(
      <String, dynamic>{
        'syncId': syncId,
        'deleted': true,
        'lastModified': Timestamp.fromDate(deletedAt.toUtc()),
        if (driveFileId != null && driveFileId.isNotEmpty)
          'driveFileId': driveFileId,
      },
      SetOptions(merge: true),
    );
  }

  @override
  Stream<CloudSettingsDocument?> watchSettings(String userId) {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return const Stream<CloudSettingsDocument?>.empty();
    }

    return _settingsDoc(firestore, userId).snapshots().map((
      DocumentSnapshot<Map<String, dynamic>> snapshot,
    ) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        return null;
      }
      return CloudSettingsDocument.fromMap(data);
    });
  }

  @override
  Future<CloudSettingsDocument?> fetchSettings(String userId) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return null;
    }

    final snapshot = await _settingsDoc(firestore, userId).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      return null;
    }
    return CloudSettingsDocument.fromMap(data);
  }

  @override
  Future<void> upsertSettings(
    String userId,
    CloudSettingsDocument document,
  ) async {
    final firestore = _firestore;
    if (firestore == null || userId.isEmpty) {
      return;
    }

    await _settingsDoc(
      firestore,
      userId,
    ).set(document.toMap(), SetOptions(merge: true));
  }
}

DateTime? _parseUtcDateTime(dynamic raw) {
  if (raw is Timestamp) {
    return raw.toDate().toUtc();
  }
  if (raw is DateTime) {
    return raw.toUtc();
  }
  if (raw is int) {
    return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
  }
  if (raw is String) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}

String? _trimOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

final firestoreSyncDatasourceProvider = Provider<FirestoreSyncDatasource>((
  Ref ref,
) {
  return FirestoreSyncDatasourceImpl();
});
