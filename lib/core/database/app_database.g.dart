// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ClientsTable extends Clients with TableInfo<$ClientsTable, Client> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ClientsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  @override
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _googleContactIdMeta = const VerificationMeta(
    'googleContactId',
  );
  @override
  late final GeneratedColumn<String> googleContactId = GeneratedColumn<String>(
    'google_contact_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rawPhoneMeta = const VerificationMeta(
    'rawPhone',
  );
  @override
  late final GeneratedColumn<String> rawPhone = GeneratedColumn<String>(
    'raw_phone',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phoneE164Meta = const VerificationMeta(
    'phoneE164',
  );
  @override
  late final GeneratedColumn<String> phoneE164 = GeneratedColumn<String>(
    'phone_e164',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _generalNotesMeta = const VerificationMeta(
    'generalNotes',
  );
  @override
  late final GeneratedColumn<String> generalNotes = GeneratedColumn<String>(
    'general_notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(AppConstants.syncStatusSynced),
  );
  static const VerificationMeta _lastModifiedMeta = const VerificationMeta(
    'lastModified',
  );
  @override
  late final GeneratedColumn<DateTime> lastModified = GeneratedColumn<DateTime>(
    'last_modified',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncId,
    googleContactId,
    name,
    rawPhone,
    phoneE164,
    generalNotes,
    syncStatus,
    lastModified,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'clients';
  @override
  VerificationContext validateIntegrity(
    Insertable<Client> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sync_id')) {
      context.handle(
        _syncIdMeta,
        syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta),
      );
    } else if (isInserting) {
      context.missing(_syncIdMeta);
    }
    if (data.containsKey('google_contact_id')) {
      context.handle(
        _googleContactIdMeta,
        googleContactId.isAcceptableOrUnknown(
          data['google_contact_id']!,
          _googleContactIdMeta,
        ),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('raw_phone')) {
      context.handle(
        _rawPhoneMeta,
        rawPhone.isAcceptableOrUnknown(data['raw_phone']!, _rawPhoneMeta),
      );
    } else if (isInserting) {
      context.missing(_rawPhoneMeta);
    }
    if (data.containsKey('phone_e164')) {
      context.handle(
        _phoneE164Meta,
        phoneE164.isAcceptableOrUnknown(data['phone_e164']!, _phoneE164Meta),
      );
    } else if (isInserting) {
      context.missing(_phoneE164Meta);
    }
    if (data.containsKey('general_notes')) {
      context.handle(
        _generalNotesMeta,
        generalNotes.isAcceptableOrUnknown(
          data['general_notes']!,
          _generalNotesMeta,
        ),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('last_modified')) {
      context.handle(
        _lastModifiedMeta,
        lastModified.isAcceptableOrUnknown(
          data['last_modified']!,
          _lastModifiedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastModifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Client map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Client(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      syncId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_id'],
      )!,
      googleContactId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}google_contact_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      rawPhone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_phone'],
      )!,
      phoneE164: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone_e164'],
      )!,
      generalNotes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}general_notes'],
      ),
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      lastModified: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_modified'],
      )!,
    );
  }

  @override
  $ClientsTable createAlias(String alias) {
    return $ClientsTable(attachedDatabase, alias);
  }
}

class Client extends DataClass implements Insertable<Client> {
  final int id;
  final String syncId;
  final String? googleContactId;
  final String name;
  final String rawPhone;
  final String phoneE164;
  final String? generalNotes;
  final String syncStatus;
  final DateTime lastModified;
  const Client({
    required this.id,
    required this.syncId,
    this.googleContactId,
    required this.name,
    required this.rawPhone,
    required this.phoneE164,
    this.generalNotes,
    required this.syncStatus,
    required this.lastModified,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['sync_id'] = Variable<String>(syncId);
    if (!nullToAbsent || googleContactId != null) {
      map['google_contact_id'] = Variable<String>(googleContactId);
    }
    map['name'] = Variable<String>(name);
    map['raw_phone'] = Variable<String>(rawPhone);
    map['phone_e164'] = Variable<String>(phoneE164);
    if (!nullToAbsent || generalNotes != null) {
      map['general_notes'] = Variable<String>(generalNotes);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['last_modified'] = Variable<DateTime>(lastModified);
    return map;
  }

  ClientsCompanion toCompanion(bool nullToAbsent) {
    return ClientsCompanion(
      id: Value(id),
      syncId: Value(syncId),
      googleContactId: googleContactId == null && nullToAbsent
          ? const Value.absent()
          : Value(googleContactId),
      name: Value(name),
      rawPhone: Value(rawPhone),
      phoneE164: Value(phoneE164),
      generalNotes: generalNotes == null && nullToAbsent
          ? const Value.absent()
          : Value(generalNotes),
      syncStatus: Value(syncStatus),
      lastModified: Value(lastModified),
    );
  }

  factory Client.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Client(
      id: serializer.fromJson<int>(json['id']),
      syncId: serializer.fromJson<String>(json['syncId']),
      googleContactId: serializer.fromJson<String?>(json['googleContactId']),
      name: serializer.fromJson<String>(json['name']),
      rawPhone: serializer.fromJson<String>(json['rawPhone']),
      phoneE164: serializer.fromJson<String>(json['phoneE164']),
      generalNotes: serializer.fromJson<String?>(json['generalNotes']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      lastModified: serializer.fromJson<DateTime>(json['lastModified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'syncId': serializer.toJson<String>(syncId),
      'googleContactId': serializer.toJson<String?>(googleContactId),
      'name': serializer.toJson<String>(name),
      'rawPhone': serializer.toJson<String>(rawPhone),
      'phoneE164': serializer.toJson<String>(phoneE164),
      'generalNotes': serializer.toJson<String?>(generalNotes),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'lastModified': serializer.toJson<DateTime>(lastModified),
    };
  }

  Client copyWith({
    int? id,
    String? syncId,
    Value<String?> googleContactId = const Value.absent(),
    String? name,
    String? rawPhone,
    String? phoneE164,
    Value<String?> generalNotes = const Value.absent(),
    String? syncStatus,
    DateTime? lastModified,
  }) => Client(
    id: id ?? this.id,
    syncId: syncId ?? this.syncId,
    googleContactId: googleContactId.present
        ? googleContactId.value
        : this.googleContactId,
    name: name ?? this.name,
    rawPhone: rawPhone ?? this.rawPhone,
    phoneE164: phoneE164 ?? this.phoneE164,
    generalNotes: generalNotes.present ? generalNotes.value : this.generalNotes,
    syncStatus: syncStatus ?? this.syncStatus,
    lastModified: lastModified ?? this.lastModified,
  );
  Client copyWithCompanion(ClientsCompanion data) {
    return Client(
      id: data.id.present ? data.id.value : this.id,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
      googleContactId: data.googleContactId.present
          ? data.googleContactId.value
          : this.googleContactId,
      name: data.name.present ? data.name.value : this.name,
      rawPhone: data.rawPhone.present ? data.rawPhone.value : this.rawPhone,
      phoneE164: data.phoneE164.present ? data.phoneE164.value : this.phoneE164,
      generalNotes: data.generalNotes.present
          ? data.generalNotes.value
          : this.generalNotes,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      lastModified: data.lastModified.present
          ? data.lastModified.value
          : this.lastModified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Client(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('googleContactId: $googleContactId, ')
          ..write('name: $name, ')
          ..write('rawPhone: $rawPhone, ')
          ..write('phoneE164: $phoneE164, ')
          ..write('generalNotes: $generalNotes, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncId,
    googleContactId,
    name,
    rawPhone,
    phoneE164,
    generalNotes,
    syncStatus,
    lastModified,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Client &&
          other.id == this.id &&
          other.syncId == this.syncId &&
          other.googleContactId == this.googleContactId &&
          other.name == this.name &&
          other.rawPhone == this.rawPhone &&
          other.phoneE164 == this.phoneE164 &&
          other.generalNotes == this.generalNotes &&
          other.syncStatus == this.syncStatus &&
          other.lastModified == this.lastModified);
}

class ClientsCompanion extends UpdateCompanion<Client> {
  final Value<int> id;
  final Value<String> syncId;
  final Value<String?> googleContactId;
  final Value<String> name;
  final Value<String> rawPhone;
  final Value<String> phoneE164;
  final Value<String?> generalNotes;
  final Value<String> syncStatus;
  final Value<DateTime> lastModified;
  const ClientsCompanion({
    this.id = const Value.absent(),
    this.syncId = const Value.absent(),
    this.googleContactId = const Value.absent(),
    this.name = const Value.absent(),
    this.rawPhone = const Value.absent(),
    this.phoneE164 = const Value.absent(),
    this.generalNotes = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.lastModified = const Value.absent(),
  });
  ClientsCompanion.insert({
    this.id = const Value.absent(),
    required String syncId,
    this.googleContactId = const Value.absent(),
    required String name,
    required String rawPhone,
    required String phoneE164,
    this.generalNotes = const Value.absent(),
    this.syncStatus = const Value.absent(),
    required DateTime lastModified,
  }) : syncId = Value(syncId),
       name = Value(name),
       rawPhone = Value(rawPhone),
       phoneE164 = Value(phoneE164),
       lastModified = Value(lastModified);
  static Insertable<Client> custom({
    Expression<int>? id,
    Expression<String>? syncId,
    Expression<String>? googleContactId,
    Expression<String>? name,
    Expression<String>? rawPhone,
    Expression<String>? phoneE164,
    Expression<String>? generalNotes,
    Expression<String>? syncStatus,
    Expression<DateTime>? lastModified,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncId != null) 'sync_id': syncId,
      if (googleContactId != null) 'google_contact_id': googleContactId,
      if (name != null) 'name': name,
      if (rawPhone != null) 'raw_phone': rawPhone,
      if (phoneE164 != null) 'phone_e164': phoneE164,
      if (generalNotes != null) 'general_notes': generalNotes,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (lastModified != null) 'last_modified': lastModified,
    });
  }

  ClientsCompanion copyWith({
    Value<int>? id,
    Value<String>? syncId,
    Value<String?>? googleContactId,
    Value<String>? name,
    Value<String>? rawPhone,
    Value<String>? phoneE164,
    Value<String?>? generalNotes,
    Value<String>? syncStatus,
    Value<DateTime>? lastModified,
  }) {
    return ClientsCompanion(
      id: id ?? this.id,
      syncId: syncId ?? this.syncId,
      googleContactId: googleContactId ?? this.googleContactId,
      name: name ?? this.name,
      rawPhone: rawPhone ?? this.rawPhone,
      phoneE164: phoneE164 ?? this.phoneE164,
      generalNotes: generalNotes ?? this.generalNotes,
      syncStatus: syncStatus ?? this.syncStatus,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    if (googleContactId.present) {
      map['google_contact_id'] = Variable<String>(googleContactId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (rawPhone.present) {
      map['raw_phone'] = Variable<String>(rawPhone.value);
    }
    if (phoneE164.present) {
      map['phone_e164'] = Variable<String>(phoneE164.value);
    }
    if (generalNotes.present) {
      map['general_notes'] = Variable<String>(generalNotes.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (lastModified.present) {
      map['last_modified'] = Variable<DateTime>(lastModified.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ClientsCompanion(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('googleContactId: $googleContactId, ')
          ..write('name: $name, ')
          ..write('rawPhone: $rawPhone, ')
          ..write('phoneE164: $phoneE164, ')
          ..write('generalNotes: $generalNotes, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }
}

class $AppointmentsTable extends Appointments
    with TableInfo<$AppointmentsTable, Appointment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppointmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  @override
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _googleCalendarEventIdMeta =
      const VerificationMeta('googleCalendarEventId');
  @override
  late final GeneratedColumn<String> googleCalendarEventId =
      GeneratedColumn<String>(
        'google_calendar_event_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
      );
  static const VerificationMeta _workerIdMeta = const VerificationMeta(
    'workerId',
  );
  @override
  late final GeneratedColumn<String> workerId = GeneratedColumn<String>(
    'worker_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<int> clientId = GeneratedColumn<int>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES clients (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<DateTime> startTime = GeneratedColumn<DateTime>(
    'start_time',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<DateTime> endTime = GeneratedColumn<DateTime>(
    'end_time',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reminderSentMeta = const VerificationMeta(
    'reminderSent',
  );
  @override
  late final GeneratedColumn<bool> reminderSent = GeneratedColumn<bool>(
    'reminder_sent',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reminder_sent" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(AppConstants.syncStatusSynced),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastModifiedMeta = const VerificationMeta(
    'lastModified',
  );
  @override
  late final GeneratedColumn<DateTime> lastModified = GeneratedColumn<DateTime>(
    'last_modified',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncId,
    googleCalendarEventId,
    workerId,
    clientId,
    title,
    notes,
    startTime,
    endTime,
    reminderSent,
    syncStatus,
    createdAt,
    lastModified,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'appointments';
  @override
  VerificationContext validateIntegrity(
    Insertable<Appointment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sync_id')) {
      context.handle(
        _syncIdMeta,
        syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta),
      );
    } else if (isInserting) {
      context.missing(_syncIdMeta);
    }
    if (data.containsKey('google_calendar_event_id')) {
      context.handle(
        _googleCalendarEventIdMeta,
        googleCalendarEventId.isAcceptableOrUnknown(
          data['google_calendar_event_id']!,
          _googleCalendarEventIdMeta,
        ),
      );
    }
    if (data.containsKey('worker_id')) {
      context.handle(
        _workerIdMeta,
        workerId.isAcceptableOrUnknown(data['worker_id']!, _workerIdMeta),
      );
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(
        _endTimeMeta,
        endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('reminder_sent')) {
      context.handle(
        _reminderSentMeta,
        reminderSent.isAcceptableOrUnknown(
          data['reminder_sent']!,
          _reminderSentMeta,
        ),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('last_modified')) {
      context.handle(
        _lastModifiedMeta,
        lastModified.isAcceptableOrUnknown(
          data['last_modified']!,
          _lastModifiedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastModifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Appointment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Appointment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      syncId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_id'],
      )!,
      googleCalendarEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}google_calendar_event_id'],
      ),
      workerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}worker_id'],
      ),
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}client_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}start_time'],
      )!,
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}end_time'],
      )!,
      reminderSent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reminder_sent'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      ),
      lastModified: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_modified'],
      )!,
    );
  }

  @override
  $AppointmentsTable createAlias(String alias) {
    return $AppointmentsTable(attachedDatabase, alias);
  }
}

class Appointment extends DataClass implements Insertable<Appointment> {
  final int id;
  final String syncId;
  final String? googleCalendarEventId;
  final String? workerId;
  final int clientId;
  final String title;
  final String? notes;
  final DateTime startTime;
  final DateTime endTime;
  final bool reminderSent;
  final String syncStatus;
  final DateTime? createdAt;
  final DateTime lastModified;
  const Appointment({
    required this.id,
    required this.syncId,
    this.googleCalendarEventId,
    this.workerId,
    required this.clientId,
    required this.title,
    this.notes,
    required this.startTime,
    required this.endTime,
    required this.reminderSent,
    required this.syncStatus,
    this.createdAt,
    required this.lastModified,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['sync_id'] = Variable<String>(syncId);
    if (!nullToAbsent || googleCalendarEventId != null) {
      map['google_calendar_event_id'] = Variable<String>(googleCalendarEventId);
    }
    if (!nullToAbsent || workerId != null) {
      map['worker_id'] = Variable<String>(workerId);
    }
    map['client_id'] = Variable<int>(clientId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['start_time'] = Variable<DateTime>(startTime);
    map['end_time'] = Variable<DateTime>(endTime);
    map['reminder_sent'] = Variable<bool>(reminderSent);
    map['sync_status'] = Variable<String>(syncStatus);
    if (!nullToAbsent || createdAt != null) {
      map['created_at'] = Variable<DateTime>(createdAt);
    }
    map['last_modified'] = Variable<DateTime>(lastModified);
    return map;
  }

  AppointmentsCompanion toCompanion(bool nullToAbsent) {
    return AppointmentsCompanion(
      id: Value(id),
      syncId: Value(syncId),
      googleCalendarEventId: googleCalendarEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(googleCalendarEventId),
      workerId: workerId == null && nullToAbsent
          ? const Value.absent()
          : Value(workerId),
      clientId: Value(clientId),
      title: Value(title),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      startTime: Value(startTime),
      endTime: Value(endTime),
      reminderSent: Value(reminderSent),
      syncStatus: Value(syncStatus),
      createdAt: createdAt == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAt),
      lastModified: Value(lastModified),
    );
  }

  factory Appointment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Appointment(
      id: serializer.fromJson<int>(json['id']),
      syncId: serializer.fromJson<String>(json['syncId']),
      googleCalendarEventId: serializer.fromJson<String?>(
        json['googleCalendarEventId'],
      ),
      workerId: serializer.fromJson<String?>(json['workerId']),
      clientId: serializer.fromJson<int>(json['clientId']),
      title: serializer.fromJson<String>(json['title']),
      notes: serializer.fromJson<String?>(json['notes']),
      startTime: serializer.fromJson<DateTime>(json['startTime']),
      endTime: serializer.fromJson<DateTime>(json['endTime']),
      reminderSent: serializer.fromJson<bool>(json['reminderSent']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime?>(json['createdAt']),
      lastModified: serializer.fromJson<DateTime>(json['lastModified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'syncId': serializer.toJson<String>(syncId),
      'googleCalendarEventId': serializer.toJson<String?>(
        googleCalendarEventId,
      ),
      'workerId': serializer.toJson<String?>(workerId),
      'clientId': serializer.toJson<int>(clientId),
      'title': serializer.toJson<String>(title),
      'notes': serializer.toJson<String?>(notes),
      'startTime': serializer.toJson<DateTime>(startTime),
      'endTime': serializer.toJson<DateTime>(endTime),
      'reminderSent': serializer.toJson<bool>(reminderSent),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime?>(createdAt),
      'lastModified': serializer.toJson<DateTime>(lastModified),
    };
  }

  Appointment copyWith({
    int? id,
    String? syncId,
    Value<String?> googleCalendarEventId = const Value.absent(),
    Value<String?> workerId = const Value.absent(),
    int? clientId,
    String? title,
    Value<String?> notes = const Value.absent(),
    DateTime? startTime,
    DateTime? endTime,
    bool? reminderSent,
    String? syncStatus,
    Value<DateTime?> createdAt = const Value.absent(),
    DateTime? lastModified,
  }) => Appointment(
    id: id ?? this.id,
    syncId: syncId ?? this.syncId,
    googleCalendarEventId: googleCalendarEventId.present
        ? googleCalendarEventId.value
        : this.googleCalendarEventId,
    workerId: workerId.present ? workerId.value : this.workerId,
    clientId: clientId ?? this.clientId,
    title: title ?? this.title,
    notes: notes.present ? notes.value : this.notes,
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    reminderSent: reminderSent ?? this.reminderSent,
    syncStatus: syncStatus ?? this.syncStatus,
    createdAt: createdAt.present ? createdAt.value : this.createdAt,
    lastModified: lastModified ?? this.lastModified,
  );
  Appointment copyWithCompanion(AppointmentsCompanion data) {
    return Appointment(
      id: data.id.present ? data.id.value : this.id,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
      googleCalendarEventId: data.googleCalendarEventId.present
          ? data.googleCalendarEventId.value
          : this.googleCalendarEventId,
      workerId: data.workerId.present ? data.workerId.value : this.workerId,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      title: data.title.present ? data.title.value : this.title,
      notes: data.notes.present ? data.notes.value : this.notes,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      reminderSent: data.reminderSent.present
          ? data.reminderSent.value
          : this.reminderSent,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastModified: data.lastModified.present
          ? data.lastModified.value
          : this.lastModified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Appointment(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('googleCalendarEventId: $googleCalendarEventId, ')
          ..write('workerId: $workerId, ')
          ..write('clientId: $clientId, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('reminderSent: $reminderSent, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncId,
    googleCalendarEventId,
    workerId,
    clientId,
    title,
    notes,
    startTime,
    endTime,
    reminderSent,
    syncStatus,
    createdAt,
    lastModified,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Appointment &&
          other.id == this.id &&
          other.syncId == this.syncId &&
          other.googleCalendarEventId == this.googleCalendarEventId &&
          other.workerId == this.workerId &&
          other.clientId == this.clientId &&
          other.title == this.title &&
          other.notes == this.notes &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.reminderSent == this.reminderSent &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.lastModified == this.lastModified);
}

class AppointmentsCompanion extends UpdateCompanion<Appointment> {
  final Value<int> id;
  final Value<String> syncId;
  final Value<String?> googleCalendarEventId;
  final Value<String?> workerId;
  final Value<int> clientId;
  final Value<String> title;
  final Value<String?> notes;
  final Value<DateTime> startTime;
  final Value<DateTime> endTime;
  final Value<bool> reminderSent;
  final Value<String> syncStatus;
  final Value<DateTime?> createdAt;
  final Value<DateTime> lastModified;
  const AppointmentsCompanion({
    this.id = const Value.absent(),
    this.syncId = const Value.absent(),
    this.googleCalendarEventId = const Value.absent(),
    this.workerId = const Value.absent(),
    this.clientId = const Value.absent(),
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.reminderSent = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastModified = const Value.absent(),
  });
  AppointmentsCompanion.insert({
    this.id = const Value.absent(),
    required String syncId,
    this.googleCalendarEventId = const Value.absent(),
    this.workerId = const Value.absent(),
    required int clientId,
    required String title,
    this.notes = const Value.absent(),
    required DateTime startTime,
    required DateTime endTime,
    this.reminderSent = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    required DateTime lastModified,
  }) : syncId = Value(syncId),
       clientId = Value(clientId),
       title = Value(title),
       startTime = Value(startTime),
       endTime = Value(endTime),
       lastModified = Value(lastModified);
  static Insertable<Appointment> custom({
    Expression<int>? id,
    Expression<String>? syncId,
    Expression<String>? googleCalendarEventId,
    Expression<String>? workerId,
    Expression<int>? clientId,
    Expression<String>? title,
    Expression<String>? notes,
    Expression<DateTime>? startTime,
    Expression<DateTime>? endTime,
    Expression<bool>? reminderSent,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? lastModified,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncId != null) 'sync_id': syncId,
      if (googleCalendarEventId != null)
        'google_calendar_event_id': googleCalendarEventId,
      if (workerId != null) 'worker_id': workerId,
      if (clientId != null) 'client_id': clientId,
      if (title != null) 'title': title,
      if (notes != null) 'notes': notes,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (reminderSent != null) 'reminder_sent': reminderSent,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (lastModified != null) 'last_modified': lastModified,
    });
  }

  AppointmentsCompanion copyWith({
    Value<int>? id,
    Value<String>? syncId,
    Value<String?>? googleCalendarEventId,
    Value<String?>? workerId,
    Value<int>? clientId,
    Value<String>? title,
    Value<String?>? notes,
    Value<DateTime>? startTime,
    Value<DateTime>? endTime,
    Value<bool>? reminderSent,
    Value<String>? syncStatus,
    Value<DateTime?>? createdAt,
    Value<DateTime>? lastModified,
  }) {
    return AppointmentsCompanion(
      id: id ?? this.id,
      syncId: syncId ?? this.syncId,
      googleCalendarEventId:
          googleCalendarEventId ?? this.googleCalendarEventId,
      workerId: workerId ?? this.workerId,
      clientId: clientId ?? this.clientId,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      reminderSent: reminderSent ?? this.reminderSent,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    if (googleCalendarEventId.present) {
      map['google_calendar_event_id'] = Variable<String>(
        googleCalendarEventId.value,
      );
    }
    if (workerId.present) {
      map['worker_id'] = Variable<String>(workerId.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<int>(clientId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<DateTime>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<DateTime>(endTime.value);
    }
    if (reminderSent.present) {
      map['reminder_sent'] = Variable<bool>(reminderSent.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastModified.present) {
      map['last_modified'] = Variable<DateTime>(lastModified.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppointmentsCompanion(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('googleCalendarEventId: $googleCalendarEventId, ')
          ..write('workerId: $workerId, ')
          ..write('clientId: $clientId, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('reminderSent: $reminderSent, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }
}

class $SyncMetadataTable extends SyncMetadata
    with TableInfo<$SyncMetadataTable, SyncMetadataRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _syncTokenMeta = const VerificationMeta(
    'syncToken',
  );
  @override
  late final GeneratedColumn<String> syncToken = GeneratedColumn<String>(
    'sync_token',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSyncTimestampMeta = const VerificationMeta(
    'lastSyncTimestamp',
  );
  @override
  late final GeneratedColumn<DateTime> lastSyncTimestamp =
      GeneratedColumn<DateTime>(
        'last_sync_timestamp',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _lastAccountUidMeta = const VerificationMeta(
    'lastAccountUid',
  );
  @override
  late final GeneratedColumn<String> lastAccountUid = GeneratedColumn<String>(
    'last_account_uid',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _onboardingCompletedMeta =
      const VerificationMeta('onboardingCompleted');
  @override
  late final GeneratedColumn<bool> onboardingCompleted = GeneratedColumn<bool>(
    'onboarding_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("onboarding_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _autoDownloadUpdatesMeta =
      const VerificationMeta('autoDownloadUpdates');
  @override
  late final GeneratedColumn<bool> autoDownloadUpdates = GeneratedColumn<bool>(
    'auto_download_updates',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_download_updates" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _themeModeMeta = const VerificationMeta(
    'themeMode',
  );
  @override
  late final GeneratedColumn<String> themeMode = GeneratedColumn<String>(
    'theme_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('system'),
  );
  static const VerificationMeta _useDynamicColorMeta = const VerificationMeta(
    'useDynamicColor',
  );
  @override
  late final GeneratedColumn<bool> useDynamicColor = GeneratedColumn<bool>(
    'use_dynamic_color',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("use_dynamic_color" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _themeSeedColorMeta = const VerificationMeta(
    'themeSeedColor',
  );
  @override
  late final GeneratedColumn<int> themeSeedColor = GeneratedColumn<int>(
    'theme_seed_color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(AppConstants.fallbackSeedColorValue),
  );
  static const VerificationMeta _useAmoledBlackMeta = const VerificationMeta(
    'useAmoledBlack',
  );
  @override
  late final GeneratedColumn<bool> useAmoledBlack = GeneratedColumn<bool>(
    'use_amoled_black',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("use_amoled_black" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _biometricLockEnabledMeta =
      const VerificationMeta('biometricLockEnabled');
  @override
  late final GeneratedColumn<bool> biometricLockEnabled = GeneratedColumn<bool>(
    'biometric_lock_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("biometric_lock_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _biometricConfirmationModeMeta =
      const VerificationMeta('biometricConfirmationMode');
  @override
  late final GeneratedColumn<String> biometricConfirmationMode =
      GeneratedColumn<String>(
        'biometric_confirmation_mode',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('instant'),
      );
  static const VerificationMeta _biometricLockTimeoutSecondsMeta =
      const VerificationMeta('biometricLockTimeoutSeconds');
  @override
  late final GeneratedColumn<int> biometricLockTimeoutSeconds =
      GeneratedColumn<int>(
        'biometric_lock_timeout_seconds',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        defaultValue: const Constant(0),
      );
  static const VerificationMeta _hideWidgetDetailsWhenLockedMeta =
      const VerificationMeta('hideWidgetDetailsWhenLocked');
  @override
  late final GeneratedColumn<bool> hideWidgetDetailsWhenLocked =
      GeneratedColumn<bool>(
        'hide_widget_details_when_locked',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("hide_widget_details_when_locked" IN (0, 1))',
        ),
        defaultValue: const Constant(true),
      );
  static const VerificationMeta _supporterBadgeEnabledMeta =
      const VerificationMeta('supporterBadgeEnabled');
  @override
  late final GeneratedColumn<bool> supporterBadgeEnabled =
      GeneratedColumn<bool>(
        'supporter_badge_enabled',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("supporter_badge_enabled" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncToken,
    lastSyncTimestamp,
    lastAccountUid,
    onboardingCompleted,
    autoDownloadUpdates,
    themeMode,
    useDynamicColor,
    themeSeedColor,
    useAmoledBlack,
    biometricLockEnabled,
    biometricConfirmationMode,
    biometricLockTimeoutSeconds,
    hideWidgetDetailsWhenLocked,
    supporterBadgeEnabled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncMetadataRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sync_token')) {
      context.handle(
        _syncTokenMeta,
        syncToken.isAcceptableOrUnknown(data['sync_token']!, _syncTokenMeta),
      );
    }
    if (data.containsKey('last_sync_timestamp')) {
      context.handle(
        _lastSyncTimestampMeta,
        lastSyncTimestamp.isAcceptableOrUnknown(
          data['last_sync_timestamp']!,
          _lastSyncTimestampMeta,
        ),
      );
    }
    if (data.containsKey('last_account_uid')) {
      context.handle(
        _lastAccountUidMeta,
        lastAccountUid.isAcceptableOrUnknown(
          data['last_account_uid']!,
          _lastAccountUidMeta,
        ),
      );
    }
    if (data.containsKey('onboarding_completed')) {
      context.handle(
        _onboardingCompletedMeta,
        onboardingCompleted.isAcceptableOrUnknown(
          data['onboarding_completed']!,
          _onboardingCompletedMeta,
        ),
      );
    }
    if (data.containsKey('auto_download_updates')) {
      context.handle(
        _autoDownloadUpdatesMeta,
        autoDownloadUpdates.isAcceptableOrUnknown(
          data['auto_download_updates']!,
          _autoDownloadUpdatesMeta,
        ),
      );
    }
    if (data.containsKey('theme_mode')) {
      context.handle(
        _themeModeMeta,
        themeMode.isAcceptableOrUnknown(data['theme_mode']!, _themeModeMeta),
      );
    }
    if (data.containsKey('use_dynamic_color')) {
      context.handle(
        _useDynamicColorMeta,
        useDynamicColor.isAcceptableOrUnknown(
          data['use_dynamic_color']!,
          _useDynamicColorMeta,
        ),
      );
    }
    if (data.containsKey('theme_seed_color')) {
      context.handle(
        _themeSeedColorMeta,
        themeSeedColor.isAcceptableOrUnknown(
          data['theme_seed_color']!,
          _themeSeedColorMeta,
        ),
      );
    }
    if (data.containsKey('use_amoled_black')) {
      context.handle(
        _useAmoledBlackMeta,
        useAmoledBlack.isAcceptableOrUnknown(
          data['use_amoled_black']!,
          _useAmoledBlackMeta,
        ),
      );
    }
    if (data.containsKey('biometric_lock_enabled')) {
      context.handle(
        _biometricLockEnabledMeta,
        biometricLockEnabled.isAcceptableOrUnknown(
          data['biometric_lock_enabled']!,
          _biometricLockEnabledMeta,
        ),
      );
    }
    if (data.containsKey('biometric_confirmation_mode')) {
      context.handle(
        _biometricConfirmationModeMeta,
        biometricConfirmationMode.isAcceptableOrUnknown(
          data['biometric_confirmation_mode']!,
          _biometricConfirmationModeMeta,
        ),
      );
    }
    if (data.containsKey('biometric_lock_timeout_seconds')) {
      context.handle(
        _biometricLockTimeoutSecondsMeta,
        biometricLockTimeoutSeconds.isAcceptableOrUnknown(
          data['biometric_lock_timeout_seconds']!,
          _biometricLockTimeoutSecondsMeta,
        ),
      );
    }
    if (data.containsKey('hide_widget_details_when_locked')) {
      context.handle(
        _hideWidgetDetailsWhenLockedMeta,
        hideWidgetDetailsWhenLocked.isAcceptableOrUnknown(
          data['hide_widget_details_when_locked']!,
          _hideWidgetDetailsWhenLockedMeta,
        ),
      );
    }
    if (data.containsKey('supporter_badge_enabled')) {
      context.handle(
        _supporterBadgeEnabledMeta,
        supporterBadgeEnabled.isAcceptableOrUnknown(
          data['supporter_badge_enabled']!,
          _supporterBadgeEnabledMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncMetadataRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncMetadataRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      syncToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_token'],
      ),
      lastSyncTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_sync_timestamp'],
      ),
      lastAccountUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_account_uid'],
      ),
      onboardingCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}onboarding_completed'],
      )!,
      autoDownloadUpdates: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_download_updates'],
      )!,
      themeMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_mode'],
      )!,
      useDynamicColor: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}use_dynamic_color'],
      )!,
      themeSeedColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}theme_seed_color'],
      )!,
      useAmoledBlack: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}use_amoled_black'],
      )!,
      biometricLockEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}biometric_lock_enabled'],
      )!,
      biometricConfirmationMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}biometric_confirmation_mode'],
      )!,
      biometricLockTimeoutSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}biometric_lock_timeout_seconds'],
      )!,
      hideWidgetDetailsWhenLocked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}hide_widget_details_when_locked'],
      )!,
      supporterBadgeEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}supporter_badge_enabled'],
      )!,
    );
  }

  @override
  $SyncMetadataTable createAlias(String alias) {
    return $SyncMetadataTable(attachedDatabase, alias);
  }
}

class SyncMetadataRecord extends DataClass
    implements Insertable<SyncMetadataRecord> {
  final int id;
  final String? syncToken;
  final DateTime? lastSyncTimestamp;
  final String? lastAccountUid;
  final bool onboardingCompleted;
  final bool autoDownloadUpdates;
  final String themeMode;
  final bool useDynamicColor;
  final int themeSeedColor;
  final bool useAmoledBlack;
  final bool biometricLockEnabled;
  final String biometricConfirmationMode;
  final int biometricLockTimeoutSeconds;
  final bool hideWidgetDetailsWhenLocked;
  final bool supporterBadgeEnabled;
  const SyncMetadataRecord({
    required this.id,
    this.syncToken,
    this.lastSyncTimestamp,
    this.lastAccountUid,
    required this.onboardingCompleted,
    required this.autoDownloadUpdates,
    required this.themeMode,
    required this.useDynamicColor,
    required this.themeSeedColor,
    required this.useAmoledBlack,
    required this.biometricLockEnabled,
    required this.biometricConfirmationMode,
    required this.biometricLockTimeoutSeconds,
    required this.hideWidgetDetailsWhenLocked,
    required this.supporterBadgeEnabled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || syncToken != null) {
      map['sync_token'] = Variable<String>(syncToken);
    }
    if (!nullToAbsent || lastSyncTimestamp != null) {
      map['last_sync_timestamp'] = Variable<DateTime>(lastSyncTimestamp);
    }
    if (!nullToAbsent || lastAccountUid != null) {
      map['last_account_uid'] = Variable<String>(lastAccountUid);
    }
    map['onboarding_completed'] = Variable<bool>(onboardingCompleted);
    map['auto_download_updates'] = Variable<bool>(autoDownloadUpdates);
    map['theme_mode'] = Variable<String>(themeMode);
    map['use_dynamic_color'] = Variable<bool>(useDynamicColor);
    map['theme_seed_color'] = Variable<int>(themeSeedColor);
    map['use_amoled_black'] = Variable<bool>(useAmoledBlack);
    map['biometric_lock_enabled'] = Variable<bool>(biometricLockEnabled);
    map['biometric_confirmation_mode'] = Variable<String>(
      biometricConfirmationMode,
    );
    map['biometric_lock_timeout_seconds'] = Variable<int>(
      biometricLockTimeoutSeconds,
    );
    map['hide_widget_details_when_locked'] = Variable<bool>(
      hideWidgetDetailsWhenLocked,
    );
    map['supporter_badge_enabled'] = Variable<bool>(supporterBadgeEnabled);
    return map;
  }

  SyncMetadataCompanion toCompanion(bool nullToAbsent) {
    return SyncMetadataCompanion(
      id: Value(id),
      syncToken: syncToken == null && nullToAbsent
          ? const Value.absent()
          : Value(syncToken),
      lastSyncTimestamp: lastSyncTimestamp == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncTimestamp),
      lastAccountUid: lastAccountUid == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAccountUid),
      onboardingCompleted: Value(onboardingCompleted),
      autoDownloadUpdates: Value(autoDownloadUpdates),
      themeMode: Value(themeMode),
      useDynamicColor: Value(useDynamicColor),
      themeSeedColor: Value(themeSeedColor),
      useAmoledBlack: Value(useAmoledBlack),
      biometricLockEnabled: Value(biometricLockEnabled),
      biometricConfirmationMode: Value(biometricConfirmationMode),
      biometricLockTimeoutSeconds: Value(biometricLockTimeoutSeconds),
      hideWidgetDetailsWhenLocked: Value(hideWidgetDetailsWhenLocked),
      supporterBadgeEnabled: Value(supporterBadgeEnabled),
    );
  }

  factory SyncMetadataRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncMetadataRecord(
      id: serializer.fromJson<int>(json['id']),
      syncToken: serializer.fromJson<String?>(json['syncToken']),
      lastSyncTimestamp: serializer.fromJson<DateTime?>(
        json['lastSyncTimestamp'],
      ),
      lastAccountUid: serializer.fromJson<String?>(json['lastAccountUid']),
      onboardingCompleted: serializer.fromJson<bool>(
        json['onboardingCompleted'],
      ),
      autoDownloadUpdates: serializer.fromJson<bool>(
        json['autoDownloadUpdates'],
      ),
      themeMode: serializer.fromJson<String>(json['themeMode']),
      useDynamicColor: serializer.fromJson<bool>(json['useDynamicColor']),
      themeSeedColor: serializer.fromJson<int>(json['themeSeedColor']),
      useAmoledBlack: serializer.fromJson<bool>(json['useAmoledBlack']),
      biometricLockEnabled: serializer.fromJson<bool>(
        json['biometricLockEnabled'],
      ),
      biometricConfirmationMode: serializer.fromJson<String>(
        json['biometricConfirmationMode'],
      ),
      biometricLockTimeoutSeconds: serializer.fromJson<int>(
        json['biometricLockTimeoutSeconds'],
      ),
      hideWidgetDetailsWhenLocked: serializer.fromJson<bool>(
        json['hideWidgetDetailsWhenLocked'],
      ),
      supporterBadgeEnabled: serializer.fromJson<bool>(
        json['supporterBadgeEnabled'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'syncToken': serializer.toJson<String?>(syncToken),
      'lastSyncTimestamp': serializer.toJson<DateTime?>(lastSyncTimestamp),
      'lastAccountUid': serializer.toJson<String?>(lastAccountUid),
      'onboardingCompleted': serializer.toJson<bool>(onboardingCompleted),
      'autoDownloadUpdates': serializer.toJson<bool>(autoDownloadUpdates),
      'themeMode': serializer.toJson<String>(themeMode),
      'useDynamicColor': serializer.toJson<bool>(useDynamicColor),
      'themeSeedColor': serializer.toJson<int>(themeSeedColor),
      'useAmoledBlack': serializer.toJson<bool>(useAmoledBlack),
      'biometricLockEnabled': serializer.toJson<bool>(biometricLockEnabled),
      'biometricConfirmationMode': serializer.toJson<String>(
        biometricConfirmationMode,
      ),
      'biometricLockTimeoutSeconds': serializer.toJson<int>(
        biometricLockTimeoutSeconds,
      ),
      'hideWidgetDetailsWhenLocked': serializer.toJson<bool>(
        hideWidgetDetailsWhenLocked,
      ),
      'supporterBadgeEnabled': serializer.toJson<bool>(supporterBadgeEnabled),
    };
  }

  SyncMetadataRecord copyWith({
    int? id,
    Value<String?> syncToken = const Value.absent(),
    Value<DateTime?> lastSyncTimestamp = const Value.absent(),
    Value<String?> lastAccountUid = const Value.absent(),
    bool? onboardingCompleted,
    bool? autoDownloadUpdates,
    String? themeMode,
    bool? useDynamicColor,
    int? themeSeedColor,
    bool? useAmoledBlack,
    bool? biometricLockEnabled,
    String? biometricConfirmationMode,
    int? biometricLockTimeoutSeconds,
    bool? hideWidgetDetailsWhenLocked,
    bool? supporterBadgeEnabled,
  }) => SyncMetadataRecord(
    id: id ?? this.id,
    syncToken: syncToken.present ? syncToken.value : this.syncToken,
    lastSyncTimestamp: lastSyncTimestamp.present
        ? lastSyncTimestamp.value
        : this.lastSyncTimestamp,
    lastAccountUid: lastAccountUid.present
        ? lastAccountUid.value
        : this.lastAccountUid,
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    autoDownloadUpdates: autoDownloadUpdates ?? this.autoDownloadUpdates,
    themeMode: themeMode ?? this.themeMode,
    useDynamicColor: useDynamicColor ?? this.useDynamicColor,
    themeSeedColor: themeSeedColor ?? this.themeSeedColor,
    useAmoledBlack: useAmoledBlack ?? this.useAmoledBlack,
    biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
    biometricConfirmationMode:
        biometricConfirmationMode ?? this.biometricConfirmationMode,
    biometricLockTimeoutSeconds:
        biometricLockTimeoutSeconds ?? this.biometricLockTimeoutSeconds,
    hideWidgetDetailsWhenLocked:
        hideWidgetDetailsWhenLocked ?? this.hideWidgetDetailsWhenLocked,
    supporterBadgeEnabled: supporterBadgeEnabled ?? this.supporterBadgeEnabled,
  );
  SyncMetadataRecord copyWithCompanion(SyncMetadataCompanion data) {
    return SyncMetadataRecord(
      id: data.id.present ? data.id.value : this.id,
      syncToken: data.syncToken.present ? data.syncToken.value : this.syncToken,
      lastSyncTimestamp: data.lastSyncTimestamp.present
          ? data.lastSyncTimestamp.value
          : this.lastSyncTimestamp,
      lastAccountUid: data.lastAccountUid.present
          ? data.lastAccountUid.value
          : this.lastAccountUid,
      onboardingCompleted: data.onboardingCompleted.present
          ? data.onboardingCompleted.value
          : this.onboardingCompleted,
      autoDownloadUpdates: data.autoDownloadUpdates.present
          ? data.autoDownloadUpdates.value
          : this.autoDownloadUpdates,
      themeMode: data.themeMode.present ? data.themeMode.value : this.themeMode,
      useDynamicColor: data.useDynamicColor.present
          ? data.useDynamicColor.value
          : this.useDynamicColor,
      themeSeedColor: data.themeSeedColor.present
          ? data.themeSeedColor.value
          : this.themeSeedColor,
      useAmoledBlack: data.useAmoledBlack.present
          ? data.useAmoledBlack.value
          : this.useAmoledBlack,
      biometricLockEnabled: data.biometricLockEnabled.present
          ? data.biometricLockEnabled.value
          : this.biometricLockEnabled,
      biometricConfirmationMode: data.biometricConfirmationMode.present
          ? data.biometricConfirmationMode.value
          : this.biometricConfirmationMode,
      biometricLockTimeoutSeconds: data.biometricLockTimeoutSeconds.present
          ? data.biometricLockTimeoutSeconds.value
          : this.biometricLockTimeoutSeconds,
      hideWidgetDetailsWhenLocked: data.hideWidgetDetailsWhenLocked.present
          ? data.hideWidgetDetailsWhenLocked.value
          : this.hideWidgetDetailsWhenLocked,
      supporterBadgeEnabled: data.supporterBadgeEnabled.present
          ? data.supporterBadgeEnabled.value
          : this.supporterBadgeEnabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetadataRecord(')
          ..write('id: $id, ')
          ..write('syncToken: $syncToken, ')
          ..write('lastSyncTimestamp: $lastSyncTimestamp, ')
          ..write('lastAccountUid: $lastAccountUid, ')
          ..write('onboardingCompleted: $onboardingCompleted, ')
          ..write('autoDownloadUpdates: $autoDownloadUpdates, ')
          ..write('themeMode: $themeMode, ')
          ..write('useDynamicColor: $useDynamicColor, ')
          ..write('themeSeedColor: $themeSeedColor, ')
          ..write('useAmoledBlack: $useAmoledBlack, ')
          ..write('biometricLockEnabled: $biometricLockEnabled, ')
          ..write('biometricConfirmationMode: $biometricConfirmationMode, ')
          ..write('biometricLockTimeoutSeconds: $biometricLockTimeoutSeconds, ')
          ..write('hideWidgetDetailsWhenLocked: $hideWidgetDetailsWhenLocked, ')
          ..write('supporterBadgeEnabled: $supporterBadgeEnabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncToken,
    lastSyncTimestamp,
    lastAccountUid,
    onboardingCompleted,
    autoDownloadUpdates,
    themeMode,
    useDynamicColor,
    themeSeedColor,
    useAmoledBlack,
    biometricLockEnabled,
    biometricConfirmationMode,
    biometricLockTimeoutSeconds,
    hideWidgetDetailsWhenLocked,
    supporterBadgeEnabled,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncMetadataRecord &&
          other.id == this.id &&
          other.syncToken == this.syncToken &&
          other.lastSyncTimestamp == this.lastSyncTimestamp &&
          other.lastAccountUid == this.lastAccountUid &&
          other.onboardingCompleted == this.onboardingCompleted &&
          other.autoDownloadUpdates == this.autoDownloadUpdates &&
          other.themeMode == this.themeMode &&
          other.useDynamicColor == this.useDynamicColor &&
          other.themeSeedColor == this.themeSeedColor &&
          other.useAmoledBlack == this.useAmoledBlack &&
          other.biometricLockEnabled == this.biometricLockEnabled &&
          other.biometricConfirmationMode == this.biometricConfirmationMode &&
          other.biometricLockTimeoutSeconds ==
              this.biometricLockTimeoutSeconds &&
          other.hideWidgetDetailsWhenLocked ==
              this.hideWidgetDetailsWhenLocked &&
          other.supporterBadgeEnabled == this.supporterBadgeEnabled);
}

class SyncMetadataCompanion extends UpdateCompanion<SyncMetadataRecord> {
  final Value<int> id;
  final Value<String?> syncToken;
  final Value<DateTime?> lastSyncTimestamp;
  final Value<String?> lastAccountUid;
  final Value<bool> onboardingCompleted;
  final Value<bool> autoDownloadUpdates;
  final Value<String> themeMode;
  final Value<bool> useDynamicColor;
  final Value<int> themeSeedColor;
  final Value<bool> useAmoledBlack;
  final Value<bool> biometricLockEnabled;
  final Value<String> biometricConfirmationMode;
  final Value<int> biometricLockTimeoutSeconds;
  final Value<bool> hideWidgetDetailsWhenLocked;
  final Value<bool> supporterBadgeEnabled;
  const SyncMetadataCompanion({
    this.id = const Value.absent(),
    this.syncToken = const Value.absent(),
    this.lastSyncTimestamp = const Value.absent(),
    this.lastAccountUid = const Value.absent(),
    this.onboardingCompleted = const Value.absent(),
    this.autoDownloadUpdates = const Value.absent(),
    this.themeMode = const Value.absent(),
    this.useDynamicColor = const Value.absent(),
    this.themeSeedColor = const Value.absent(),
    this.useAmoledBlack = const Value.absent(),
    this.biometricLockEnabled = const Value.absent(),
    this.biometricConfirmationMode = const Value.absent(),
    this.biometricLockTimeoutSeconds = const Value.absent(),
    this.hideWidgetDetailsWhenLocked = const Value.absent(),
    this.supporterBadgeEnabled = const Value.absent(),
  });
  SyncMetadataCompanion.insert({
    this.id = const Value.absent(),
    this.syncToken = const Value.absent(),
    this.lastSyncTimestamp = const Value.absent(),
    this.lastAccountUid = const Value.absent(),
    this.onboardingCompleted = const Value.absent(),
    this.autoDownloadUpdates = const Value.absent(),
    this.themeMode = const Value.absent(),
    this.useDynamicColor = const Value.absent(),
    this.themeSeedColor = const Value.absent(),
    this.useAmoledBlack = const Value.absent(),
    this.biometricLockEnabled = const Value.absent(),
    this.biometricConfirmationMode = const Value.absent(),
    this.biometricLockTimeoutSeconds = const Value.absent(),
    this.hideWidgetDetailsWhenLocked = const Value.absent(),
    this.supporterBadgeEnabled = const Value.absent(),
  });
  static Insertable<SyncMetadataRecord> custom({
    Expression<int>? id,
    Expression<String>? syncToken,
    Expression<DateTime>? lastSyncTimestamp,
    Expression<String>? lastAccountUid,
    Expression<bool>? onboardingCompleted,
    Expression<bool>? autoDownloadUpdates,
    Expression<String>? themeMode,
    Expression<bool>? useDynamicColor,
    Expression<int>? themeSeedColor,
    Expression<bool>? useAmoledBlack,
    Expression<bool>? biometricLockEnabled,
    Expression<String>? biometricConfirmationMode,
    Expression<int>? biometricLockTimeoutSeconds,
    Expression<bool>? hideWidgetDetailsWhenLocked,
    Expression<bool>? supporterBadgeEnabled,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncToken != null) 'sync_token': syncToken,
      if (lastSyncTimestamp != null) 'last_sync_timestamp': lastSyncTimestamp,
      if (lastAccountUid != null) 'last_account_uid': lastAccountUid,
      if (onboardingCompleted != null)
        'onboarding_completed': onboardingCompleted,
      if (autoDownloadUpdates != null)
        'auto_download_updates': autoDownloadUpdates,
      if (themeMode != null) 'theme_mode': themeMode,
      if (useDynamicColor != null) 'use_dynamic_color': useDynamicColor,
      if (themeSeedColor != null) 'theme_seed_color': themeSeedColor,
      if (useAmoledBlack != null) 'use_amoled_black': useAmoledBlack,
      if (biometricLockEnabled != null)
        'biometric_lock_enabled': biometricLockEnabled,
      if (biometricConfirmationMode != null)
        'biometric_confirmation_mode': biometricConfirmationMode,
      if (biometricLockTimeoutSeconds != null)
        'biometric_lock_timeout_seconds': biometricLockTimeoutSeconds,
      if (hideWidgetDetailsWhenLocked != null)
        'hide_widget_details_when_locked': hideWidgetDetailsWhenLocked,
      if (supporterBadgeEnabled != null)
        'supporter_badge_enabled': supporterBadgeEnabled,
    });
  }

  SyncMetadataCompanion copyWith({
    Value<int>? id,
    Value<String?>? syncToken,
    Value<DateTime?>? lastSyncTimestamp,
    Value<String?>? lastAccountUid,
    Value<bool>? onboardingCompleted,
    Value<bool>? autoDownloadUpdates,
    Value<String>? themeMode,
    Value<bool>? useDynamicColor,
    Value<int>? themeSeedColor,
    Value<bool>? useAmoledBlack,
    Value<bool>? biometricLockEnabled,
    Value<String>? biometricConfirmationMode,
    Value<int>? biometricLockTimeoutSeconds,
    Value<bool>? hideWidgetDetailsWhenLocked,
    Value<bool>? supporterBadgeEnabled,
  }) {
    return SyncMetadataCompanion(
      id: id ?? this.id,
      syncToken: syncToken ?? this.syncToken,
      lastSyncTimestamp: lastSyncTimestamp ?? this.lastSyncTimestamp,
      lastAccountUid: lastAccountUid ?? this.lastAccountUid,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      autoDownloadUpdates: autoDownloadUpdates ?? this.autoDownloadUpdates,
      themeMode: themeMode ?? this.themeMode,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      themeSeedColor: themeSeedColor ?? this.themeSeedColor,
      useAmoledBlack: useAmoledBlack ?? this.useAmoledBlack,
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      biometricConfirmationMode:
          biometricConfirmationMode ?? this.biometricConfirmationMode,
      biometricLockTimeoutSeconds:
          biometricLockTimeoutSeconds ?? this.biometricLockTimeoutSeconds,
      hideWidgetDetailsWhenLocked:
          hideWidgetDetailsWhenLocked ?? this.hideWidgetDetailsWhenLocked,
      supporterBadgeEnabled:
          supporterBadgeEnabled ?? this.supporterBadgeEnabled,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (syncToken.present) {
      map['sync_token'] = Variable<String>(syncToken.value);
    }
    if (lastSyncTimestamp.present) {
      map['last_sync_timestamp'] = Variable<DateTime>(lastSyncTimestamp.value);
    }
    if (lastAccountUid.present) {
      map['last_account_uid'] = Variable<String>(lastAccountUid.value);
    }
    if (onboardingCompleted.present) {
      map['onboarding_completed'] = Variable<bool>(onboardingCompleted.value);
    }
    if (autoDownloadUpdates.present) {
      map['auto_download_updates'] = Variable<bool>(autoDownloadUpdates.value);
    }
    if (themeMode.present) {
      map['theme_mode'] = Variable<String>(themeMode.value);
    }
    if (useDynamicColor.present) {
      map['use_dynamic_color'] = Variable<bool>(useDynamicColor.value);
    }
    if (themeSeedColor.present) {
      map['theme_seed_color'] = Variable<int>(themeSeedColor.value);
    }
    if (useAmoledBlack.present) {
      map['use_amoled_black'] = Variable<bool>(useAmoledBlack.value);
    }
    if (biometricLockEnabled.present) {
      map['biometric_lock_enabled'] = Variable<bool>(
        biometricLockEnabled.value,
      );
    }
    if (biometricConfirmationMode.present) {
      map['biometric_confirmation_mode'] = Variable<String>(
        biometricConfirmationMode.value,
      );
    }
    if (biometricLockTimeoutSeconds.present) {
      map['biometric_lock_timeout_seconds'] = Variable<int>(
        biometricLockTimeoutSeconds.value,
      );
    }
    if (hideWidgetDetailsWhenLocked.present) {
      map['hide_widget_details_when_locked'] = Variable<bool>(
        hideWidgetDetailsWhenLocked.value,
      );
    }
    if (supporterBadgeEnabled.present) {
      map['supporter_badge_enabled'] = Variable<bool>(
        supporterBadgeEnabled.value,
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetadataCompanion(')
          ..write('id: $id, ')
          ..write('syncToken: $syncToken, ')
          ..write('lastSyncTimestamp: $lastSyncTimestamp, ')
          ..write('lastAccountUid: $lastAccountUid, ')
          ..write('onboardingCompleted: $onboardingCompleted, ')
          ..write('autoDownloadUpdates: $autoDownloadUpdates, ')
          ..write('themeMode: $themeMode, ')
          ..write('useDynamicColor: $useDynamicColor, ')
          ..write('themeSeedColor: $themeSeedColor, ')
          ..write('useAmoledBlack: $useAmoledBlack, ')
          ..write('biometricLockEnabled: $biometricLockEnabled, ')
          ..write('biometricConfirmationMode: $biometricConfirmationMode, ')
          ..write('biometricLockTimeoutSeconds: $biometricLockTimeoutSeconds, ')
          ..write('hideWidgetDetailsWhenLocked: $hideWidgetDetailsWhenLocked, ')
          ..write('supporterBadgeEnabled: $supporterBadgeEnabled')
          ..write(')'))
        .toString();
  }
}

class $ReminderTemplatesTable extends ReminderTemplates
    with TableInfo<$ReminderTemplatesTable, ReminderTemplate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReminderTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    body,
    isDefault,
    deleted,
    sortOrder,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminder_templates';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReminderTemplate> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReminderTemplate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReminderTemplate(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ReminderTemplatesTable createAlias(String alias) {
    return $ReminderTemplatesTable(attachedDatabase, alias);
  }
}

class ReminderTemplate extends DataClass
    implements Insertable<ReminderTemplate> {
  final String id;
  final String name;
  final String body;
  final bool isDefault;
  final bool deleted;
  final int sortOrder;
  final DateTime updatedAt;
  const ReminderTemplate({
    required this.id,
    required this.name,
    required this.body,
    required this.isDefault,
    required this.deleted,
    required this.sortOrder,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['body'] = Variable<String>(body);
    map['is_default'] = Variable<bool>(isDefault);
    map['deleted'] = Variable<bool>(deleted);
    map['sort_order'] = Variable<int>(sortOrder);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ReminderTemplatesCompanion toCompanion(bool nullToAbsent) {
    return ReminderTemplatesCompanion(
      id: Value(id),
      name: Value(name),
      body: Value(body),
      isDefault: Value(isDefault),
      deleted: Value(deleted),
      sortOrder: Value(sortOrder),
      updatedAt: Value(updatedAt),
    );
  }

  factory ReminderTemplate.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReminderTemplate(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      body: serializer.fromJson<String>(json['body']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'body': serializer.toJson<String>(body),
      'isDefault': serializer.toJson<bool>(isDefault),
      'deleted': serializer.toJson<bool>(deleted),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ReminderTemplate copyWith({
    String? id,
    String? name,
    String? body,
    bool? isDefault,
    bool? deleted,
    int? sortOrder,
    DateTime? updatedAt,
  }) => ReminderTemplate(
    id: id ?? this.id,
    name: name ?? this.name,
    body: body ?? this.body,
    isDefault: isDefault ?? this.isDefault,
    deleted: deleted ?? this.deleted,
    sortOrder: sortOrder ?? this.sortOrder,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ReminderTemplate copyWithCompanion(ReminderTemplatesCompanion data) {
    return ReminderTemplate(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      body: data.body.present ? data.body.value : this.body,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReminderTemplate(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('body: $body, ')
          ..write('isDefault: $isDefault, ')
          ..write('deleted: $deleted, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, body, isDefault, deleted, sortOrder, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReminderTemplate &&
          other.id == this.id &&
          other.name == this.name &&
          other.body == this.body &&
          other.isDefault == this.isDefault &&
          other.deleted == this.deleted &&
          other.sortOrder == this.sortOrder &&
          other.updatedAt == this.updatedAt);
}

class ReminderTemplatesCompanion extends UpdateCompanion<ReminderTemplate> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> body;
  final Value<bool> isDefault;
  final Value<bool> deleted;
  final Value<int> sortOrder;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ReminderTemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.body = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.deleted = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReminderTemplatesCompanion.insert({
    required String id,
    required String name,
    required String body,
    this.isDefault = const Value.absent(),
    this.deleted = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       body = Value(body),
       updatedAt = Value(updatedAt);
  static Insertable<ReminderTemplate> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? body,
    Expression<bool>? isDefault,
    Expression<bool>? deleted,
    Expression<int>? sortOrder,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (body != null) 'body': body,
      if (isDefault != null) 'is_default': isDefault,
      if (deleted != null) 'deleted': deleted,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReminderTemplatesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? body,
    Value<bool>? isDefault,
    Value<bool>? deleted,
    Value<int>? sortOrder,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ReminderTemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      body: body ?? this.body,
      isDefault: isDefault ?? this.isDefault,
      deleted: deleted ?? this.deleted,
      sortOrder: sortOrder ?? this.sortOrder,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReminderTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('body: $body, ')
          ..write('isDefault: $isDefault, ')
          ..write('deleted: $deleted, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ClientAttachmentsTable extends ClientAttachments
    with TableInfo<$ClientAttachmentsTable, ClientAttachment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ClientAttachmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  @override
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<int> clientId = GeneratedColumn<int>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES clients (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _driveFileIdMeta = const VerificationMeta(
    'driveFileId',
  );
  @override
  late final GeneratedColumn<String> driveFileId = GeneratedColumn<String>(
    'drive_file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(AppConstants.syncStatusPendingCreate),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastModifiedMeta = const VerificationMeta(
    'lastModified',
  );
  @override
  late final GeneratedColumn<DateTime> lastModified = GeneratedColumn<DateTime>(
    'last_modified',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncId,
    clientId,
    fileName,
    mimeType,
    sizeBytes,
    localPath,
    driveFileId,
    syncStatus,
    createdAt,
    lastModified,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'client_attachments';
  @override
  VerificationContext validateIntegrity(
    Insertable<ClientAttachment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sync_id')) {
      context.handle(
        _syncIdMeta,
        syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta),
      );
    } else if (isInserting) {
      context.missing(_syncIdMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('drive_file_id')) {
      context.handle(
        _driveFileIdMeta,
        driveFileId.isAcceptableOrUnknown(
          data['drive_file_id']!,
          _driveFileIdMeta,
        ),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('last_modified')) {
      context.handle(
        _lastModifiedMeta,
        lastModified.isAcceptableOrUnknown(
          data['last_modified']!,
          _lastModifiedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastModifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ClientAttachment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ClientAttachment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      syncId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_id'],
      )!,
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}client_id'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      driveFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_file_id'],
      ),
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      lastModified: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_modified'],
      )!,
    );
  }

  @override
  $ClientAttachmentsTable createAlias(String alias) {
    return $ClientAttachmentsTable(attachedDatabase, alias);
  }
}

class ClientAttachment extends DataClass
    implements Insertable<ClientAttachment> {
  final int id;
  final String syncId;
  final int clientId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String? localPath;
  final String? driveFileId;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime lastModified;
  const ClientAttachment({
    required this.id,
    required this.syncId,
    required this.clientId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    this.localPath,
    this.driveFileId,
    required this.syncStatus,
    required this.createdAt,
    required this.lastModified,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['sync_id'] = Variable<String>(syncId);
    map['client_id'] = Variable<int>(clientId);
    map['file_name'] = Variable<String>(fileName);
    map['mime_type'] = Variable<String>(mimeType);
    map['size_bytes'] = Variable<int>(sizeBytes);
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    if (!nullToAbsent || driveFileId != null) {
      map['drive_file_id'] = Variable<String>(driveFileId);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['last_modified'] = Variable<DateTime>(lastModified);
    return map;
  }

  ClientAttachmentsCompanion toCompanion(bool nullToAbsent) {
    return ClientAttachmentsCompanion(
      id: Value(id),
      syncId: Value(syncId),
      clientId: Value(clientId),
      fileName: Value(fileName),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      localPath: localPath == null && nullToAbsent
          ? const Value.absent()
          : Value(localPath),
      driveFileId: driveFileId == null && nullToAbsent
          ? const Value.absent()
          : Value(driveFileId),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      lastModified: Value(lastModified),
    );
  }

  factory ClientAttachment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ClientAttachment(
      id: serializer.fromJson<int>(json['id']),
      syncId: serializer.fromJson<String>(json['syncId']),
      clientId: serializer.fromJson<int>(json['clientId']),
      fileName: serializer.fromJson<String>(json['fileName']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      driveFileId: serializer.fromJson<String?>(json['driveFileId']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      lastModified: serializer.fromJson<DateTime>(json['lastModified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'syncId': serializer.toJson<String>(syncId),
      'clientId': serializer.toJson<int>(clientId),
      'fileName': serializer.toJson<String>(fileName),
      'mimeType': serializer.toJson<String>(mimeType),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'localPath': serializer.toJson<String?>(localPath),
      'driveFileId': serializer.toJson<String?>(driveFileId),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'lastModified': serializer.toJson<DateTime>(lastModified),
    };
  }

  ClientAttachment copyWith({
    int? id,
    String? syncId,
    int? clientId,
    String? fileName,
    String? mimeType,
    int? sizeBytes,
    Value<String?> localPath = const Value.absent(),
    Value<String?> driveFileId = const Value.absent(),
    String? syncStatus,
    DateTime? createdAt,
    DateTime? lastModified,
  }) => ClientAttachment(
    id: id ?? this.id,
    syncId: syncId ?? this.syncId,
    clientId: clientId ?? this.clientId,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType ?? this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    localPath: localPath.present ? localPath.value : this.localPath,
    driveFileId: driveFileId.present ? driveFileId.value : this.driveFileId,
    syncStatus: syncStatus ?? this.syncStatus,
    createdAt: createdAt ?? this.createdAt,
    lastModified: lastModified ?? this.lastModified,
  );
  ClientAttachment copyWithCompanion(ClientAttachmentsCompanion data) {
    return ClientAttachment(
      id: data.id.present ? data.id.value : this.id,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      driveFileId: data.driveFileId.present
          ? data.driveFileId.value
          : this.driveFileId,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastModified: data.lastModified.present
          ? data.lastModified.value
          : this.lastModified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ClientAttachment(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('clientId: $clientId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('localPath: $localPath, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncId,
    clientId,
    fileName,
    mimeType,
    sizeBytes,
    localPath,
    driveFileId,
    syncStatus,
    createdAt,
    lastModified,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ClientAttachment &&
          other.id == this.id &&
          other.syncId == this.syncId &&
          other.clientId == this.clientId &&
          other.fileName == this.fileName &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.localPath == this.localPath &&
          other.driveFileId == this.driveFileId &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.lastModified == this.lastModified);
}

class ClientAttachmentsCompanion extends UpdateCompanion<ClientAttachment> {
  final Value<int> id;
  final Value<String> syncId;
  final Value<int> clientId;
  final Value<String> fileName;
  final Value<String> mimeType;
  final Value<int> sizeBytes;
  final Value<String?> localPath;
  final Value<String?> driveFileId;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> lastModified;
  const ClientAttachmentsCompanion({
    this.id = const Value.absent(),
    this.syncId = const Value.absent(),
    this.clientId = const Value.absent(),
    this.fileName = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.localPath = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastModified = const Value.absent(),
  });
  ClientAttachmentsCompanion.insert({
    this.id = const Value.absent(),
    required String syncId,
    required int clientId,
    required String fileName,
    required String mimeType,
    this.sizeBytes = const Value.absent(),
    this.localPath = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.syncStatus = const Value.absent(),
    required DateTime createdAt,
    required DateTime lastModified,
  }) : syncId = Value(syncId),
       clientId = Value(clientId),
       fileName = Value(fileName),
       mimeType = Value(mimeType),
       createdAt = Value(createdAt),
       lastModified = Value(lastModified);
  static Insertable<ClientAttachment> custom({
    Expression<int>? id,
    Expression<String>? syncId,
    Expression<int>? clientId,
    Expression<String>? fileName,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<String>? localPath,
    Expression<String>? driveFileId,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? lastModified,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncId != null) 'sync_id': syncId,
      if (clientId != null) 'client_id': clientId,
      if (fileName != null) 'file_name': fileName,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (localPath != null) 'local_path': localPath,
      if (driveFileId != null) 'drive_file_id': driveFileId,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (lastModified != null) 'last_modified': lastModified,
    });
  }

  ClientAttachmentsCompanion copyWith({
    Value<int>? id,
    Value<String>? syncId,
    Value<int>? clientId,
    Value<String>? fileName,
    Value<String>? mimeType,
    Value<int>? sizeBytes,
    Value<String?>? localPath,
    Value<String?>? driveFileId,
    Value<String>? syncStatus,
    Value<DateTime>? createdAt,
    Value<DateTime>? lastModified,
  }) {
    return ClientAttachmentsCompanion(
      id: id ?? this.id,
      syncId: syncId ?? this.syncId,
      clientId: clientId ?? this.clientId,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      localPath: localPath ?? this.localPath,
      driveFileId: driveFileId ?? this.driveFileId,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<int>(clientId.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (driveFileId.present) {
      map['drive_file_id'] = Variable<String>(driveFileId.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastModified.present) {
      map['last_modified'] = Variable<DateTime>(lastModified.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ClientAttachmentsCompanion(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('clientId: $clientId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('localPath: $localPath, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }
}

class $WorkerAttachmentsTable extends WorkerAttachments
    with TableInfo<$WorkerAttachmentsTable, WorkerAttachment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkerAttachmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  @override
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _workerIdMeta = const VerificationMeta(
    'workerId',
  );
  @override
  late final GeneratedColumn<String> workerId = GeneratedColumn<String>(
    'worker_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _driveFileIdMeta = const VerificationMeta(
    'driveFileId',
  );
  @override
  late final GeneratedColumn<String> driveFileId = GeneratedColumn<String>(
    'drive_file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(AppConstants.syncStatusPendingCreate),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastModifiedMeta = const VerificationMeta(
    'lastModified',
  );
  @override
  late final GeneratedColumn<DateTime> lastModified = GeneratedColumn<DateTime>(
    'last_modified',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncId,
    workerId,
    fileName,
    mimeType,
    sizeBytes,
    localPath,
    driveFileId,
    syncStatus,
    createdAt,
    lastModified,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'worker_attachments';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkerAttachment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sync_id')) {
      context.handle(
        _syncIdMeta,
        syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta),
      );
    } else if (isInserting) {
      context.missing(_syncIdMeta);
    }
    if (data.containsKey('worker_id')) {
      context.handle(
        _workerIdMeta,
        workerId.isAcceptableOrUnknown(data['worker_id']!, _workerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_workerIdMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('drive_file_id')) {
      context.handle(
        _driveFileIdMeta,
        driveFileId.isAcceptableOrUnknown(
          data['drive_file_id']!,
          _driveFileIdMeta,
        ),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('last_modified')) {
      context.handle(
        _lastModifiedMeta,
        lastModified.isAcceptableOrUnknown(
          data['last_modified']!,
          _lastModifiedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastModifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkerAttachment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkerAttachment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      syncId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_id'],
      )!,
      workerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}worker_id'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      driveFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_file_id'],
      ),
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      lastModified: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_modified'],
      )!,
    );
  }

  @override
  $WorkerAttachmentsTable createAlias(String alias) {
    return $WorkerAttachmentsTable(attachedDatabase, alias);
  }
}

class WorkerAttachment extends DataClass
    implements Insertable<WorkerAttachment> {
  final int id;
  final String syncId;
  final String workerId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String? localPath;
  final String? driveFileId;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime lastModified;
  const WorkerAttachment({
    required this.id,
    required this.syncId,
    required this.workerId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    this.localPath,
    this.driveFileId,
    required this.syncStatus,
    required this.createdAt,
    required this.lastModified,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['sync_id'] = Variable<String>(syncId);
    map['worker_id'] = Variable<String>(workerId);
    map['file_name'] = Variable<String>(fileName);
    map['mime_type'] = Variable<String>(mimeType);
    map['size_bytes'] = Variable<int>(sizeBytes);
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    if (!nullToAbsent || driveFileId != null) {
      map['drive_file_id'] = Variable<String>(driveFileId);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['last_modified'] = Variable<DateTime>(lastModified);
    return map;
  }

  WorkerAttachmentsCompanion toCompanion(bool nullToAbsent) {
    return WorkerAttachmentsCompanion(
      id: Value(id),
      syncId: Value(syncId),
      workerId: Value(workerId),
      fileName: Value(fileName),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      localPath: localPath == null && nullToAbsent
          ? const Value.absent()
          : Value(localPath),
      driveFileId: driveFileId == null && nullToAbsent
          ? const Value.absent()
          : Value(driveFileId),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      lastModified: Value(lastModified),
    );
  }

  factory WorkerAttachment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkerAttachment(
      id: serializer.fromJson<int>(json['id']),
      syncId: serializer.fromJson<String>(json['syncId']),
      workerId: serializer.fromJson<String>(json['workerId']),
      fileName: serializer.fromJson<String>(json['fileName']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      driveFileId: serializer.fromJson<String?>(json['driveFileId']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      lastModified: serializer.fromJson<DateTime>(json['lastModified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'syncId': serializer.toJson<String>(syncId),
      'workerId': serializer.toJson<String>(workerId),
      'fileName': serializer.toJson<String>(fileName),
      'mimeType': serializer.toJson<String>(mimeType),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'localPath': serializer.toJson<String?>(localPath),
      'driveFileId': serializer.toJson<String?>(driveFileId),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'lastModified': serializer.toJson<DateTime>(lastModified),
    };
  }

  WorkerAttachment copyWith({
    int? id,
    String? syncId,
    String? workerId,
    String? fileName,
    String? mimeType,
    int? sizeBytes,
    Value<String?> localPath = const Value.absent(),
    Value<String?> driveFileId = const Value.absent(),
    String? syncStatus,
    DateTime? createdAt,
    DateTime? lastModified,
  }) => WorkerAttachment(
    id: id ?? this.id,
    syncId: syncId ?? this.syncId,
    workerId: workerId ?? this.workerId,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType ?? this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    localPath: localPath.present ? localPath.value : this.localPath,
    driveFileId: driveFileId.present ? driveFileId.value : this.driveFileId,
    syncStatus: syncStatus ?? this.syncStatus,
    createdAt: createdAt ?? this.createdAt,
    lastModified: lastModified ?? this.lastModified,
  );
  WorkerAttachment copyWithCompanion(WorkerAttachmentsCompanion data) {
    return WorkerAttachment(
      id: data.id.present ? data.id.value : this.id,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
      workerId: data.workerId.present ? data.workerId.value : this.workerId,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      driveFileId: data.driveFileId.present
          ? data.driveFileId.value
          : this.driveFileId,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastModified: data.lastModified.present
          ? data.lastModified.value
          : this.lastModified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkerAttachment(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('workerId: $workerId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('localPath: $localPath, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncId,
    workerId,
    fileName,
    mimeType,
    sizeBytes,
    localPath,
    driveFileId,
    syncStatus,
    createdAt,
    lastModified,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkerAttachment &&
          other.id == this.id &&
          other.syncId == this.syncId &&
          other.workerId == this.workerId &&
          other.fileName == this.fileName &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.localPath == this.localPath &&
          other.driveFileId == this.driveFileId &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.lastModified == this.lastModified);
}

class WorkerAttachmentsCompanion extends UpdateCompanion<WorkerAttachment> {
  final Value<int> id;
  final Value<String> syncId;
  final Value<String> workerId;
  final Value<String> fileName;
  final Value<String> mimeType;
  final Value<int> sizeBytes;
  final Value<String?> localPath;
  final Value<String?> driveFileId;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> lastModified;
  const WorkerAttachmentsCompanion({
    this.id = const Value.absent(),
    this.syncId = const Value.absent(),
    this.workerId = const Value.absent(),
    this.fileName = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.localPath = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastModified = const Value.absent(),
  });
  WorkerAttachmentsCompanion.insert({
    this.id = const Value.absent(),
    required String syncId,
    required String workerId,
    required String fileName,
    required String mimeType,
    this.sizeBytes = const Value.absent(),
    this.localPath = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.syncStatus = const Value.absent(),
    required DateTime createdAt,
    required DateTime lastModified,
  }) : syncId = Value(syncId),
       workerId = Value(workerId),
       fileName = Value(fileName),
       mimeType = Value(mimeType),
       createdAt = Value(createdAt),
       lastModified = Value(lastModified);
  static Insertable<WorkerAttachment> custom({
    Expression<int>? id,
    Expression<String>? syncId,
    Expression<String>? workerId,
    Expression<String>? fileName,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<String>? localPath,
    Expression<String>? driveFileId,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? lastModified,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncId != null) 'sync_id': syncId,
      if (workerId != null) 'worker_id': workerId,
      if (fileName != null) 'file_name': fileName,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (localPath != null) 'local_path': localPath,
      if (driveFileId != null) 'drive_file_id': driveFileId,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (lastModified != null) 'last_modified': lastModified,
    });
  }

  WorkerAttachmentsCompanion copyWith({
    Value<int>? id,
    Value<String>? syncId,
    Value<String>? workerId,
    Value<String>? fileName,
    Value<String>? mimeType,
    Value<int>? sizeBytes,
    Value<String?>? localPath,
    Value<String?>? driveFileId,
    Value<String>? syncStatus,
    Value<DateTime>? createdAt,
    Value<DateTime>? lastModified,
  }) {
    return WorkerAttachmentsCompanion(
      id: id ?? this.id,
      syncId: syncId ?? this.syncId,
      workerId: workerId ?? this.workerId,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      localPath: localPath ?? this.localPath,
      driveFileId: driveFileId ?? this.driveFileId,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    if (workerId.present) {
      map['worker_id'] = Variable<String>(workerId.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (driveFileId.present) {
      map['drive_file_id'] = Variable<String>(driveFileId.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastModified.present) {
      map['last_modified'] = Variable<DateTime>(lastModified.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkerAttachmentsCompanion(')
          ..write('id: $id, ')
          ..write('syncId: $syncId, ')
          ..write('workerId: $workerId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('localPath: $localPath, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastModified: $lastModified')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingsRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _clientLabelPluralMeta = const VerificationMeta(
    'clientLabelPlural',
  );
  @override
  late final GeneratedColumn<String> clientLabelPlural =
      GeneratedColumn<String>(
        'client_label_plural',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(AppConstants.defaultClientLabelPlural),
      );
  static const VerificationMeta _clientLabelSingularMeta =
      const VerificationMeta('clientLabelSingular');
  @override
  late final GeneratedColumn<String> clientLabelSingular =
      GeneratedColumn<String>(
        'client_label_singular',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(AppConstants.defaultClientLabelSingular),
      );
  static const VerificationMeta _servicesJsonMeta = const VerificationMeta(
    'servicesJson',
  );
  @override
  late final GeneratedColumn<String> servicesJson = GeneratedColumn<String>(
    'services_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _scheduleJsonMeta = const VerificationMeta(
    'scheduleJson',
  );
  @override
  late final GeneratedColumn<String> scheduleJson = GeneratedColumn<String>(
    'schedule_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _nonWorkingPeriodsJsonMeta =
      const VerificationMeta('nonWorkingPeriodsJson');
  @override
  late final GeneratedColumn<String> nonWorkingPeriodsJson =
      GeneratedColumn<String>(
        'non_working_periods_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _multiWorkerEnabledMeta =
      const VerificationMeta('multiWorkerEnabled');
  @override
  late final GeneratedColumn<bool> multiWorkerEnabled = GeneratedColumn<bool>(
    'multi_worker_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("multi_worker_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _workersJsonMeta = const VerificationMeta(
    'workersJson',
  );
  @override
  late final GeneratedColumn<String> workersJson = GeneratedColumn<String>(
    'workers_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clientLabelPlural,
    clientLabelSingular,
    servicesJson,
    scheduleJson,
    nonWorkingPeriodsJson,
    multiWorkerEnabled,
    workersJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingsRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_label_plural')) {
      context.handle(
        _clientLabelPluralMeta,
        clientLabelPlural.isAcceptableOrUnknown(
          data['client_label_plural']!,
          _clientLabelPluralMeta,
        ),
      );
    }
    if (data.containsKey('client_label_singular')) {
      context.handle(
        _clientLabelSingularMeta,
        clientLabelSingular.isAcceptableOrUnknown(
          data['client_label_singular']!,
          _clientLabelSingularMeta,
        ),
      );
    }
    if (data.containsKey('services_json')) {
      context.handle(
        _servicesJsonMeta,
        servicesJson.isAcceptableOrUnknown(
          data['services_json']!,
          _servicesJsonMeta,
        ),
      );
    }
    if (data.containsKey('schedule_json')) {
      context.handle(
        _scheduleJsonMeta,
        scheduleJson.isAcceptableOrUnknown(
          data['schedule_json']!,
          _scheduleJsonMeta,
        ),
      );
    }
    if (data.containsKey('non_working_periods_json')) {
      context.handle(
        _nonWorkingPeriodsJsonMeta,
        nonWorkingPeriodsJson.isAcceptableOrUnknown(
          data['non_working_periods_json']!,
          _nonWorkingPeriodsJsonMeta,
        ),
      );
    }
    if (data.containsKey('multi_worker_enabled')) {
      context.handle(
        _multiWorkerEnabledMeta,
        multiWorkerEnabled.isAcceptableOrUnknown(
          data['multi_worker_enabled']!,
          _multiWorkerEnabledMeta,
        ),
      );
    }
    if (data.containsKey('workers_json')) {
      context.handle(
        _workersJsonMeta,
        workersJson.isAcceptableOrUnknown(
          data['workers_json']!,
          _workersJsonMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AppSettingsRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingsRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      clientLabelPlural: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_label_plural'],
      )!,
      clientLabelSingular: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_label_singular'],
      )!,
      servicesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}services_json'],
      )!,
      scheduleJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}schedule_json'],
      )!,
      nonWorkingPeriodsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}non_working_periods_json'],
      )!,
      multiWorkerEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}multi_worker_enabled'],
      )!,
      workersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workers_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingsRecord extends DataClass
    implements Insertable<AppSettingsRecord> {
  final int id;
  final String clientLabelPlural;
  final String clientLabelSingular;
  final String servicesJson;
  final String scheduleJson;
  final String nonWorkingPeriodsJson;
  final bool multiWorkerEnabled;
  final String workersJson;
  final DateTime updatedAt;
  const AppSettingsRecord({
    required this.id,
    required this.clientLabelPlural,
    required this.clientLabelSingular,
    required this.servicesJson,
    required this.scheduleJson,
    required this.nonWorkingPeriodsJson,
    required this.multiWorkerEnabled,
    required this.workersJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_label_plural'] = Variable<String>(clientLabelPlural);
    map['client_label_singular'] = Variable<String>(clientLabelSingular);
    map['services_json'] = Variable<String>(servicesJson);
    map['schedule_json'] = Variable<String>(scheduleJson);
    map['non_working_periods_json'] = Variable<String>(nonWorkingPeriodsJson);
    map['multi_worker_enabled'] = Variable<bool>(multiWorkerEnabled);
    map['workers_json'] = Variable<String>(workersJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(
      id: Value(id),
      clientLabelPlural: Value(clientLabelPlural),
      clientLabelSingular: Value(clientLabelSingular),
      servicesJson: Value(servicesJson),
      scheduleJson: Value(scheduleJson),
      nonWorkingPeriodsJson: Value(nonWorkingPeriodsJson),
      multiWorkerEnabled: Value(multiWorkerEnabled),
      workersJson: Value(workersJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory AppSettingsRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingsRecord(
      id: serializer.fromJson<int>(json['id']),
      clientLabelPlural: serializer.fromJson<String>(json['clientLabelPlural']),
      clientLabelSingular: serializer.fromJson<String>(
        json['clientLabelSingular'],
      ),
      servicesJson: serializer.fromJson<String>(json['servicesJson']),
      scheduleJson: serializer.fromJson<String>(json['scheduleJson']),
      nonWorkingPeriodsJson: serializer.fromJson<String>(
        json['nonWorkingPeriodsJson'],
      ),
      multiWorkerEnabled: serializer.fromJson<bool>(json['multiWorkerEnabled']),
      workersJson: serializer.fromJson<String>(json['workersJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientLabelPlural': serializer.toJson<String>(clientLabelPlural),
      'clientLabelSingular': serializer.toJson<String>(clientLabelSingular),
      'servicesJson': serializer.toJson<String>(servicesJson),
      'scheduleJson': serializer.toJson<String>(scheduleJson),
      'nonWorkingPeriodsJson': serializer.toJson<String>(nonWorkingPeriodsJson),
      'multiWorkerEnabled': serializer.toJson<bool>(multiWorkerEnabled),
      'workersJson': serializer.toJson<String>(workersJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  AppSettingsRecord copyWith({
    int? id,
    String? clientLabelPlural,
    String? clientLabelSingular,
    String? servicesJson,
    String? scheduleJson,
    String? nonWorkingPeriodsJson,
    bool? multiWorkerEnabled,
    String? workersJson,
    DateTime? updatedAt,
  }) => AppSettingsRecord(
    id: id ?? this.id,
    clientLabelPlural: clientLabelPlural ?? this.clientLabelPlural,
    clientLabelSingular: clientLabelSingular ?? this.clientLabelSingular,
    servicesJson: servicesJson ?? this.servicesJson,
    scheduleJson: scheduleJson ?? this.scheduleJson,
    nonWorkingPeriodsJson: nonWorkingPeriodsJson ?? this.nonWorkingPeriodsJson,
    multiWorkerEnabled: multiWorkerEnabled ?? this.multiWorkerEnabled,
    workersJson: workersJson ?? this.workersJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AppSettingsRecord copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingsRecord(
      id: data.id.present ? data.id.value : this.id,
      clientLabelPlural: data.clientLabelPlural.present
          ? data.clientLabelPlural.value
          : this.clientLabelPlural,
      clientLabelSingular: data.clientLabelSingular.present
          ? data.clientLabelSingular.value
          : this.clientLabelSingular,
      servicesJson: data.servicesJson.present
          ? data.servicesJson.value
          : this.servicesJson,
      scheduleJson: data.scheduleJson.present
          ? data.scheduleJson.value
          : this.scheduleJson,
      nonWorkingPeriodsJson: data.nonWorkingPeriodsJson.present
          ? data.nonWorkingPeriodsJson.value
          : this.nonWorkingPeriodsJson,
      multiWorkerEnabled: data.multiWorkerEnabled.present
          ? data.multiWorkerEnabled.value
          : this.multiWorkerEnabled,
      workersJson: data.workersJson.present
          ? data.workersJson.value
          : this.workersJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsRecord(')
          ..write('id: $id, ')
          ..write('clientLabelPlural: $clientLabelPlural, ')
          ..write('clientLabelSingular: $clientLabelSingular, ')
          ..write('servicesJson: $servicesJson, ')
          ..write('scheduleJson: $scheduleJson, ')
          ..write('nonWorkingPeriodsJson: $nonWorkingPeriodsJson, ')
          ..write('multiWorkerEnabled: $multiWorkerEnabled, ')
          ..write('workersJson: $workersJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    clientLabelPlural,
    clientLabelSingular,
    servicesJson,
    scheduleJson,
    nonWorkingPeriodsJson,
    multiWorkerEnabled,
    workersJson,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingsRecord &&
          other.id == this.id &&
          other.clientLabelPlural == this.clientLabelPlural &&
          other.clientLabelSingular == this.clientLabelSingular &&
          other.servicesJson == this.servicesJson &&
          other.scheduleJson == this.scheduleJson &&
          other.nonWorkingPeriodsJson == this.nonWorkingPeriodsJson &&
          other.multiWorkerEnabled == this.multiWorkerEnabled &&
          other.workersJson == this.workersJson &&
          other.updatedAt == this.updatedAt);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingsRecord> {
  final Value<int> id;
  final Value<String> clientLabelPlural;
  final Value<String> clientLabelSingular;
  final Value<String> servicesJson;
  final Value<String> scheduleJson;
  final Value<String> nonWorkingPeriodsJson;
  final Value<bool> multiWorkerEnabled;
  final Value<String> workersJson;
  final Value<DateTime> updatedAt;
  const AppSettingsCompanion({
    this.id = const Value.absent(),
    this.clientLabelPlural = const Value.absent(),
    this.clientLabelSingular = const Value.absent(),
    this.servicesJson = const Value.absent(),
    this.scheduleJson = const Value.absent(),
    this.nonWorkingPeriodsJson = const Value.absent(),
    this.multiWorkerEnabled = const Value.absent(),
    this.workersJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    this.id = const Value.absent(),
    this.clientLabelPlural = const Value.absent(),
    this.clientLabelSingular = const Value.absent(),
    this.servicesJson = const Value.absent(),
    this.scheduleJson = const Value.absent(),
    this.nonWorkingPeriodsJson = const Value.absent(),
    this.multiWorkerEnabled = const Value.absent(),
    this.workersJson = const Value.absent(),
    required DateTime updatedAt,
  }) : updatedAt = Value(updatedAt);
  static Insertable<AppSettingsRecord> custom({
    Expression<int>? id,
    Expression<String>? clientLabelPlural,
    Expression<String>? clientLabelSingular,
    Expression<String>? servicesJson,
    Expression<String>? scheduleJson,
    Expression<String>? nonWorkingPeriodsJson,
    Expression<bool>? multiWorkerEnabled,
    Expression<String>? workersJson,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientLabelPlural != null) 'client_label_plural': clientLabelPlural,
      if (clientLabelSingular != null)
        'client_label_singular': clientLabelSingular,
      if (servicesJson != null) 'services_json': servicesJson,
      if (scheduleJson != null) 'schedule_json': scheduleJson,
      if (nonWorkingPeriodsJson != null)
        'non_working_periods_json': nonWorkingPeriodsJson,
      if (multiWorkerEnabled != null)
        'multi_worker_enabled': multiWorkerEnabled,
      if (workersJson != null) 'workers_json': workersJson,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  AppSettingsCompanion copyWith({
    Value<int>? id,
    Value<String>? clientLabelPlural,
    Value<String>? clientLabelSingular,
    Value<String>? servicesJson,
    Value<String>? scheduleJson,
    Value<String>? nonWorkingPeriodsJson,
    Value<bool>? multiWorkerEnabled,
    Value<String>? workersJson,
    Value<DateTime>? updatedAt,
  }) {
    return AppSettingsCompanion(
      id: id ?? this.id,
      clientLabelPlural: clientLabelPlural ?? this.clientLabelPlural,
      clientLabelSingular: clientLabelSingular ?? this.clientLabelSingular,
      servicesJson: servicesJson ?? this.servicesJson,
      scheduleJson: scheduleJson ?? this.scheduleJson,
      nonWorkingPeriodsJson:
          nonWorkingPeriodsJson ?? this.nonWorkingPeriodsJson,
      multiWorkerEnabled: multiWorkerEnabled ?? this.multiWorkerEnabled,
      workersJson: workersJson ?? this.workersJson,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientLabelPlural.present) {
      map['client_label_plural'] = Variable<String>(clientLabelPlural.value);
    }
    if (clientLabelSingular.present) {
      map['client_label_singular'] = Variable<String>(
        clientLabelSingular.value,
      );
    }
    if (servicesJson.present) {
      map['services_json'] = Variable<String>(servicesJson.value);
    }
    if (scheduleJson.present) {
      map['schedule_json'] = Variable<String>(scheduleJson.value);
    }
    if (nonWorkingPeriodsJson.present) {
      map['non_working_periods_json'] = Variable<String>(
        nonWorkingPeriodsJson.value,
      );
    }
    if (multiWorkerEnabled.present) {
      map['multi_worker_enabled'] = Variable<bool>(multiWorkerEnabled.value);
    }
    if (workersJson.present) {
      map['workers_json'] = Variable<String>(workersJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('id: $id, ')
          ..write('clientLabelPlural: $clientLabelPlural, ')
          ..write('clientLabelSingular: $clientLabelSingular, ')
          ..write('servicesJson: $servicesJson, ')
          ..write('scheduleJson: $scheduleJson, ')
          ..write('nonWorkingPeriodsJson: $nonWorkingPeriodsJson, ')
          ..write('multiWorkerEnabled: $multiWorkerEnabled, ')
          ..write('workersJson: $workersJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ClientsTable clients = $ClientsTable(this);
  late final $AppointmentsTable appointments = $AppointmentsTable(this);
  late final $SyncMetadataTable syncMetadata = $SyncMetadataTable(this);
  late final $ReminderTemplatesTable reminderTemplates =
      $ReminderTemplatesTable(this);
  late final $ClientAttachmentsTable clientAttachments =
      $ClientAttachmentsTable(this);
  late final $WorkerAttachmentsTable workerAttachments =
      $WorkerAttachmentsTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    clients,
    appointments,
    syncMetadata,
    reminderTemplates,
    clientAttachments,
    workerAttachments,
    appSettings,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'clients',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('appointments', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'clients',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('client_attachments', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ClientsTableCreateCompanionBuilder = ClientsCompanion Function({
  Value<int> id,
  required String syncId,
  Value<String?> googleContactId,
  required String name,
  required String rawPhone,
  required String phoneE164,
  Value<String?> generalNotes,
  Value<String> syncStatus,
  required DateTime lastModified,
});
typedef $$ClientsTableUpdateCompanionBuilder = ClientsCompanion Function({
  Value<int> id,
  Value<String> syncId,
  Value<String?> googleContactId,
  Value<String> name,
  Value<String> rawPhone,
  Value<String> phoneE164,
  Value<String?> generalNotes,
  Value<String> syncStatus,
  Value<DateTime> lastModified,
});

final class $$ClientsTableReferences
    extends BaseReferences<_$AppDatabase, $ClientsTable, Client> {
  $$ClientsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$AppointmentsTable, List<Appointment>>
  _appointmentsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.appointments,
    aliasName: 'clients__id__appointments__client_id',
  );

  $$AppointmentsTableProcessedTableManager get appointmentsRefs {
    final manager = $$AppointmentsTableTableManager(
      $_db,
      $_db.appointments,
    ).filter((f) => f.clientId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_appointmentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ClientAttachmentsTable, List<ClientAttachment>>
  _clientAttachmentsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.clientAttachments,
        aliasName: 'clients__id__client_attachments__client_id',
      );

  $$ClientAttachmentsTableProcessedTableManager get clientAttachmentsRefs {
    final manager = $$ClientAttachmentsTableTableManager(
      $_db,
      $_db.clientAttachments,
    ).filter((f) => f.clientId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _clientAttachmentsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ClientsTableFilterComposer
    extends Composer<_$AppDatabase, $ClientsTable> {
  $$ClientsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get googleContactId => $composableBuilder(
    column: $table.googleContactId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawPhone => $composableBuilder(
    column: $table.rawPhone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phoneE164 => $composableBuilder(
    column: $table.phoneE164,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get generalNotes => $composableBuilder(
    column: $table.generalNotes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> appointmentsRefs(
    Expression<bool> Function($$AppointmentsTableFilterComposer f) f,
  ) {
    final $$AppointmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.appointments,
      getReferencedColumn: (t) => t.clientId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AppointmentsTableFilterComposer(
            $db: $db,
            $table: $db.appointments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> clientAttachmentsRefs(
    Expression<bool> Function($$ClientAttachmentsTableFilterComposer f) f,
  ) {
    final $$ClientAttachmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.clientAttachments,
      getReferencedColumn: (t) => t.clientId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientAttachmentsTableFilterComposer(
            $db: $db,
            $table: $db.clientAttachments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ClientsTableOrderingComposer
    extends Composer<_$AppDatabase, $ClientsTable> {
  $$ClientsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get googleContactId => $composableBuilder(
    column: $table.googleContactId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawPhone => $composableBuilder(
    column: $table.rawPhone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phoneE164 => $composableBuilder(
    column: $table.phoneE164,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get generalNotes => $composableBuilder(
    column: $table.generalNotes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ClientsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ClientsTable> {
  $$ClientsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => column);

  GeneratedColumn<String> get googleContactId => $composableBuilder(
    column: $table.googleContactId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get rawPhone =>
      $composableBuilder(column: $table.rawPhone, builder: (column) => column);

  GeneratedColumn<String> get phoneE164 =>
      $composableBuilder(column: $table.phoneE164, builder: (column) => column);

  GeneratedColumn<String> get generalNotes => $composableBuilder(
    column: $table.generalNotes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => column,
  );

  Expression<T> appointmentsRefs<T extends Object>(
    Expression<T> Function($$AppointmentsTableAnnotationComposer a) f,
  ) {
    final $$AppointmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.appointments,
      getReferencedColumn: (t) => t.clientId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AppointmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.appointments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> clientAttachmentsRefs<T extends Object>(
    Expression<T> Function($$ClientAttachmentsTableAnnotationComposer a) f,
  ) {
    final $$ClientAttachmentsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.clientAttachments,
          getReferencedColumn: (t) => t.clientId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ClientAttachmentsTableAnnotationComposer(
                $db: $db,
                $table: $db.clientAttachments,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ClientsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ClientsTable,
          Client,
          $$ClientsTableFilterComposer,
          $$ClientsTableOrderingComposer,
          $$ClientsTableAnnotationComposer,
          $$ClientsTableCreateCompanionBuilder,
          $$ClientsTableUpdateCompanionBuilder,
          (Client, $$ClientsTableReferences),
          Client,
          PrefetchHooks Function({
            bool appointmentsRefs,
            bool clientAttachmentsRefs,
          })
        > {
  $$ClientsTableTableManager(_$AppDatabase db, $ClientsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ClientsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ClientsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ClientsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> syncId = const Value.absent(),
                Value<String?> googleContactId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> rawPhone = const Value.absent(),
                Value<String> phoneE164 = const Value.absent(),
                Value<String?> generalNotes = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<DateTime> lastModified = const Value.absent(),
              }) => ClientsCompanion(
                id: id,
                syncId: syncId,
                googleContactId: googleContactId,
                name: name,
                rawPhone: rawPhone,
                phoneE164: phoneE164,
                generalNotes: generalNotes,
                syncStatus: syncStatus,
                lastModified: lastModified,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String syncId,
                Value<String?> googleContactId = const Value.absent(),
                required String name,
                required String rawPhone,
                required String phoneE164,
                Value<String?> generalNotes = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                required DateTime lastModified,
              }) => ClientsCompanion.insert(
                id: id,
                syncId: syncId,
                googleContactId: googleContactId,
                name: name,
                rawPhone: rawPhone,
                phoneE164: phoneE164,
                generalNotes: generalNotes,
                syncStatus: syncStatus,
                lastModified: lastModified,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ClientsTable, Client>(table),
                  $$ClientsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({appointmentsRefs = false, clientAttachmentsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (appointmentsRefs) db.appointments,
                    if (clientAttachmentsRefs) db.clientAttachments,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (appointmentsRefs)
                        await $_getPrefetchedDataByColumns<
                          Client,
                          $ClientsTable,
                          Appointment,
                          $AppointmentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ClientsTableReferences
                              ._appointmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ClientsTableReferences(
                                db,
                                table,
                                p0,
                              ).appointmentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'client_id',
                          typedResults: items,
                        ),
                      if (clientAttachmentsRefs)
                        await $_getPrefetchedDataByColumns<
                          Client,
                          $ClientsTable,
                          ClientAttachment,
                          $ClientAttachmentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ClientsTableReferences
                              ._clientAttachmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ClientsTableReferences(
                                db,
                                table,
                                p0,
                              ).clientAttachmentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'client_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ClientsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ClientsTable,
      Client,
      $$ClientsTableFilterComposer,
      $$ClientsTableOrderingComposer,
      $$ClientsTableAnnotationComposer,
      $$ClientsTableCreateCompanionBuilder,
      $$ClientsTableUpdateCompanionBuilder,
      (Client, $$ClientsTableReferences),
      Client,
      PrefetchHooks Function({
        bool appointmentsRefs,
        bool clientAttachmentsRefs,
      })
    >;
typedef $$AppointmentsTableCreateCompanionBuilder =
    AppointmentsCompanion Function({
      Value<int> id,
      required String syncId,
      Value<String?> googleCalendarEventId,
      Value<String?> workerId,
      required int clientId,
      required String title,
      Value<String?> notes,
      required DateTime startTime,
      required DateTime endTime,
      Value<bool> reminderSent,
      Value<String> syncStatus,
      Value<DateTime?> createdAt,
      required DateTime lastModified,
    });
typedef $$AppointmentsTableUpdateCompanionBuilder =
    AppointmentsCompanion Function({
      Value<int> id,
      Value<String> syncId,
      Value<String?> googleCalendarEventId,
      Value<String?> workerId,
      Value<int> clientId,
      Value<String> title,
      Value<String?> notes,
      Value<DateTime> startTime,
      Value<DateTime> endTime,
      Value<bool> reminderSent,
      Value<String> syncStatus,
      Value<DateTime?> createdAt,
      Value<DateTime> lastModified,
    });

final class $$AppointmentsTableReferences
    extends BaseReferences<_$AppDatabase, $AppointmentsTable, Appointment> {
  $$AppointmentsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ClientsTable _clientIdTable(_$AppDatabase db) =>
      db.clients.createAlias('appointments__client_id__clients__id');

  $$ClientsTableProcessedTableManager get clientId {
    final $_column = $_itemColumn<int>('client_id')!;

    final manager = $$ClientsTableTableManager(
      $_db,
      $_db.clients,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_clientIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AppointmentsTableFilterComposer
    extends Composer<_$AppDatabase, $AppointmentsTable> {
  $$AppointmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get googleCalendarEventId => $composableBuilder(
    column: $table.googleCalendarEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workerId => $composableBuilder(
    column: $table.workerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reminderSent => $composableBuilder(
    column: $table.reminderSent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnFilters(column),
  );

  $$ClientsTableFilterComposer get clientId {
    final $$ClientsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clientId,
      referencedTable: $db.clients,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientsTableFilterComposer(
            $db: $db,
            $table: $db.clients,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AppointmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppointmentsTable> {
  $$AppointmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get googleCalendarEventId => $composableBuilder(
    column: $table.googleCalendarEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workerId => $composableBuilder(
    column: $table.workerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reminderSent => $composableBuilder(
    column: $table.reminderSent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnOrderings(column),
  );

  $$ClientsTableOrderingComposer get clientId {
    final $$ClientsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clientId,
      referencedTable: $db.clients,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientsTableOrderingComposer(
            $db: $db,
            $table: $db.clients,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AppointmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppointmentsTable> {
  $$AppointmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => column);

  GeneratedColumn<String> get googleCalendarEventId => $composableBuilder(
    column: $table.googleCalendarEventId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get workerId =>
      $composableBuilder(column: $table.workerId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<DateTime> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<bool> get reminderSent => $composableBuilder(
    column: $table.reminderSent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => column,
  );

  $$ClientsTableAnnotationComposer get clientId {
    final $$ClientsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clientId,
      referencedTable: $db.clients,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientsTableAnnotationComposer(
            $db: $db,
            $table: $db.clients,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AppointmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppointmentsTable,
          Appointment,
          $$AppointmentsTableFilterComposer,
          $$AppointmentsTableOrderingComposer,
          $$AppointmentsTableAnnotationComposer,
          $$AppointmentsTableCreateCompanionBuilder,
          $$AppointmentsTableUpdateCompanionBuilder,
          (Appointment, $$AppointmentsTableReferences),
          Appointment,
          PrefetchHooks Function({bool clientId})
        > {
  $$AppointmentsTableTableManager(_$AppDatabase db, $AppointmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppointmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppointmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppointmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> syncId = const Value.absent(),
                Value<String?> googleCalendarEventId = const Value.absent(),
                Value<String?> workerId = const Value.absent(),
                Value<int> clientId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<DateTime> startTime = const Value.absent(),
                Value<DateTime> endTime = const Value.absent(),
                Value<bool> reminderSent = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                Value<DateTime> lastModified = const Value.absent(),
              }) => AppointmentsCompanion(
                id: id,
                syncId: syncId,
                googleCalendarEventId: googleCalendarEventId,
                workerId: workerId,
                clientId: clientId,
                title: title,
                notes: notes,
                startTime: startTime,
                endTime: endTime,
                reminderSent: reminderSent,
                syncStatus: syncStatus,
                createdAt: createdAt,
                lastModified: lastModified,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String syncId,
                Value<String?> googleCalendarEventId = const Value.absent(),
                Value<String?> workerId = const Value.absent(),
                required int clientId,
                required String title,
                Value<String?> notes = const Value.absent(),
                required DateTime startTime,
                required DateTime endTime,
                Value<bool> reminderSent = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                required DateTime lastModified,
              }) => AppointmentsCompanion.insert(
                id: id,
                syncId: syncId,
                googleCalendarEventId: googleCalendarEventId,
                workerId: workerId,
                clientId: clientId,
                title: title,
                notes: notes,
                startTime: startTime,
                endTime: endTime,
                reminderSent: reminderSent,
                syncStatus: syncStatus,
                createdAt: createdAt,
                lastModified: lastModified,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppointmentsTable, Appointment>(table),
                  $$AppointmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({clientId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (clientId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.clientId,
                        referencedTable: $$AppointmentsTableReferences
                            ._clientIdTable(db),
                        referencedColumn: $$AppointmentsTableReferences
                            ._clientIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AppointmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppointmentsTable,
      Appointment,
      $$AppointmentsTableFilterComposer,
      $$AppointmentsTableOrderingComposer,
      $$AppointmentsTableAnnotationComposer,
      $$AppointmentsTableCreateCompanionBuilder,
      $$AppointmentsTableUpdateCompanionBuilder,
      (Appointment, $$AppointmentsTableReferences),
      Appointment,
      PrefetchHooks Function({bool clientId})
    >;
typedef $$SyncMetadataTableCreateCompanionBuilder =
    SyncMetadataCompanion Function({
      Value<int> id,
      Value<String?> syncToken,
      Value<DateTime?> lastSyncTimestamp,
      Value<String?> lastAccountUid,
      Value<bool> onboardingCompleted,
      Value<bool> autoDownloadUpdates,
      Value<String> themeMode,
      Value<bool> useDynamicColor,
      Value<int> themeSeedColor,
      Value<bool> useAmoledBlack,
      Value<bool> biometricLockEnabled,
      Value<String> biometricConfirmationMode,
      Value<int> biometricLockTimeoutSeconds,
      Value<bool> hideWidgetDetailsWhenLocked,
      Value<bool> supporterBadgeEnabled,
    });
typedef $$SyncMetadataTableUpdateCompanionBuilder =
    SyncMetadataCompanion Function({
      Value<int> id,
      Value<String?> syncToken,
      Value<DateTime?> lastSyncTimestamp,
      Value<String?> lastAccountUid,
      Value<bool> onboardingCompleted,
      Value<bool> autoDownloadUpdates,
      Value<String> themeMode,
      Value<bool> useDynamicColor,
      Value<int> themeSeedColor,
      Value<bool> useAmoledBlack,
      Value<bool> biometricLockEnabled,
      Value<String> biometricConfirmationMode,
      Value<int> biometricLockTimeoutSeconds,
      Value<bool> hideWidgetDetailsWhenLocked,
      Value<bool> supporterBadgeEnabled,
    });

class $$SyncMetadataTableFilterComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncToken => $composableBuilder(
    column: $table.syncToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSyncTimestamp => $composableBuilder(
    column: $table.lastSyncTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastAccountUid => $composableBuilder(
    column: $table.lastAccountUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoDownloadUpdates => $composableBuilder(
    column: $table.autoDownloadUpdates,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get useDynamicColor => $composableBuilder(
    column: $table.useDynamicColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get themeSeedColor => $composableBuilder(
    column: $table.themeSeedColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get useAmoledBlack => $composableBuilder(
    column: $table.useAmoledBlack,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get biometricLockEnabled => $composableBuilder(
    column: $table.biometricLockEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get biometricConfirmationMode => $composableBuilder(
    column: $table.biometricConfirmationMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get biometricLockTimeoutSeconds => $composableBuilder(
    column: $table.biometricLockTimeoutSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hideWidgetDetailsWhenLocked => $composableBuilder(
    column: $table.hideWidgetDetailsWhenLocked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get supporterBadgeEnabled => $composableBuilder(
    column: $table.supporterBadgeEnabled,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncMetadataTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncToken => $composableBuilder(
    column: $table.syncToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSyncTimestamp => $composableBuilder(
    column: $table.lastSyncTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastAccountUid => $composableBuilder(
    column: $table.lastAccountUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoDownloadUpdates => $composableBuilder(
    column: $table.autoDownloadUpdates,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get useDynamicColor => $composableBuilder(
    column: $table.useDynamicColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get themeSeedColor => $composableBuilder(
    column: $table.themeSeedColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get useAmoledBlack => $composableBuilder(
    column: $table.useAmoledBlack,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get biometricLockEnabled => $composableBuilder(
    column: $table.biometricLockEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get biometricConfirmationMode => $composableBuilder(
    column: $table.biometricConfirmationMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get biometricLockTimeoutSeconds => $composableBuilder(
    column: $table.biometricLockTimeoutSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hideWidgetDetailsWhenLocked => $composableBuilder(
    column: $table.hideWidgetDetailsWhenLocked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get supporterBadgeEnabled => $composableBuilder(
    column: $table.supporterBadgeEnabled,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncMetadataTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncToken =>
      $composableBuilder(column: $table.syncToken, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncTimestamp => $composableBuilder(
    column: $table.lastSyncTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastAccountUid => $composableBuilder(
    column: $table.lastAccountUid,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get autoDownloadUpdates => $composableBuilder(
    column: $table.autoDownloadUpdates,
    builder: (column) => column,
  );

  GeneratedColumn<String> get themeMode =>
      $composableBuilder(column: $table.themeMode, builder: (column) => column);

  GeneratedColumn<bool> get useDynamicColor => $composableBuilder(
    column: $table.useDynamicColor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get themeSeedColor => $composableBuilder(
    column: $table.themeSeedColor,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get useAmoledBlack => $composableBuilder(
    column: $table.useAmoledBlack,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get biometricLockEnabled => $composableBuilder(
    column: $table.biometricLockEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get biometricConfirmationMode => $composableBuilder(
    column: $table.biometricConfirmationMode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get biometricLockTimeoutSeconds => $composableBuilder(
    column: $table.biometricLockTimeoutSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hideWidgetDetailsWhenLocked => $composableBuilder(
    column: $table.hideWidgetDetailsWhenLocked,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get supporterBadgeEnabled => $composableBuilder(
    column: $table.supporterBadgeEnabled,
    builder: (column) => column,
  );
}

class $$SyncMetadataTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncMetadataTable,
          SyncMetadataRecord,
          $$SyncMetadataTableFilterComposer,
          $$SyncMetadataTableOrderingComposer,
          $$SyncMetadataTableAnnotationComposer,
          $$SyncMetadataTableCreateCompanionBuilder,
          $$SyncMetadataTableUpdateCompanionBuilder,
          (
            SyncMetadataRecord,
            BaseReferences<
              _$AppDatabase,
              $SyncMetadataTable,
              SyncMetadataRecord
            >,
          ),
          SyncMetadataRecord,
          PrefetchHooks Function()
        > {
  $$SyncMetadataTableTableManager(_$AppDatabase db, $SyncMetadataTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> syncToken = const Value.absent(),
                Value<DateTime?> lastSyncTimestamp = const Value.absent(),
                Value<String?> lastAccountUid = const Value.absent(),
                Value<bool> onboardingCompleted = const Value.absent(),
                Value<bool> autoDownloadUpdates = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
                Value<bool> useDynamicColor = const Value.absent(),
                Value<int> themeSeedColor = const Value.absent(),
                Value<bool> useAmoledBlack = const Value.absent(),
                Value<bool> biometricLockEnabled = const Value.absent(),
                Value<String> biometricConfirmationMode = const Value.absent(),
                Value<int> biometricLockTimeoutSeconds = const Value.absent(),
                Value<bool> hideWidgetDetailsWhenLocked = const Value.absent(),
                Value<bool> supporterBadgeEnabled = const Value.absent(),
              }) => SyncMetadataCompanion(
                id: id,
                syncToken: syncToken,
                lastSyncTimestamp: lastSyncTimestamp,
                lastAccountUid: lastAccountUid,
                onboardingCompleted: onboardingCompleted,
                autoDownloadUpdates: autoDownloadUpdates,
                themeMode: themeMode,
                useDynamicColor: useDynamicColor,
                themeSeedColor: themeSeedColor,
                useAmoledBlack: useAmoledBlack,
                biometricLockEnabled: biometricLockEnabled,
                biometricConfirmationMode: biometricConfirmationMode,
                biometricLockTimeoutSeconds: biometricLockTimeoutSeconds,
                hideWidgetDetailsWhenLocked: hideWidgetDetailsWhenLocked,
                supporterBadgeEnabled: supporterBadgeEnabled,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> syncToken = const Value.absent(),
                Value<DateTime?> lastSyncTimestamp = const Value.absent(),
                Value<String?> lastAccountUid = const Value.absent(),
                Value<bool> onboardingCompleted = const Value.absent(),
                Value<bool> autoDownloadUpdates = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
                Value<bool> useDynamicColor = const Value.absent(),
                Value<int> themeSeedColor = const Value.absent(),
                Value<bool> useAmoledBlack = const Value.absent(),
                Value<bool> biometricLockEnabled = const Value.absent(),
                Value<String> biometricConfirmationMode = const Value.absent(),
                Value<int> biometricLockTimeoutSeconds = const Value.absent(),
                Value<bool> hideWidgetDetailsWhenLocked = const Value.absent(),
                Value<bool> supporterBadgeEnabled = const Value.absent(),
              }) => SyncMetadataCompanion.insert(
                id: id,
                syncToken: syncToken,
                lastSyncTimestamp: lastSyncTimestamp,
                lastAccountUid: lastAccountUid,
                onboardingCompleted: onboardingCompleted,
                autoDownloadUpdates: autoDownloadUpdates,
                themeMode: themeMode,
                useDynamicColor: useDynamicColor,
                themeSeedColor: themeSeedColor,
                useAmoledBlack: useAmoledBlack,
                biometricLockEnabled: biometricLockEnabled,
                biometricConfirmationMode: biometricConfirmationMode,
                biometricLockTimeoutSeconds: biometricLockTimeoutSeconds,
                hideWidgetDetailsWhenLocked: hideWidgetDetailsWhenLocked,
                supporterBadgeEnabled: supporterBadgeEnabled,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncMetadataTable, SyncMetadataRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncMetadataTable,
                    SyncMetadataRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncMetadataTable,
      SyncMetadataRecord,
      $$SyncMetadataTableFilterComposer,
      $$SyncMetadataTableOrderingComposer,
      $$SyncMetadataTableAnnotationComposer,
      $$SyncMetadataTableCreateCompanionBuilder,
      $$SyncMetadataTableUpdateCompanionBuilder,
      (
        SyncMetadataRecord,
        BaseReferences<_$AppDatabase, $SyncMetadataTable, SyncMetadataRecord>,
      ),
      SyncMetadataRecord,
      PrefetchHooks Function()
    >;
typedef $$ReminderTemplatesTableCreateCompanionBuilder =
    ReminderTemplatesCompanion Function({
      required String id,
      required String name,
      required String body,
      Value<bool> isDefault,
      Value<bool> deleted,
      Value<int> sortOrder,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$ReminderTemplatesTableUpdateCompanionBuilder =
    ReminderTemplatesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> body,
      Value<bool> isDefault,
      Value<bool> deleted,
      Value<int> sortOrder,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$ReminderTemplatesTableFilterComposer
    extends Composer<_$AppDatabase, $ReminderTemplatesTable> {
  $$ReminderTemplatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReminderTemplatesTableOrderingComposer
    extends Composer<_$AppDatabase, $ReminderTemplatesTable> {
  $$ReminderTemplatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReminderTemplatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReminderTemplatesTable> {
  $$ReminderTemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ReminderTemplatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReminderTemplatesTable,
          ReminderTemplate,
          $$ReminderTemplatesTableFilterComposer,
          $$ReminderTemplatesTableOrderingComposer,
          $$ReminderTemplatesTableAnnotationComposer,
          $$ReminderTemplatesTableCreateCompanionBuilder,
          $$ReminderTemplatesTableUpdateCompanionBuilder,
          (
            ReminderTemplate,
            BaseReferences<
              _$AppDatabase,
              $ReminderTemplatesTable,
              ReminderTemplate
            >,
          ),
          ReminderTemplate,
          PrefetchHooks Function()
        > {
  $$ReminderTemplatesTableTableManager(
    _$AppDatabase db,
    $ReminderTemplatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReminderTemplatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReminderTemplatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReminderTemplatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReminderTemplatesCompanion(
                id: id,
                name: name,
                body: body,
                isDefault: isDefault,
                deleted: deleted,
                sortOrder: sortOrder,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String body,
                Value<bool> isDefault = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ReminderTemplatesCompanion.insert(
                id: id,
                name: name,
                body: body,
                isDefault: isDefault,
                deleted: deleted,
                sortOrder: sortOrder,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReminderTemplatesTable, ReminderTemplate>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ReminderTemplatesTable,
                    ReminderTemplate
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReminderTemplatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReminderTemplatesTable,
      ReminderTemplate,
      $$ReminderTemplatesTableFilterComposer,
      $$ReminderTemplatesTableOrderingComposer,
      $$ReminderTemplatesTableAnnotationComposer,
      $$ReminderTemplatesTableCreateCompanionBuilder,
      $$ReminderTemplatesTableUpdateCompanionBuilder,
      (
        ReminderTemplate,
        BaseReferences<
          _$AppDatabase,
          $ReminderTemplatesTable,
          ReminderTemplate
        >,
      ),
      ReminderTemplate,
      PrefetchHooks Function()
    >;
typedef $$ClientAttachmentsTableCreateCompanionBuilder =
    ClientAttachmentsCompanion Function({
      Value<int> id,
      required String syncId,
      required int clientId,
      required String fileName,
      required String mimeType,
      Value<int> sizeBytes,
      Value<String?> localPath,
      Value<String?> driveFileId,
      Value<String> syncStatus,
      required DateTime createdAt,
      required DateTime lastModified,
    });
typedef $$ClientAttachmentsTableUpdateCompanionBuilder =
    ClientAttachmentsCompanion Function({
      Value<int> id,
      Value<String> syncId,
      Value<int> clientId,
      Value<String> fileName,
      Value<String> mimeType,
      Value<int> sizeBytes,
      Value<String?> localPath,
      Value<String?> driveFileId,
      Value<String> syncStatus,
      Value<DateTime> createdAt,
      Value<DateTime> lastModified,
    });

final class $$ClientAttachmentsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ClientAttachmentsTable,
          ClientAttachment
        > {
  $$ClientAttachmentsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ClientsTable _clientIdTable(_$AppDatabase db) =>
      db.clients.createAlias('client_attachments__client_id__clients__id');

  $$ClientsTableProcessedTableManager get clientId {
    final $_column = $_itemColumn<int>('client_id')!;

    final manager = $$ClientsTableTableManager(
      $_db,
      $_db.clients,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_clientIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ClientAttachmentsTableFilterComposer
    extends Composer<_$AppDatabase, $ClientAttachmentsTable> {
  $$ClientAttachmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnFilters(column),
  );

  $$ClientsTableFilterComposer get clientId {
    final $$ClientsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clientId,
      referencedTable: $db.clients,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientsTableFilterComposer(
            $db: $db,
            $table: $db.clients,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ClientAttachmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $ClientAttachmentsTable> {
  $$ClientAttachmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnOrderings(column),
  );

  $$ClientsTableOrderingComposer get clientId {
    final $$ClientsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clientId,
      referencedTable: $db.clients,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientsTableOrderingComposer(
            $db: $db,
            $table: $db.clients,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ClientAttachmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ClientAttachmentsTable> {
  $$ClientAttachmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => column,
  );

  $$ClientsTableAnnotationComposer get clientId {
    final $$ClientsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.clientId,
      referencedTable: $db.clients,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ClientsTableAnnotationComposer(
            $db: $db,
            $table: $db.clients,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ClientAttachmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ClientAttachmentsTable,
          ClientAttachment,
          $$ClientAttachmentsTableFilterComposer,
          $$ClientAttachmentsTableOrderingComposer,
          $$ClientAttachmentsTableAnnotationComposer,
          $$ClientAttachmentsTableCreateCompanionBuilder,
          $$ClientAttachmentsTableUpdateCompanionBuilder,
          (ClientAttachment, $$ClientAttachmentsTableReferences),
          ClientAttachment,
          PrefetchHooks Function({bool clientId})
        > {
  $$ClientAttachmentsTableTableManager(
    _$AppDatabase db,
    $ClientAttachmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ClientAttachmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ClientAttachmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ClientAttachmentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> syncId = const Value.absent(),
                Value<int> clientId = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> driveFileId = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> lastModified = const Value.absent(),
              }) => ClientAttachmentsCompanion(
                id: id,
                syncId: syncId,
                clientId: clientId,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                localPath: localPath,
                driveFileId: driveFileId,
                syncStatus: syncStatus,
                createdAt: createdAt,
                lastModified: lastModified,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String syncId,
                required int clientId,
                required String fileName,
                required String mimeType,
                Value<int> sizeBytes = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> driveFileId = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                required DateTime createdAt,
                required DateTime lastModified,
              }) => ClientAttachmentsCompanion.insert(
                id: id,
                syncId: syncId,
                clientId: clientId,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                localPath: localPath,
                driveFileId: driveFileId,
                syncStatus: syncStatus,
                createdAt: createdAt,
                lastModified: lastModified,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ClientAttachmentsTable, ClientAttachment>(table),
                  $$ClientAttachmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({clientId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (clientId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.clientId,
                        referencedTable: $$ClientAttachmentsTableReferences
                            ._clientIdTable(db),
                        referencedColumn: $$ClientAttachmentsTableReferences
                            ._clientIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ClientAttachmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ClientAttachmentsTable,
      ClientAttachment,
      $$ClientAttachmentsTableFilterComposer,
      $$ClientAttachmentsTableOrderingComposer,
      $$ClientAttachmentsTableAnnotationComposer,
      $$ClientAttachmentsTableCreateCompanionBuilder,
      $$ClientAttachmentsTableUpdateCompanionBuilder,
      (ClientAttachment, $$ClientAttachmentsTableReferences),
      ClientAttachment,
      PrefetchHooks Function({bool clientId})
    >;
typedef $$WorkerAttachmentsTableCreateCompanionBuilder =
    WorkerAttachmentsCompanion Function({
      Value<int> id,
      required String syncId,
      required String workerId,
      required String fileName,
      required String mimeType,
      Value<int> sizeBytes,
      Value<String?> localPath,
      Value<String?> driveFileId,
      Value<String> syncStatus,
      required DateTime createdAt,
      required DateTime lastModified,
    });
typedef $$WorkerAttachmentsTableUpdateCompanionBuilder =
    WorkerAttachmentsCompanion Function({
      Value<int> id,
      Value<String> syncId,
      Value<String> workerId,
      Value<String> fileName,
      Value<String> mimeType,
      Value<int> sizeBytes,
      Value<String?> localPath,
      Value<String?> driveFileId,
      Value<String> syncStatus,
      Value<DateTime> createdAt,
      Value<DateTime> lastModified,
    });

class $$WorkerAttachmentsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkerAttachmentsTable> {
  $$WorkerAttachmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workerId => $composableBuilder(
    column: $table.workerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkerAttachmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkerAttachmentsTable> {
  $$WorkerAttachmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workerId => $composableBuilder(
    column: $table.workerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkerAttachmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkerAttachmentsTable> {
  $$WorkerAttachmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => column);

  GeneratedColumn<String> get workerId =>
      $composableBuilder(column: $table.workerId, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastModified => $composableBuilder(
    column: $table.lastModified,
    builder: (column) => column,
  );
}

class $$WorkerAttachmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkerAttachmentsTable,
          WorkerAttachment,
          $$WorkerAttachmentsTableFilterComposer,
          $$WorkerAttachmentsTableOrderingComposer,
          $$WorkerAttachmentsTableAnnotationComposer,
          $$WorkerAttachmentsTableCreateCompanionBuilder,
          $$WorkerAttachmentsTableUpdateCompanionBuilder,
          (
            WorkerAttachment,
            BaseReferences<
              _$AppDatabase,
              $WorkerAttachmentsTable,
              WorkerAttachment
            >,
          ),
          WorkerAttachment,
          PrefetchHooks Function()
        > {
  $$WorkerAttachmentsTableTableManager(
    _$AppDatabase db,
    $WorkerAttachmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkerAttachmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkerAttachmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkerAttachmentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> syncId = const Value.absent(),
                Value<String> workerId = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> driveFileId = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> lastModified = const Value.absent(),
              }) => WorkerAttachmentsCompanion(
                id: id,
                syncId: syncId,
                workerId: workerId,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                localPath: localPath,
                driveFileId: driveFileId,
                syncStatus: syncStatus,
                createdAt: createdAt,
                lastModified: lastModified,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String syncId,
                required String workerId,
                required String fileName,
                required String mimeType,
                Value<int> sizeBytes = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> driveFileId = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                required DateTime createdAt,
                required DateTime lastModified,
              }) => WorkerAttachmentsCompanion.insert(
                id: id,
                syncId: syncId,
                workerId: workerId,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                localPath: localPath,
                driveFileId: driveFileId,
                syncStatus: syncStatus,
                createdAt: createdAt,
                lastModified: lastModified,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkerAttachmentsTable, WorkerAttachment>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $WorkerAttachmentsTable,
                    WorkerAttachment
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkerAttachmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkerAttachmentsTable,
      WorkerAttachment,
      $$WorkerAttachmentsTableFilterComposer,
      $$WorkerAttachmentsTableOrderingComposer,
      $$WorkerAttachmentsTableAnnotationComposer,
      $$WorkerAttachmentsTableCreateCompanionBuilder,
      $$WorkerAttachmentsTableUpdateCompanionBuilder,
      (
        WorkerAttachment,
        BaseReferences<
          _$AppDatabase,
          $WorkerAttachmentsTable,
          WorkerAttachment
        >,
      ),
      WorkerAttachment,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<int> id,
      Value<String> clientLabelPlural,
      Value<String> clientLabelSingular,
      Value<String> servicesJson,
      Value<String> scheduleJson,
      Value<String> nonWorkingPeriodsJson,
      Value<bool> multiWorkerEnabled,
      Value<String> workersJson,
      required DateTime updatedAt,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<int> id,
      Value<String> clientLabelPlural,
      Value<String> clientLabelSingular,
      Value<String> servicesJson,
      Value<String> scheduleJson,
      Value<String> nonWorkingPeriodsJson,
      Value<bool> multiWorkerEnabled,
      Value<String> workersJson,
      Value<DateTime> updatedAt,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientLabelPlural => $composableBuilder(
    column: $table.clientLabelPlural,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientLabelSingular => $composableBuilder(
    column: $table.clientLabelSingular,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get servicesJson => $composableBuilder(
    column: $table.servicesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scheduleJson => $composableBuilder(
    column: $table.scheduleJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nonWorkingPeriodsJson => $composableBuilder(
    column: $table.nonWorkingPeriodsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get multiWorkerEnabled => $composableBuilder(
    column: $table.multiWorkerEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workersJson => $composableBuilder(
    column: $table.workersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientLabelPlural => $composableBuilder(
    column: $table.clientLabelPlural,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientLabelSingular => $composableBuilder(
    column: $table.clientLabelSingular,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get servicesJson => $composableBuilder(
    column: $table.servicesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scheduleJson => $composableBuilder(
    column: $table.scheduleJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nonWorkingPeriodsJson => $composableBuilder(
    column: $table.nonWorkingPeriodsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get multiWorkerEnabled => $composableBuilder(
    column: $table.multiWorkerEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workersJson => $composableBuilder(
    column: $table.workersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientLabelPlural => $composableBuilder(
    column: $table.clientLabelPlural,
    builder: (column) => column,
  );

  GeneratedColumn<String> get clientLabelSingular => $composableBuilder(
    column: $table.clientLabelSingular,
    builder: (column) => column,
  );

  GeneratedColumn<String> get servicesJson => $composableBuilder(
    column: $table.servicesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scheduleJson => $composableBuilder(
    column: $table.scheduleJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nonWorkingPeriodsJson => $composableBuilder(
    column: $table.nonWorkingPeriodsJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get multiWorkerEnabled => $composableBuilder(
    column: $table.multiWorkerEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get workersJson => $composableBuilder(
    column: $table.workersJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSettingsRecord,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingsRecord,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingsRecord>,
          ),
          AppSettingsRecord,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> clientLabelPlural = const Value.absent(),
                Value<String> clientLabelSingular = const Value.absent(),
                Value<String> servicesJson = const Value.absent(),
                Value<String> scheduleJson = const Value.absent(),
                Value<String> nonWorkingPeriodsJson = const Value.absent(),
                Value<bool> multiWorkerEnabled = const Value.absent(),
                Value<String> workersJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => AppSettingsCompanion(
                id: id,
                clientLabelPlural: clientLabelPlural,
                clientLabelSingular: clientLabelSingular,
                servicesJson: servicesJson,
                scheduleJson: scheduleJson,
                nonWorkingPeriodsJson: nonWorkingPeriodsJson,
                multiWorkerEnabled: multiWorkerEnabled,
                workersJson: workersJson,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> clientLabelPlural = const Value.absent(),
                Value<String> clientLabelSingular = const Value.absent(),
                Value<String> servicesJson = const Value.absent(),
                Value<String> scheduleJson = const Value.absent(),
                Value<String> nonWorkingPeriodsJson = const Value.absent(),
                Value<bool> multiWorkerEnabled = const Value.absent(),
                Value<String> workersJson = const Value.absent(),
                required DateTime updatedAt,
              }) => AppSettingsCompanion.insert(
                id: id,
                clientLabelPlural: clientLabelPlural,
                clientLabelSingular: clientLabelSingular,
                servicesJson: servicesJson,
                scheduleJson: scheduleJson,
                nonWorkingPeriodsJson: nonWorkingPeriodsJson,
                multiWorkerEnabled: multiWorkerEnabled,
                workersJson: workersJson,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSettingsRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingsTable,
                    AppSettingsRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSettingsRecord,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingsRecord,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingsRecord>,
      ),
      AppSettingsRecord,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ClientsTableTableManager get clients =>
      $$ClientsTableTableManager(_db, _db.clients);
  $$AppointmentsTableTableManager get appointments =>
      $$AppointmentsTableTableManager(_db, _db.appointments);
  $$SyncMetadataTableTableManager get syncMetadata =>
      $$SyncMetadataTableTableManager(_db, _db.syncMetadata);
  $$ReminderTemplatesTableTableManager get reminderTemplates =>
      $$ReminderTemplatesTableTableManager(_db, _db.reminderTemplates);
  $$ClientAttachmentsTableTableManager get clientAttachments =>
      $$ClientAttachmentsTableTableManager(_db, _db.clientAttachments);
  $$WorkerAttachmentsTableTableManager get workerAttachments =>
      $$WorkerAttachmentsTableTableManager(_db, _db.workerAttachments);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
