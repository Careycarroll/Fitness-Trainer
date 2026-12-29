// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $WorkoutSessionsTable extends WorkoutSessions
    with TableInfo<$WorkoutSessionsTable, WorkoutSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<String> startedAt = GeneratedColumn<String>(
    'started_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<String> completedAt = GeneratedColumn<String>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('custom'),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('planned'),
  );
  static const VerificationMeta _planIdMeta = const VerificationMeta('planId');
  @override
  late final GeneratedColumn<String> planId = GeneratedColumn<String>(
    'plan_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _planSessionIdMeta = const VerificationMeta(
    'planSessionId',
  );
  @override
  late final GeneratedColumn<String> planSessionId = GeneratedColumn<String>(
    'plan_session_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _templateIdMeta = const VerificationMeta(
    'templateId',
  );
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
    'template_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _equipmentProfileIdMeta =
      const VerificationMeta('equipmentProfileId');
  @override
  late final GeneratedColumn<String> equipmentProfileId =
      GeneratedColumn<String>(
        'equipment_profile_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sessionRpeMeta = const VerificationMeta(
    'sessionRpe',
  );
  @override
  late final GeneratedColumn<double> sessionRpe = GeneratedColumn<double>(
    'session_rpe',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bodyweightKgMeta = const VerificationMeta(
    'bodyweightKg',
  );
  @override
  late final GeneratedColumn<double> bodyweightKg = GeneratedColumn<double>(
    'bodyweight_kg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    date,
    startedAt,
    completedAt,
    title,
    source,
    status,
    planId,
    planSessionId,
    templateId,
    equipmentProfileId,
    location,
    sessionRpe,
    bodyweightKg,
    notes,
    updatedAt,
    deviceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('plan_id')) {
      context.handle(
        _planIdMeta,
        planId.isAcceptableOrUnknown(data['plan_id']!, _planIdMeta),
      );
    }
    if (data.containsKey('plan_session_id')) {
      context.handle(
        _planSessionIdMeta,
        planSessionId.isAcceptableOrUnknown(
          data['plan_session_id']!,
          _planSessionIdMeta,
        ),
      );
    }
    if (data.containsKey('template_id')) {
      context.handle(
        _templateIdMeta,
        templateId.isAcceptableOrUnknown(data['template_id']!, _templateIdMeta),
      );
    }
    if (data.containsKey('equipment_profile_id')) {
      context.handle(
        _equipmentProfileIdMeta,
        equipmentProfileId.isAcceptableOrUnknown(
          data['equipment_profile_id']!,
          _equipmentProfileIdMeta,
        ),
      );
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    }
    if (data.containsKey('session_rpe')) {
      context.handle(
        _sessionRpeMeta,
        sessionRpe.isAcceptableOrUnknown(data['session_rpe']!, _sessionRpeMeta),
      );
    }
    if (data.containsKey('bodyweight_kg')) {
      context.handle(
        _bodyweightKgMeta,
        bodyweightKg.isAcceptableOrUnknown(
          data['bodyweight_kg']!,
          _bodyweightKgMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutSession(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      date:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}date'],
          )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}started_at'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completed_at'],
      ),
      title:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}title'],
          )!,
      source:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}source'],
          )!,
      status:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}status'],
          )!,
      planId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan_id'],
      ),
      planSessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan_session_id'],
      ),
      templateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_id'],
      ),
      equipmentProfileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment_profile_id'],
      ),
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      ),
      sessionRpe: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}session_rpe'],
      ),
      bodyweightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}bodyweight_kg'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      updatedAt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}updated_at'],
          )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      ),
    );
  }

  @override
  $WorkoutSessionsTable createAlias(String alias) {
    return $WorkoutSessionsTable(attachedDatabase, alias);
  }
}

class WorkoutSession extends DataClass implements Insertable<WorkoutSession> {
  final String id;
  final String date;
  final String? startedAt;
  final String? completedAt;
  final String title;
  final String source;
  final String status;
  final String? planId;
  final String? planSessionId;
  final String? templateId;
  final String? equipmentProfileId;
  final String? location;
  final double? sessionRpe;
  final double? bodyweightKg;
  final String? notes;
  final String updatedAt;
  final String? deviceId;
  const WorkoutSession({
    required this.id,
    required this.date,
    this.startedAt,
    this.completedAt,
    required this.title,
    required this.source,
    required this.status,
    this.planId,
    this.planSessionId,
    this.templateId,
    this.equipmentProfileId,
    this.location,
    this.sessionRpe,
    this.bodyweightKg,
    this.notes,
    required this.updatedAt,
    this.deviceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || startedAt != null) {
      map['started_at'] = Variable<String>(startedAt);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<String>(completedAt);
    }
    map['title'] = Variable<String>(title);
    map['source'] = Variable<String>(source);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || planId != null) {
      map['plan_id'] = Variable<String>(planId);
    }
    if (!nullToAbsent || planSessionId != null) {
      map['plan_session_id'] = Variable<String>(planSessionId);
    }
    if (!nullToAbsent || templateId != null) {
      map['template_id'] = Variable<String>(templateId);
    }
    if (!nullToAbsent || equipmentProfileId != null) {
      map['equipment_profile_id'] = Variable<String>(equipmentProfileId);
    }
    if (!nullToAbsent || location != null) {
      map['location'] = Variable<String>(location);
    }
    if (!nullToAbsent || sessionRpe != null) {
      map['session_rpe'] = Variable<double>(sessionRpe);
    }
    if (!nullToAbsent || bodyweightKg != null) {
      map['bodyweight_kg'] = Variable<double>(bodyweightKg);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['updated_at'] = Variable<String>(updatedAt);
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    return map;
  }

  WorkoutSessionsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutSessionsCompanion(
      id: Value(id),
      date: Value(date),
      startedAt:
          startedAt == null && nullToAbsent
              ? const Value.absent()
              : Value(startedAt),
      completedAt:
          completedAt == null && nullToAbsent
              ? const Value.absent()
              : Value(completedAt),
      title: Value(title),
      source: Value(source),
      status: Value(status),
      planId:
          planId == null && nullToAbsent ? const Value.absent() : Value(planId),
      planSessionId:
          planSessionId == null && nullToAbsent
              ? const Value.absent()
              : Value(planSessionId),
      templateId:
          templateId == null && nullToAbsent
              ? const Value.absent()
              : Value(templateId),
      equipmentProfileId:
          equipmentProfileId == null && nullToAbsent
              ? const Value.absent()
              : Value(equipmentProfileId),
      location:
          location == null && nullToAbsent
              ? const Value.absent()
              : Value(location),
      sessionRpe:
          sessionRpe == null && nullToAbsent
              ? const Value.absent()
              : Value(sessionRpe),
      bodyweightKg:
          bodyweightKg == null && nullToAbsent
              ? const Value.absent()
              : Value(bodyweightKg),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      updatedAt: Value(updatedAt),
      deviceId:
          deviceId == null && nullToAbsent
              ? const Value.absent()
              : Value(deviceId),
    );
  }

  factory WorkoutSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutSession(
      id: serializer.fromJson<String>(json['id']),
      date: serializer.fromJson<String>(json['date']),
      startedAt: serializer.fromJson<String?>(json['startedAt']),
      completedAt: serializer.fromJson<String?>(json['completedAt']),
      title: serializer.fromJson<String>(json['title']),
      source: serializer.fromJson<String>(json['source']),
      status: serializer.fromJson<String>(json['status']),
      planId: serializer.fromJson<String?>(json['planId']),
      planSessionId: serializer.fromJson<String?>(json['planSessionId']),
      templateId: serializer.fromJson<String?>(json['templateId']),
      equipmentProfileId: serializer.fromJson<String?>(
        json['equipmentProfileId'],
      ),
      location: serializer.fromJson<String?>(json['location']),
      sessionRpe: serializer.fromJson<double?>(json['sessionRpe']),
      bodyweightKg: serializer.fromJson<double?>(json['bodyweightKg']),
      notes: serializer.fromJson<String?>(json['notes']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'date': serializer.toJson<String>(date),
      'startedAt': serializer.toJson<String?>(startedAt),
      'completedAt': serializer.toJson<String?>(completedAt),
      'title': serializer.toJson<String>(title),
      'source': serializer.toJson<String>(source),
      'status': serializer.toJson<String>(status),
      'planId': serializer.toJson<String?>(planId),
      'planSessionId': serializer.toJson<String?>(planSessionId),
      'templateId': serializer.toJson<String?>(templateId),
      'equipmentProfileId': serializer.toJson<String?>(equipmentProfileId),
      'location': serializer.toJson<String?>(location),
      'sessionRpe': serializer.toJson<double?>(sessionRpe),
      'bodyweightKg': serializer.toJson<double?>(bodyweightKg),
      'notes': serializer.toJson<String?>(notes),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'deviceId': serializer.toJson<String?>(deviceId),
    };
  }

  WorkoutSession copyWith({
    String? id,
    String? date,
    Value<String?> startedAt = const Value.absent(),
    Value<String?> completedAt = const Value.absent(),
    String? title,
    String? source,
    String? status,
    Value<String?> planId = const Value.absent(),
    Value<String?> planSessionId = const Value.absent(),
    Value<String?> templateId = const Value.absent(),
    Value<String?> equipmentProfileId = const Value.absent(),
    Value<String?> location = const Value.absent(),
    Value<double?> sessionRpe = const Value.absent(),
    Value<double?> bodyweightKg = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    String? updatedAt,
    Value<String?> deviceId = const Value.absent(),
  }) => WorkoutSession(
    id: id ?? this.id,
    date: date ?? this.date,
    startedAt: startedAt.present ? startedAt.value : this.startedAt,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    title: title ?? this.title,
    source: source ?? this.source,
    status: status ?? this.status,
    planId: planId.present ? planId.value : this.planId,
    planSessionId:
        planSessionId.present ? planSessionId.value : this.planSessionId,
    templateId: templateId.present ? templateId.value : this.templateId,
    equipmentProfileId:
        equipmentProfileId.present
            ? equipmentProfileId.value
            : this.equipmentProfileId,
    location: location.present ? location.value : this.location,
    sessionRpe: sessionRpe.present ? sessionRpe.value : this.sessionRpe,
    bodyweightKg: bodyweightKg.present ? bodyweightKg.value : this.bodyweightKg,
    notes: notes.present ? notes.value : this.notes,
    updatedAt: updatedAt ?? this.updatedAt,
    deviceId: deviceId.present ? deviceId.value : this.deviceId,
  );
  WorkoutSession copyWithCompanion(WorkoutSessionsCompanion data) {
    return WorkoutSession(
      id: data.id.present ? data.id.value : this.id,
      date: data.date.present ? data.date.value : this.date,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      completedAt:
          data.completedAt.present ? data.completedAt.value : this.completedAt,
      title: data.title.present ? data.title.value : this.title,
      source: data.source.present ? data.source.value : this.source,
      status: data.status.present ? data.status.value : this.status,
      planId: data.planId.present ? data.planId.value : this.planId,
      planSessionId:
          data.planSessionId.present
              ? data.planSessionId.value
              : this.planSessionId,
      templateId:
          data.templateId.present ? data.templateId.value : this.templateId,
      equipmentProfileId:
          data.equipmentProfileId.present
              ? data.equipmentProfileId.value
              : this.equipmentProfileId,
      location: data.location.present ? data.location.value : this.location,
      sessionRpe:
          data.sessionRpe.present ? data.sessionRpe.value : this.sessionRpe,
      bodyweightKg:
          data.bodyweightKg.present
              ? data.bodyweightKg.value
              : this.bodyweightKg,
      notes: data.notes.present ? data.notes.value : this.notes,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSession(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('startedAt: $startedAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('title: $title, ')
          ..write('source: $source, ')
          ..write('status: $status, ')
          ..write('planId: $planId, ')
          ..write('planSessionId: $planSessionId, ')
          ..write('templateId: $templateId, ')
          ..write('equipmentProfileId: $equipmentProfileId, ')
          ..write('location: $location, ')
          ..write('sessionRpe: $sessionRpe, ')
          ..write('bodyweightKg: $bodyweightKg, ')
          ..write('notes: $notes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    date,
    startedAt,
    completedAt,
    title,
    source,
    status,
    planId,
    planSessionId,
    templateId,
    equipmentProfileId,
    location,
    sessionRpe,
    bodyweightKg,
    notes,
    updatedAt,
    deviceId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutSession &&
          other.id == this.id &&
          other.date == this.date &&
          other.startedAt == this.startedAt &&
          other.completedAt == this.completedAt &&
          other.title == this.title &&
          other.source == this.source &&
          other.status == this.status &&
          other.planId == this.planId &&
          other.planSessionId == this.planSessionId &&
          other.templateId == this.templateId &&
          other.equipmentProfileId == this.equipmentProfileId &&
          other.location == this.location &&
          other.sessionRpe == this.sessionRpe &&
          other.bodyweightKg == this.bodyweightKg &&
          other.notes == this.notes &&
          other.updatedAt == this.updatedAt &&
          other.deviceId == this.deviceId);
}

class WorkoutSessionsCompanion extends UpdateCompanion<WorkoutSession> {
  final Value<String> id;
  final Value<String> date;
  final Value<String?> startedAt;
  final Value<String?> completedAt;
  final Value<String> title;
  final Value<String> source;
  final Value<String> status;
  final Value<String?> planId;
  final Value<String?> planSessionId;
  final Value<String?> templateId;
  final Value<String?> equipmentProfileId;
  final Value<String?> location;
  final Value<double?> sessionRpe;
  final Value<double?> bodyweightKg;
  final Value<String?> notes;
  final Value<String> updatedAt;
  final Value<String?> deviceId;
  final Value<int> rowid;
  const WorkoutSessionsCompanion({
    this.id = const Value.absent(),
    this.date = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.title = const Value.absent(),
    this.source = const Value.absent(),
    this.status = const Value.absent(),
    this.planId = const Value.absent(),
    this.planSessionId = const Value.absent(),
    this.templateId = const Value.absent(),
    this.equipmentProfileId = const Value.absent(),
    this.location = const Value.absent(),
    this.sessionRpe = const Value.absent(),
    this.bodyweightKg = const Value.absent(),
    this.notes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutSessionsCompanion.insert({
    required String id,
    required String date,
    this.startedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    required String title,
    this.source = const Value.absent(),
    this.status = const Value.absent(),
    this.planId = const Value.absent(),
    this.planSessionId = const Value.absent(),
    this.templateId = const Value.absent(),
    this.equipmentProfileId = const Value.absent(),
    this.location = const Value.absent(),
    this.sessionRpe = const Value.absent(),
    this.bodyweightKg = const Value.absent(),
    this.notes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       date = Value(date),
       title = Value(title);
  static Insertable<WorkoutSession> custom({
    Expression<String>? id,
    Expression<String>? date,
    Expression<String>? startedAt,
    Expression<String>? completedAt,
    Expression<String>? title,
    Expression<String>? source,
    Expression<String>? status,
    Expression<String>? planId,
    Expression<String>? planSessionId,
    Expression<String>? templateId,
    Expression<String>? equipmentProfileId,
    Expression<String>? location,
    Expression<double>? sessionRpe,
    Expression<double>? bodyweightKg,
    Expression<String>? notes,
    Expression<String>? updatedAt,
    Expression<String>? deviceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (date != null) 'date': date,
      if (startedAt != null) 'started_at': startedAt,
      if (completedAt != null) 'completed_at': completedAt,
      if (title != null) 'title': title,
      if (source != null) 'source': source,
      if (status != null) 'status': status,
      if (planId != null) 'plan_id': planId,
      if (planSessionId != null) 'plan_session_id': planSessionId,
      if (templateId != null) 'template_id': templateId,
      if (equipmentProfileId != null)
        'equipment_profile_id': equipmentProfileId,
      if (location != null) 'location': location,
      if (sessionRpe != null) 'session_rpe': sessionRpe,
      if (bodyweightKg != null) 'bodyweight_kg': bodyweightKg,
      if (notes != null) 'notes': notes,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deviceId != null) 'device_id': deviceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutSessionsCompanion copyWith({
    Value<String>? id,
    Value<String>? date,
    Value<String?>? startedAt,
    Value<String?>? completedAt,
    Value<String>? title,
    Value<String>? source,
    Value<String>? status,
    Value<String?>? planId,
    Value<String?>? planSessionId,
    Value<String?>? templateId,
    Value<String?>? equipmentProfileId,
    Value<String?>? location,
    Value<double?>? sessionRpe,
    Value<double?>? bodyweightKg,
    Value<String?>? notes,
    Value<String>? updatedAt,
    Value<String?>? deviceId,
    Value<int>? rowid,
  }) {
    return WorkoutSessionsCompanion(
      id: id ?? this.id,
      date: date ?? this.date,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      title: title ?? this.title,
      source: source ?? this.source,
      status: status ?? this.status,
      planId: planId ?? this.planId,
      planSessionId: planSessionId ?? this.planSessionId,
      templateId: templateId ?? this.templateId,
      equipmentProfileId: equipmentProfileId ?? this.equipmentProfileId,
      location: location ?? this.location,
      sessionRpe: sessionRpe ?? this.sessionRpe,
      bodyweightKg: bodyweightKg ?? this.bodyweightKg,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? this.updatedAt,
      deviceId: deviceId ?? this.deviceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<String>(startedAt.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<String>(completedAt.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (planId.present) {
      map['plan_id'] = Variable<String>(planId.value);
    }
    if (planSessionId.present) {
      map['plan_session_id'] = Variable<String>(planSessionId.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (equipmentProfileId.present) {
      map['equipment_profile_id'] = Variable<String>(equipmentProfileId.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (sessionRpe.present) {
      map['session_rpe'] = Variable<double>(sessionRpe.value);
    }
    if (bodyweightKg.present) {
      map['bodyweight_kg'] = Variable<double>(bodyweightKg.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSessionsCompanion(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('startedAt: $startedAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('title: $title, ')
          ..write('source: $source, ')
          ..write('status: $status, ')
          ..write('planId: $planId, ')
          ..write('planSessionId: $planSessionId, ')
          ..write('templateId: $templateId, ')
          ..write('equipmentProfileId: $equipmentProfileId, ')
          ..write('location: $location, ')
          ..write('sessionRpe: $sessionRpe, ')
          ..write('bodyweightKg: $bodyweightKg, ')
          ..write('notes: $notes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutBlocksTable extends WorkoutBlocks
    with TableInfo<$WorkoutBlocksTable, WorkoutBlock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutBlocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orderIndexMeta = const VerificationMeta(
    'orderIndex',
  );
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
    'order_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _blockTypeMeta = const VerificationMeta(
    'blockType',
  );
  @override
  late final GeneratedColumn<String> blockType = GeneratedColumn<String>(
    'block_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('straight'),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeCapSecMeta = const VerificationMeta(
    'timeCapSec',
  );
  @override
  late final GeneratedColumn<int> timeCapSec = GeneratedColumn<int>(
    'time_cap_sec',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roundsTargetMeta = const VerificationMeta(
    'roundsTarget',
  );
  @override
  late final GeneratedColumn<int> roundsTarget = GeneratedColumn<int>(
    'rounds_target',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roundsCompletedMeta = const VerificationMeta(
    'roundsCompleted',
  );
  @override
  late final GeneratedColumn<int> roundsCompleted = GeneratedColumn<int>(
    'rounds_completed',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _extraRepsMeta = const VerificationMeta(
    'extraReps',
  );
  @override
  late final GeneratedColumn<int> extraReps = GeneratedColumn<int>(
    'extra_reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restBetweenRoundsSecMeta =
      const VerificationMeta('restBetweenRoundsSec');
  @override
  late final GeneratedColumn<int> restBetweenRoundsSec = GeneratedColumn<int>(
    'rest_between_rounds_sec',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    orderIndex,
    blockType,
    title,
    timeCapSec,
    roundsTarget,
    roundsCompleted,
    extraReps,
    durationSec,
    restBetweenRoundsSec,
    notes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_blocks';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutBlock> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
        _orderIndexMeta,
        orderIndex.isAcceptableOrUnknown(data['order_index']!, _orderIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    if (data.containsKey('block_type')) {
      context.handle(
        _blockTypeMeta,
        blockType.isAcceptableOrUnknown(data['block_type']!, _blockTypeMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('time_cap_sec')) {
      context.handle(
        _timeCapSecMeta,
        timeCapSec.isAcceptableOrUnknown(
          data['time_cap_sec']!,
          _timeCapSecMeta,
        ),
      );
    }
    if (data.containsKey('rounds_target')) {
      context.handle(
        _roundsTargetMeta,
        roundsTarget.isAcceptableOrUnknown(
          data['rounds_target']!,
          _roundsTargetMeta,
        ),
      );
    }
    if (data.containsKey('rounds_completed')) {
      context.handle(
        _roundsCompletedMeta,
        roundsCompleted.isAcceptableOrUnknown(
          data['rounds_completed']!,
          _roundsCompletedMeta,
        ),
      );
    }
    if (data.containsKey('extra_reps')) {
      context.handle(
        _extraRepsMeta,
        extraReps.isAcceptableOrUnknown(data['extra_reps']!, _extraRepsMeta),
      );
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    }
    if (data.containsKey('rest_between_rounds_sec')) {
      context.handle(
        _restBetweenRoundsSecMeta,
        restBetweenRoundsSec.isAcceptableOrUnknown(
          data['rest_between_rounds_sec']!,
          _restBetweenRoundsSecMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutBlock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutBlock(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      sessionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}session_id'],
          )!,
      orderIndex:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}order_index'],
          )!,
      blockType:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}block_type'],
          )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      timeCapSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time_cap_sec'],
      ),
      roundsTarget: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rounds_target'],
      ),
      roundsCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rounds_completed'],
      ),
      extraReps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}extra_reps'],
      ),
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      ),
      restBetweenRoundsSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_between_rounds_sec'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
    );
  }

  @override
  $WorkoutBlocksTable createAlias(String alias) {
    return $WorkoutBlocksTable(attachedDatabase, alias);
  }
}

class WorkoutBlock extends DataClass implements Insertable<WorkoutBlock> {
  final String id;
  final String sessionId;
  final int orderIndex;
  final String blockType;
  final String? title;
  final int? timeCapSec;
  final int? roundsTarget;
  final int? roundsCompleted;
  final int? extraReps;
  final int? durationSec;
  final int? restBetweenRoundsSec;
  final String? notes;
  const WorkoutBlock({
    required this.id,
    required this.sessionId,
    required this.orderIndex,
    required this.blockType,
    this.title,
    this.timeCapSec,
    this.roundsTarget,
    this.roundsCompleted,
    this.extraReps,
    this.durationSec,
    this.restBetweenRoundsSec,
    this.notes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    map['order_index'] = Variable<int>(orderIndex);
    map['block_type'] = Variable<String>(blockType);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || timeCapSec != null) {
      map['time_cap_sec'] = Variable<int>(timeCapSec);
    }
    if (!nullToAbsent || roundsTarget != null) {
      map['rounds_target'] = Variable<int>(roundsTarget);
    }
    if (!nullToAbsent || roundsCompleted != null) {
      map['rounds_completed'] = Variable<int>(roundsCompleted);
    }
    if (!nullToAbsent || extraReps != null) {
      map['extra_reps'] = Variable<int>(extraReps);
    }
    if (!nullToAbsent || durationSec != null) {
      map['duration_sec'] = Variable<int>(durationSec);
    }
    if (!nullToAbsent || restBetweenRoundsSec != null) {
      map['rest_between_rounds_sec'] = Variable<int>(restBetweenRoundsSec);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    return map;
  }

  WorkoutBlocksCompanion toCompanion(bool nullToAbsent) {
    return WorkoutBlocksCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      orderIndex: Value(orderIndex),
      blockType: Value(blockType),
      title:
          title == null && nullToAbsent ? const Value.absent() : Value(title),
      timeCapSec:
          timeCapSec == null && nullToAbsent
              ? const Value.absent()
              : Value(timeCapSec),
      roundsTarget:
          roundsTarget == null && nullToAbsent
              ? const Value.absent()
              : Value(roundsTarget),
      roundsCompleted:
          roundsCompleted == null && nullToAbsent
              ? const Value.absent()
              : Value(roundsCompleted),
      extraReps:
          extraReps == null && nullToAbsent
              ? const Value.absent()
              : Value(extraReps),
      durationSec:
          durationSec == null && nullToAbsent
              ? const Value.absent()
              : Value(durationSec),
      restBetweenRoundsSec:
          restBetweenRoundsSec == null && nullToAbsent
              ? const Value.absent()
              : Value(restBetweenRoundsSec),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
    );
  }

  factory WorkoutBlock.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutBlock(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
      blockType: serializer.fromJson<String>(json['blockType']),
      title: serializer.fromJson<String?>(json['title']),
      timeCapSec: serializer.fromJson<int?>(json['timeCapSec']),
      roundsTarget: serializer.fromJson<int?>(json['roundsTarget']),
      roundsCompleted: serializer.fromJson<int?>(json['roundsCompleted']),
      extraReps: serializer.fromJson<int?>(json['extraReps']),
      durationSec: serializer.fromJson<int?>(json['durationSec']),
      restBetweenRoundsSec: serializer.fromJson<int?>(
        json['restBetweenRoundsSec'],
      ),
      notes: serializer.fromJson<String?>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'orderIndex': serializer.toJson<int>(orderIndex),
      'blockType': serializer.toJson<String>(blockType),
      'title': serializer.toJson<String?>(title),
      'timeCapSec': serializer.toJson<int?>(timeCapSec),
      'roundsTarget': serializer.toJson<int?>(roundsTarget),
      'roundsCompleted': serializer.toJson<int?>(roundsCompleted),
      'extraReps': serializer.toJson<int?>(extraReps),
      'durationSec': serializer.toJson<int?>(durationSec),
      'restBetweenRoundsSec': serializer.toJson<int?>(restBetweenRoundsSec),
      'notes': serializer.toJson<String?>(notes),
    };
  }

  WorkoutBlock copyWith({
    String? id,
    String? sessionId,
    int? orderIndex,
    String? blockType,
    Value<String?> title = const Value.absent(),
    Value<int?> timeCapSec = const Value.absent(),
    Value<int?> roundsTarget = const Value.absent(),
    Value<int?> roundsCompleted = const Value.absent(),
    Value<int?> extraReps = const Value.absent(),
    Value<int?> durationSec = const Value.absent(),
    Value<int?> restBetweenRoundsSec = const Value.absent(),
    Value<String?> notes = const Value.absent(),
  }) => WorkoutBlock(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    orderIndex: orderIndex ?? this.orderIndex,
    blockType: blockType ?? this.blockType,
    title: title.present ? title.value : this.title,
    timeCapSec: timeCapSec.present ? timeCapSec.value : this.timeCapSec,
    roundsTarget: roundsTarget.present ? roundsTarget.value : this.roundsTarget,
    roundsCompleted:
        roundsCompleted.present ? roundsCompleted.value : this.roundsCompleted,
    extraReps: extraReps.present ? extraReps.value : this.extraReps,
    durationSec: durationSec.present ? durationSec.value : this.durationSec,
    restBetweenRoundsSec:
        restBetweenRoundsSec.present
            ? restBetweenRoundsSec.value
            : this.restBetweenRoundsSec,
    notes: notes.present ? notes.value : this.notes,
  );
  WorkoutBlock copyWithCompanion(WorkoutBlocksCompanion data) {
    return WorkoutBlock(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      orderIndex:
          data.orderIndex.present ? data.orderIndex.value : this.orderIndex,
      blockType: data.blockType.present ? data.blockType.value : this.blockType,
      title: data.title.present ? data.title.value : this.title,
      timeCapSec:
          data.timeCapSec.present ? data.timeCapSec.value : this.timeCapSec,
      roundsTarget:
          data.roundsTarget.present
              ? data.roundsTarget.value
              : this.roundsTarget,
      roundsCompleted:
          data.roundsCompleted.present
              ? data.roundsCompleted.value
              : this.roundsCompleted,
      extraReps: data.extraReps.present ? data.extraReps.value : this.extraReps,
      durationSec:
          data.durationSec.present ? data.durationSec.value : this.durationSec,
      restBetweenRoundsSec:
          data.restBetweenRoundsSec.present
              ? data.restBetweenRoundsSec.value
              : this.restBetweenRoundsSec,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutBlock(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('blockType: $blockType, ')
          ..write('title: $title, ')
          ..write('timeCapSec: $timeCapSec, ')
          ..write('roundsTarget: $roundsTarget, ')
          ..write('roundsCompleted: $roundsCompleted, ')
          ..write('extraReps: $extraReps, ')
          ..write('durationSec: $durationSec, ')
          ..write('restBetweenRoundsSec: $restBetweenRoundsSec, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    orderIndex,
    blockType,
    title,
    timeCapSec,
    roundsTarget,
    roundsCompleted,
    extraReps,
    durationSec,
    restBetweenRoundsSec,
    notes,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutBlock &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.orderIndex == this.orderIndex &&
          other.blockType == this.blockType &&
          other.title == this.title &&
          other.timeCapSec == this.timeCapSec &&
          other.roundsTarget == this.roundsTarget &&
          other.roundsCompleted == this.roundsCompleted &&
          other.extraReps == this.extraReps &&
          other.durationSec == this.durationSec &&
          other.restBetweenRoundsSec == this.restBetweenRoundsSec &&
          other.notes == this.notes);
}

class WorkoutBlocksCompanion extends UpdateCompanion<WorkoutBlock> {
  final Value<String> id;
  final Value<String> sessionId;
  final Value<int> orderIndex;
  final Value<String> blockType;
  final Value<String?> title;
  final Value<int?> timeCapSec;
  final Value<int?> roundsTarget;
  final Value<int?> roundsCompleted;
  final Value<int?> extraReps;
  final Value<int?> durationSec;
  final Value<int?> restBetweenRoundsSec;
  final Value<String?> notes;
  final Value<int> rowid;
  const WorkoutBlocksCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.blockType = const Value.absent(),
    this.title = const Value.absent(),
    this.timeCapSec = const Value.absent(),
    this.roundsTarget = const Value.absent(),
    this.roundsCompleted = const Value.absent(),
    this.extraReps = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.restBetweenRoundsSec = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutBlocksCompanion.insert({
    required String id,
    required String sessionId,
    required int orderIndex,
    this.blockType = const Value.absent(),
    this.title = const Value.absent(),
    this.timeCapSec = const Value.absent(),
    this.roundsTarget = const Value.absent(),
    this.roundsCompleted = const Value.absent(),
    this.extraReps = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.restBetweenRoundsSec = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sessionId = Value(sessionId),
       orderIndex = Value(orderIndex);
  static Insertable<WorkoutBlock> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<int>? orderIndex,
    Expression<String>? blockType,
    Expression<String>? title,
    Expression<int>? timeCapSec,
    Expression<int>? roundsTarget,
    Expression<int>? roundsCompleted,
    Expression<int>? extraReps,
    Expression<int>? durationSec,
    Expression<int>? restBetweenRoundsSec,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (orderIndex != null) 'order_index': orderIndex,
      if (blockType != null) 'block_type': blockType,
      if (title != null) 'title': title,
      if (timeCapSec != null) 'time_cap_sec': timeCapSec,
      if (roundsTarget != null) 'rounds_target': roundsTarget,
      if (roundsCompleted != null) 'rounds_completed': roundsCompleted,
      if (extraReps != null) 'extra_reps': extraReps,
      if (durationSec != null) 'duration_sec': durationSec,
      if (restBetweenRoundsSec != null)
        'rest_between_rounds_sec': restBetweenRoundsSec,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutBlocksCompanion copyWith({
    Value<String>? id,
    Value<String>? sessionId,
    Value<int>? orderIndex,
    Value<String>? blockType,
    Value<String?>? title,
    Value<int?>? timeCapSec,
    Value<int?>? roundsTarget,
    Value<int?>? roundsCompleted,
    Value<int?>? extraReps,
    Value<int?>? durationSec,
    Value<int?>? restBetweenRoundsSec,
    Value<String?>? notes,
    Value<int>? rowid,
  }) {
    return WorkoutBlocksCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      orderIndex: orderIndex ?? this.orderIndex,
      blockType: blockType ?? this.blockType,
      title: title ?? this.title,
      timeCapSec: timeCapSec ?? this.timeCapSec,
      roundsTarget: roundsTarget ?? this.roundsTarget,
      roundsCompleted: roundsCompleted ?? this.roundsCompleted,
      extraReps: extraReps ?? this.extraReps,
      durationSec: durationSec ?? this.durationSec,
      restBetweenRoundsSec: restBetweenRoundsSec ?? this.restBetweenRoundsSec,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (blockType.present) {
      map['block_type'] = Variable<String>(blockType.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (timeCapSec.present) {
      map['time_cap_sec'] = Variable<int>(timeCapSec.value);
    }
    if (roundsTarget.present) {
      map['rounds_target'] = Variable<int>(roundsTarget.value);
    }
    if (roundsCompleted.present) {
      map['rounds_completed'] = Variable<int>(roundsCompleted.value);
    }
    if (extraReps.present) {
      map['extra_reps'] = Variable<int>(extraReps.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (restBetweenRoundsSec.present) {
      map['rest_between_rounds_sec'] = Variable<int>(
        restBetweenRoundsSec.value,
      );
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutBlocksCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('blockType: $blockType, ')
          ..write('title: $title, ')
          ..write('timeCapSec: $timeCapSec, ')
          ..write('roundsTarget: $roundsTarget, ')
          ..write('roundsCompleted: $roundsCompleted, ')
          ..write('extraReps: $extraReps, ')
          ..write('durationSec: $durationSec, ')
          ..write('restBetweenRoundsSec: $restBetweenRoundsSec, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LoggedSetsTable extends LoggedSets
    with TableInfo<$LoggedSetsTable, LoggedSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LoggedSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _blockIdMeta = const VerificationMeta(
    'blockId',
  );
  @override
  late final GeneratedColumn<String> blockId = GeneratedColumn<String>(
    'block_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orderIndexMeta = const VerificationMeta(
    'orderIndex',
  );
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
    'order_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _setTypeMeta = const VerificationMeta(
    'setType',
  );
  @override
  late final GeneratedColumn<String> setType = GeneratedColumn<String>(
    'set_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('working'),
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
    'weight_kg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repsMeta = const VerificationMeta('reps');
  @override
  late final GeneratedColumn<int> reps = GeneratedColumn<int>(
    'reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rirMeta = const VerificationMeta('rir');
  @override
  late final GeneratedColumn<double> rir = GeneratedColumn<double>(
    'rir',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restSecMeta = const VerificationMeta(
    'restSec',
  );
  @override
  late final GeneratedColumn<int> restSec = GeneratedColumn<int>(
    'rest_sec',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isCompleteMeta = const VerificationMeta(
    'isComplete',
  );
  @override
  late final GeneratedColumn<int> isComplete = GeneratedColumn<int>(
    'is_complete',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<String> completedAt = GeneratedColumn<String>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isPrMeta = const VerificationMeta('isPr');
  @override
  late final GeneratedColumn<int> isPr = GeneratedColumn<int>(
    'is_pr',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _parentSetIdMeta = const VerificationMeta(
    'parentSetId',
  );
  @override
  late final GeneratedColumn<String> parentSetId = GeneratedColumn<String>(
    'parent_set_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dropIndexMeta = const VerificationMeta(
    'dropIndex',
  );
  @override
  late final GeneratedColumn<int> dropIndex = GeneratedColumn<int>(
    'drop_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    blockId,
    exerciseId,
    orderIndex,
    setType,
    weightKg,
    reps,
    durationSec,
    distanceM,
    rir,
    restSec,
    isComplete,
    completedAt,
    isPr,
    parentSetId,
    dropIndex,
    notes,
    updatedAt,
    deviceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'logged_sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<LoggedSet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('block_id')) {
      context.handle(
        _blockIdMeta,
        blockId.isAcceptableOrUnknown(data['block_id']!, _blockIdMeta),
      );
    } else if (isInserting) {
      context.missing(_blockIdMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
        _orderIndexMeta,
        orderIndex.isAcceptableOrUnknown(data['order_index']!, _orderIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    if (data.containsKey('set_type')) {
      context.handle(
        _setTypeMeta,
        setType.isAcceptableOrUnknown(data['set_type']!, _setTypeMeta),
      );
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    }
    if (data.containsKey('reps')) {
      context.handle(
        _repsMeta,
        reps.isAcceptableOrUnknown(data['reps']!, _repsMeta),
      );
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    }
    if (data.containsKey('rir')) {
      context.handle(
        _rirMeta,
        rir.isAcceptableOrUnknown(data['rir']!, _rirMeta),
      );
    }
    if (data.containsKey('rest_sec')) {
      context.handle(
        _restSecMeta,
        restSec.isAcceptableOrUnknown(data['rest_sec']!, _restSecMeta),
      );
    }
    if (data.containsKey('is_complete')) {
      context.handle(
        _isCompleteMeta,
        isComplete.isAcceptableOrUnknown(data['is_complete']!, _isCompleteMeta),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    if (data.containsKey('is_pr')) {
      context.handle(
        _isPrMeta,
        isPr.isAcceptableOrUnknown(data['is_pr']!, _isPrMeta),
      );
    }
    if (data.containsKey('parent_set_id')) {
      context.handle(
        _parentSetIdMeta,
        parentSetId.isAcceptableOrUnknown(
          data['parent_set_id']!,
          _parentSetIdMeta,
        ),
      );
    }
    if (data.containsKey('drop_index')) {
      context.handle(
        _dropIndexMeta,
        dropIndex.isAcceptableOrUnknown(data['drop_index']!, _dropIndexMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LoggedSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LoggedSet(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      sessionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}session_id'],
          )!,
      blockId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}block_id'],
          )!,
      exerciseId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}exercise_id'],
          )!,
      orderIndex:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}order_index'],
          )!,
      setType:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}set_type'],
          )!,
      weightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_kg'],
      ),
      reps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reps'],
      ),
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      ),
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      ),
      rir: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rir'],
      ),
      restSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_sec'],
      ),
      isComplete:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}is_complete'],
          )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completed_at'],
      ),
      isPr:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}is_pr'],
          )!,
      parentSetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_set_id'],
      ),
      dropIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}drop_index'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      updatedAt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}updated_at'],
          )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      ),
    );
  }

  @override
  $LoggedSetsTable createAlias(String alias) {
    return $LoggedSetsTable(attachedDatabase, alias);
  }
}

class LoggedSet extends DataClass implements Insertable<LoggedSet> {
  final String id;
  final String sessionId;
  final String blockId;
  final String exerciseId;
  final int orderIndex;
  final String setType;
  final double? weightKg;
  final int? reps;
  final int? durationSec;
  final double? distanceM;
  final double? rir;
  final int? restSec;
  final int isComplete;
  final String? completedAt;
  final int isPr;
  final String? parentSetId;
  final int? dropIndex;
  final String? notes;
  final String updatedAt;
  final String? deviceId;
  const LoggedSet({
    required this.id,
    required this.sessionId,
    required this.blockId,
    required this.exerciseId,
    required this.orderIndex,
    required this.setType,
    this.weightKg,
    this.reps,
    this.durationSec,
    this.distanceM,
    this.rir,
    this.restSec,
    required this.isComplete,
    this.completedAt,
    required this.isPr,
    this.parentSetId,
    this.dropIndex,
    this.notes,
    required this.updatedAt,
    this.deviceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    map['block_id'] = Variable<String>(blockId);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['order_index'] = Variable<int>(orderIndex);
    map['set_type'] = Variable<String>(setType);
    if (!nullToAbsent || weightKg != null) {
      map['weight_kg'] = Variable<double>(weightKg);
    }
    if (!nullToAbsent || reps != null) {
      map['reps'] = Variable<int>(reps);
    }
    if (!nullToAbsent || durationSec != null) {
      map['duration_sec'] = Variable<int>(durationSec);
    }
    if (!nullToAbsent || distanceM != null) {
      map['distance_m'] = Variable<double>(distanceM);
    }
    if (!nullToAbsent || rir != null) {
      map['rir'] = Variable<double>(rir);
    }
    if (!nullToAbsent || restSec != null) {
      map['rest_sec'] = Variable<int>(restSec);
    }
    map['is_complete'] = Variable<int>(isComplete);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<String>(completedAt);
    }
    map['is_pr'] = Variable<int>(isPr);
    if (!nullToAbsent || parentSetId != null) {
      map['parent_set_id'] = Variable<String>(parentSetId);
    }
    if (!nullToAbsent || dropIndex != null) {
      map['drop_index'] = Variable<int>(dropIndex);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['updated_at'] = Variable<String>(updatedAt);
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    return map;
  }

  LoggedSetsCompanion toCompanion(bool nullToAbsent) {
    return LoggedSetsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      blockId: Value(blockId),
      exerciseId: Value(exerciseId),
      orderIndex: Value(orderIndex),
      setType: Value(setType),
      weightKg:
          weightKg == null && nullToAbsent
              ? const Value.absent()
              : Value(weightKg),
      reps: reps == null && nullToAbsent ? const Value.absent() : Value(reps),
      durationSec:
          durationSec == null && nullToAbsent
              ? const Value.absent()
              : Value(durationSec),
      distanceM:
          distanceM == null && nullToAbsent
              ? const Value.absent()
              : Value(distanceM),
      rir: rir == null && nullToAbsent ? const Value.absent() : Value(rir),
      restSec:
          restSec == null && nullToAbsent
              ? const Value.absent()
              : Value(restSec),
      isComplete: Value(isComplete),
      completedAt:
          completedAt == null && nullToAbsent
              ? const Value.absent()
              : Value(completedAt),
      isPr: Value(isPr),
      parentSetId:
          parentSetId == null && nullToAbsent
              ? const Value.absent()
              : Value(parentSetId),
      dropIndex:
          dropIndex == null && nullToAbsent
              ? const Value.absent()
              : Value(dropIndex),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      updatedAt: Value(updatedAt),
      deviceId:
          deviceId == null && nullToAbsent
              ? const Value.absent()
              : Value(deviceId),
    );
  }

  factory LoggedSet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LoggedSet(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      blockId: serializer.fromJson<String>(json['blockId']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
      setType: serializer.fromJson<String>(json['setType']),
      weightKg: serializer.fromJson<double?>(json['weightKg']),
      reps: serializer.fromJson<int?>(json['reps']),
      durationSec: serializer.fromJson<int?>(json['durationSec']),
      distanceM: serializer.fromJson<double?>(json['distanceM']),
      rir: serializer.fromJson<double?>(json['rir']),
      restSec: serializer.fromJson<int?>(json['restSec']),
      isComplete: serializer.fromJson<int>(json['isComplete']),
      completedAt: serializer.fromJson<String?>(json['completedAt']),
      isPr: serializer.fromJson<int>(json['isPr']),
      parentSetId: serializer.fromJson<String?>(json['parentSetId']),
      dropIndex: serializer.fromJson<int?>(json['dropIndex']),
      notes: serializer.fromJson<String?>(json['notes']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'blockId': serializer.toJson<String>(blockId),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'orderIndex': serializer.toJson<int>(orderIndex),
      'setType': serializer.toJson<String>(setType),
      'weightKg': serializer.toJson<double?>(weightKg),
      'reps': serializer.toJson<int?>(reps),
      'durationSec': serializer.toJson<int?>(durationSec),
      'distanceM': serializer.toJson<double?>(distanceM),
      'rir': serializer.toJson<double?>(rir),
      'restSec': serializer.toJson<int?>(restSec),
      'isComplete': serializer.toJson<int>(isComplete),
      'completedAt': serializer.toJson<String?>(completedAt),
      'isPr': serializer.toJson<int>(isPr),
      'parentSetId': serializer.toJson<String?>(parentSetId),
      'dropIndex': serializer.toJson<int?>(dropIndex),
      'notes': serializer.toJson<String?>(notes),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'deviceId': serializer.toJson<String?>(deviceId),
    };
  }

  LoggedSet copyWith({
    String? id,
    String? sessionId,
    String? blockId,
    String? exerciseId,
    int? orderIndex,
    String? setType,
    Value<double?> weightKg = const Value.absent(),
    Value<int?> reps = const Value.absent(),
    Value<int?> durationSec = const Value.absent(),
    Value<double?> distanceM = const Value.absent(),
    Value<double?> rir = const Value.absent(),
    Value<int?> restSec = const Value.absent(),
    int? isComplete,
    Value<String?> completedAt = const Value.absent(),
    int? isPr,
    Value<String?> parentSetId = const Value.absent(),
    Value<int?> dropIndex = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    String? updatedAt,
    Value<String?> deviceId = const Value.absent(),
  }) => LoggedSet(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    blockId: blockId ?? this.blockId,
    exerciseId: exerciseId ?? this.exerciseId,
    orderIndex: orderIndex ?? this.orderIndex,
    setType: setType ?? this.setType,
    weightKg: weightKg.present ? weightKg.value : this.weightKg,
    reps: reps.present ? reps.value : this.reps,
    durationSec: durationSec.present ? durationSec.value : this.durationSec,
    distanceM: distanceM.present ? distanceM.value : this.distanceM,
    rir: rir.present ? rir.value : this.rir,
    restSec: restSec.present ? restSec.value : this.restSec,
    isComplete: isComplete ?? this.isComplete,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    isPr: isPr ?? this.isPr,
    parentSetId: parentSetId.present ? parentSetId.value : this.parentSetId,
    dropIndex: dropIndex.present ? dropIndex.value : this.dropIndex,
    notes: notes.present ? notes.value : this.notes,
    updatedAt: updatedAt ?? this.updatedAt,
    deviceId: deviceId.present ? deviceId.value : this.deviceId,
  );
  LoggedSet copyWithCompanion(LoggedSetsCompanion data) {
    return LoggedSet(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      blockId: data.blockId.present ? data.blockId.value : this.blockId,
      exerciseId:
          data.exerciseId.present ? data.exerciseId.value : this.exerciseId,
      orderIndex:
          data.orderIndex.present ? data.orderIndex.value : this.orderIndex,
      setType: data.setType.present ? data.setType.value : this.setType,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      reps: data.reps.present ? data.reps.value : this.reps,
      durationSec:
          data.durationSec.present ? data.durationSec.value : this.durationSec,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      rir: data.rir.present ? data.rir.value : this.rir,
      restSec: data.restSec.present ? data.restSec.value : this.restSec,
      isComplete:
          data.isComplete.present ? data.isComplete.value : this.isComplete,
      completedAt:
          data.completedAt.present ? data.completedAt.value : this.completedAt,
      isPr: data.isPr.present ? data.isPr.value : this.isPr,
      parentSetId:
          data.parentSetId.present ? data.parentSetId.value : this.parentSetId,
      dropIndex: data.dropIndex.present ? data.dropIndex.value : this.dropIndex,
      notes: data.notes.present ? data.notes.value : this.notes,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LoggedSet(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('blockId: $blockId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('setType: $setType, ')
          ..write('weightKg: $weightKg, ')
          ..write('reps: $reps, ')
          ..write('durationSec: $durationSec, ')
          ..write('distanceM: $distanceM, ')
          ..write('rir: $rir, ')
          ..write('restSec: $restSec, ')
          ..write('isComplete: $isComplete, ')
          ..write('completedAt: $completedAt, ')
          ..write('isPr: $isPr, ')
          ..write('parentSetId: $parentSetId, ')
          ..write('dropIndex: $dropIndex, ')
          ..write('notes: $notes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    blockId,
    exerciseId,
    orderIndex,
    setType,
    weightKg,
    reps,
    durationSec,
    distanceM,
    rir,
    restSec,
    isComplete,
    completedAt,
    isPr,
    parentSetId,
    dropIndex,
    notes,
    updatedAt,
    deviceId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LoggedSet &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.blockId == this.blockId &&
          other.exerciseId == this.exerciseId &&
          other.orderIndex == this.orderIndex &&
          other.setType == this.setType &&
          other.weightKg == this.weightKg &&
          other.reps == this.reps &&
          other.durationSec == this.durationSec &&
          other.distanceM == this.distanceM &&
          other.rir == this.rir &&
          other.restSec == this.restSec &&
          other.isComplete == this.isComplete &&
          other.completedAt == this.completedAt &&
          other.isPr == this.isPr &&
          other.parentSetId == this.parentSetId &&
          other.dropIndex == this.dropIndex &&
          other.notes == this.notes &&
          other.updatedAt == this.updatedAt &&
          other.deviceId == this.deviceId);
}

class LoggedSetsCompanion extends UpdateCompanion<LoggedSet> {
  final Value<String> id;
  final Value<String> sessionId;
  final Value<String> blockId;
  final Value<String> exerciseId;
  final Value<int> orderIndex;
  final Value<String> setType;
  final Value<double?> weightKg;
  final Value<int?> reps;
  final Value<int?> durationSec;
  final Value<double?> distanceM;
  final Value<double?> rir;
  final Value<int?> restSec;
  final Value<int> isComplete;
  final Value<String?> completedAt;
  final Value<int> isPr;
  final Value<String?> parentSetId;
  final Value<int?> dropIndex;
  final Value<String?> notes;
  final Value<String> updatedAt;
  final Value<String?> deviceId;
  final Value<int> rowid;
  const LoggedSetsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.blockId = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.setType = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.reps = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.rir = const Value.absent(),
    this.restSec = const Value.absent(),
    this.isComplete = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.isPr = const Value.absent(),
    this.parentSetId = const Value.absent(),
    this.dropIndex = const Value.absent(),
    this.notes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LoggedSetsCompanion.insert({
    required String id,
    required String sessionId,
    required String blockId,
    required String exerciseId,
    required int orderIndex,
    this.setType = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.reps = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.rir = const Value.absent(),
    this.restSec = const Value.absent(),
    this.isComplete = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.isPr = const Value.absent(),
    this.parentSetId = const Value.absent(),
    this.dropIndex = const Value.absent(),
    this.notes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sessionId = Value(sessionId),
       blockId = Value(blockId),
       exerciseId = Value(exerciseId),
       orderIndex = Value(orderIndex);
  static Insertable<LoggedSet> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<String>? blockId,
    Expression<String>? exerciseId,
    Expression<int>? orderIndex,
    Expression<String>? setType,
    Expression<double>? weightKg,
    Expression<int>? reps,
    Expression<int>? durationSec,
    Expression<double>? distanceM,
    Expression<double>? rir,
    Expression<int>? restSec,
    Expression<int>? isComplete,
    Expression<String>? completedAt,
    Expression<int>? isPr,
    Expression<String>? parentSetId,
    Expression<int>? dropIndex,
    Expression<String>? notes,
    Expression<String>? updatedAt,
    Expression<String>? deviceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (blockId != null) 'block_id': blockId,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (orderIndex != null) 'order_index': orderIndex,
      if (setType != null) 'set_type': setType,
      if (weightKg != null) 'weight_kg': weightKg,
      if (reps != null) 'reps': reps,
      if (durationSec != null) 'duration_sec': durationSec,
      if (distanceM != null) 'distance_m': distanceM,
      if (rir != null) 'rir': rir,
      if (restSec != null) 'rest_sec': restSec,
      if (isComplete != null) 'is_complete': isComplete,
      if (completedAt != null) 'completed_at': completedAt,
      if (isPr != null) 'is_pr': isPr,
      if (parentSetId != null) 'parent_set_id': parentSetId,
      if (dropIndex != null) 'drop_index': dropIndex,
      if (notes != null) 'notes': notes,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deviceId != null) 'device_id': deviceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LoggedSetsCompanion copyWith({
    Value<String>? id,
    Value<String>? sessionId,
    Value<String>? blockId,
    Value<String>? exerciseId,
    Value<int>? orderIndex,
    Value<String>? setType,
    Value<double?>? weightKg,
    Value<int?>? reps,
    Value<int?>? durationSec,
    Value<double?>? distanceM,
    Value<double?>? rir,
    Value<int?>? restSec,
    Value<int>? isComplete,
    Value<String?>? completedAt,
    Value<int>? isPr,
    Value<String?>? parentSetId,
    Value<int?>? dropIndex,
    Value<String?>? notes,
    Value<String>? updatedAt,
    Value<String?>? deviceId,
    Value<int>? rowid,
  }) {
    return LoggedSetsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      blockId: blockId ?? this.blockId,
      exerciseId: exerciseId ?? this.exerciseId,
      orderIndex: orderIndex ?? this.orderIndex,
      setType: setType ?? this.setType,
      weightKg: weightKg ?? this.weightKg,
      reps: reps ?? this.reps,
      durationSec: durationSec ?? this.durationSec,
      distanceM: distanceM ?? this.distanceM,
      rir: rir ?? this.rir,
      restSec: restSec ?? this.restSec,
      isComplete: isComplete ?? this.isComplete,
      completedAt: completedAt ?? this.completedAt,
      isPr: isPr ?? this.isPr,
      parentSetId: parentSetId ?? this.parentSetId,
      dropIndex: dropIndex ?? this.dropIndex,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? this.updatedAt,
      deviceId: deviceId ?? this.deviceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (blockId.present) {
      map['block_id'] = Variable<String>(blockId.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (setType.present) {
      map['set_type'] = Variable<String>(setType.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (rir.present) {
      map['rir'] = Variable<double>(rir.value);
    }
    if (restSec.present) {
      map['rest_sec'] = Variable<int>(restSec.value);
    }
    if (isComplete.present) {
      map['is_complete'] = Variable<int>(isComplete.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<String>(completedAt.value);
    }
    if (isPr.present) {
      map['is_pr'] = Variable<int>(isPr.value);
    }
    if (parentSetId.present) {
      map['parent_set_id'] = Variable<String>(parentSetId.value);
    }
    if (dropIndex.present) {
      map['drop_index'] = Variable<int>(dropIndex.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LoggedSetsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('blockId: $blockId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('setType: $setType, ')
          ..write('weightKg: $weightKg, ')
          ..write('reps: $reps, ')
          ..write('durationSec: $durationSec, ')
          ..write('distanceM: $distanceM, ')
          ..write('rir: $rir, ')
          ..write('restSec: $restSec, ')
          ..write('isComplete: $isComplete, ')
          ..write('completedAt: $completedAt, ')
          ..write('isPr: $isPr, ')
          ..write('parentSetId: $parentSetId, ')
          ..write('dropIndex: $dropIndex, ')
          ..write('notes: $notes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EquipmentProfilesTable extends EquipmentProfiles
    with TableInfo<$EquipmentProfilesTable, EquipmentProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EquipmentProfilesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _availableJsonMeta = const VerificationMeta(
    'availableJson',
  );
  @override
  late final GeneratedColumn<String> availableJson = GeneratedColumn<String>(
    'available_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _isCustomMeta = const VerificationMeta(
    'isCustom',
  );
  @override
  late final GeneratedColumn<bool> isCustom = GeneratedColumn<bool>(
    'is_custom',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_custom" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
    'is_active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_active" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    availableJson,
    isCustom,
    isActive,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'equipment_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<EquipmentProfile> instance, {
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
    if (data.containsKey('available_json')) {
      context.handle(
        _availableJsonMeta,
        availableJson.isAcceptableOrUnknown(
          data['available_json']!,
          _availableJsonMeta,
        ),
      );
    }
    if (data.containsKey('is_custom')) {
      context.handle(
        _isCustomMeta,
        isCustom.isAcceptableOrUnknown(data['is_custom']!, _isCustomMeta),
      );
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EquipmentProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EquipmentProfile(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      name:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}name'],
          )!,
      availableJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}available_json'],
          )!,
      isCustom:
          attachedDatabase.typeMapping.read(
            DriftSqlType.bool,
            data['${effectivePrefix}is_custom'],
          )!,
      isActive:
          attachedDatabase.typeMapping.read(
            DriftSqlType.bool,
            data['${effectivePrefix}is_active'],
          )!,
      updatedAt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}updated_at'],
          )!,
    );
  }

  @override
  $EquipmentProfilesTable createAlias(String alias) {
    return $EquipmentProfilesTable(attachedDatabase, alias);
  }
}

class EquipmentProfile extends DataClass
    implements Insertable<EquipmentProfile> {
  final String id;
  final String name;
  final String availableJson;
  final bool isCustom;
  final bool isActive;
  final String updatedAt;
  const EquipmentProfile({
    required this.id,
    required this.name,
    required this.availableJson,
    required this.isCustom,
    required this.isActive,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['available_json'] = Variable<String>(availableJson);
    map['is_custom'] = Variable<bool>(isCustom);
    map['is_active'] = Variable<bool>(isActive);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  EquipmentProfilesCompanion toCompanion(bool nullToAbsent) {
    return EquipmentProfilesCompanion(
      id: Value(id),
      name: Value(name),
      availableJson: Value(availableJson),
      isCustom: Value(isCustom),
      isActive: Value(isActive),
      updatedAt: Value(updatedAt),
    );
  }

  factory EquipmentProfile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EquipmentProfile(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      availableJson: serializer.fromJson<String>(json['availableJson']),
      isCustom: serializer.fromJson<bool>(json['isCustom']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'availableJson': serializer.toJson<String>(availableJson),
      'isCustom': serializer.toJson<bool>(isCustom),
      'isActive': serializer.toJson<bool>(isActive),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  EquipmentProfile copyWith({
    String? id,
    String? name,
    String? availableJson,
    bool? isCustom,
    bool? isActive,
    String? updatedAt,
  }) => EquipmentProfile(
    id: id ?? this.id,
    name: name ?? this.name,
    availableJson: availableJson ?? this.availableJson,
    isCustom: isCustom ?? this.isCustom,
    isActive: isActive ?? this.isActive,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  EquipmentProfile copyWithCompanion(EquipmentProfilesCompanion data) {
    return EquipmentProfile(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      availableJson:
          data.availableJson.present
              ? data.availableJson.value
              : this.availableJson,
      isCustom: data.isCustom.present ? data.isCustom.value : this.isCustom,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EquipmentProfile(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('availableJson: $availableJson, ')
          ..write('isCustom: $isCustom, ')
          ..write('isActive: $isActive, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, availableJson, isCustom, isActive, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EquipmentProfile &&
          other.id == this.id &&
          other.name == this.name &&
          other.availableJson == this.availableJson &&
          other.isCustom == this.isCustom &&
          other.isActive == this.isActive &&
          other.updatedAt == this.updatedAt);
}

class EquipmentProfilesCompanion extends UpdateCompanion<EquipmentProfile> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> availableJson;
  final Value<bool> isCustom;
  final Value<bool> isActive;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const EquipmentProfilesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.availableJson = const Value.absent(),
    this.isCustom = const Value.absent(),
    this.isActive = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EquipmentProfilesCompanion.insert({
    required String id,
    required String name,
    this.availableJson = const Value.absent(),
    this.isCustom = const Value.absent(),
    this.isActive = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<EquipmentProfile> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? availableJson,
    Expression<bool>? isCustom,
    Expression<bool>? isActive,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (availableJson != null) 'available_json': availableJson,
      if (isCustom != null) 'is_custom': isCustom,
      if (isActive != null) 'is_active': isActive,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EquipmentProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? availableJson,
    Value<bool>? isCustom,
    Value<bool>? isActive,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return EquipmentProfilesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      availableJson: availableJson ?? this.availableJson,
      isCustom: isCustom ?? this.isCustom,
      isActive: isActive ?? this.isActive,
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
    if (availableJson.present) {
      map['available_json'] = Variable<String>(availableJson.value);
    }
    if (isCustom.present) {
      map['is_custom'] = Variable<bool>(isCustom.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EquipmentProfilesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('availableJson: $availableJson, ')
          ..write('isCustom: $isCustom, ')
          ..write('isActive: $isActive, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserSettingsTable extends UserSettings
    with TableInfo<$UserSettingsTable, UserSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueJsonMeta = const VerificationMeta(
    'valueJson',
  );
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
    'value_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, valueJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(
        _valueJsonMeta,
        valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_valueJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  UserSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserSetting(
      key:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}key'],
          )!,
      valueJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}value_json'],
          )!,
    );
  }

  @override
  $UserSettingsTable createAlias(String alias) {
    return $UserSettingsTable(attachedDatabase, alias);
  }
}

class UserSetting extends DataClass implements Insertable<UserSetting> {
  final String key;
  final String valueJson;
  const UserSetting({required this.key, required this.valueJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value_json'] = Variable<String>(valueJson);
    return map;
  }

  UserSettingsCompanion toCompanion(bool nullToAbsent) {
    return UserSettingsCompanion(key: Value(key), valueJson: Value(valueJson));
  }

  factory UserSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserSetting(
      key: serializer.fromJson<String>(json['key']),
      valueJson: serializer.fromJson<String>(json['valueJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'valueJson': serializer.toJson<String>(valueJson),
    };
  }

  UserSetting copyWith({String? key, String? valueJson}) =>
      UserSetting(key: key ?? this.key, valueJson: valueJson ?? this.valueJson);
  UserSetting copyWithCompanion(UserSettingsCompanion data) {
    return UserSetting(
      key: data.key.present ? data.key.value : this.key,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserSetting(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, valueJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserSetting &&
          other.key == this.key &&
          other.valueJson == this.valueJson);
}

class UserSettingsCompanion extends UpdateCompanion<UserSetting> {
  final Value<String> key;
  final Value<String> valueJson;
  final Value<int> rowid;
  const UserSettingsCompanion({
    this.key = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserSettingsCompanion.insert({
    required String key,
    required String valueJson,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       valueJson = Value(valueJson);
  static Insertable<UserSetting> custom({
    Expression<String>? key,
    Expression<String>? valueJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (valueJson != null) 'value_json': valueJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? valueJson,
    Value<int>? rowid,
  }) {
    return UserSettingsCompanion(
      key: key ?? this.key,
      valueJson: valueJson ?? this.valueJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserSettingsCompanion(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutTemplatesTable extends WorkoutTemplates
    with TableInfo<$WorkoutTemplatesTable, WorkoutTemplate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutTemplatesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _summaryMeta = const VerificationMeta(
    'summary',
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _exerciseIdsJsonMeta = const VerificationMeta(
    'exerciseIdsJson',
  );
  @override
  late final GeneratedColumn<String> exerciseIdsJson = GeneratedColumn<String>(
    'exercise_ids_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _rawTemplateJsonMeta = const VerificationMeta(
    'rawTemplateJson',
  );
  @override
  late final GeneratedColumn<String> rawTemplateJson = GeneratedColumn<String>(
    'raw_template_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    summary,
    exerciseIdsJson,
    rawTemplateJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_templates';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutTemplate> instance, {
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
    if (data.containsKey('summary')) {
      context.handle(
        _summaryMeta,
        summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta),
      );
    }
    if (data.containsKey('exercise_ids_json')) {
      context.handle(
        _exerciseIdsJsonMeta,
        exerciseIdsJson.isAcceptableOrUnknown(
          data['exercise_ids_json']!,
          _exerciseIdsJsonMeta,
        ),
      );
    }
    if (data.containsKey('raw_template_json')) {
      context.handle(
        _rawTemplateJsonMeta,
        rawTemplateJson.isAcceptableOrUnknown(
          data['raw_template_json']!,
          _rawTemplateJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutTemplate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutTemplate(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      name:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}name'],
          )!,
      summary:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}summary'],
          )!,
      exerciseIdsJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}exercise_ids_json'],
          )!,
      rawTemplateJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_template_json'],
      ),
    );
  }

  @override
  $WorkoutTemplatesTable createAlias(String alias) {
    return $WorkoutTemplatesTable(attachedDatabase, alias);
  }
}

class WorkoutTemplate extends DataClass implements Insertable<WorkoutTemplate> {
  final String id;
  final String name;
  final String summary;
  final String exerciseIdsJson;
  final String? rawTemplateJson;
  const WorkoutTemplate({
    required this.id,
    required this.name,
    required this.summary,
    required this.exerciseIdsJson,
    this.rawTemplateJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['summary'] = Variable<String>(summary);
    map['exercise_ids_json'] = Variable<String>(exerciseIdsJson);
    if (!nullToAbsent || rawTemplateJson != null) {
      map['raw_template_json'] = Variable<String>(rawTemplateJson);
    }
    return map;
  }

  WorkoutTemplatesCompanion toCompanion(bool nullToAbsent) {
    return WorkoutTemplatesCompanion(
      id: Value(id),
      name: Value(name),
      summary: Value(summary),
      exerciseIdsJson: Value(exerciseIdsJson),
      rawTemplateJson:
          rawTemplateJson == null && nullToAbsent
              ? const Value.absent()
              : Value(rawTemplateJson),
    );
  }

  factory WorkoutTemplate.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutTemplate(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      summary: serializer.fromJson<String>(json['summary']),
      exerciseIdsJson: serializer.fromJson<String>(json['exerciseIdsJson']),
      rawTemplateJson: serializer.fromJson<String?>(json['rawTemplateJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'summary': serializer.toJson<String>(summary),
      'exerciseIdsJson': serializer.toJson<String>(exerciseIdsJson),
      'rawTemplateJson': serializer.toJson<String?>(rawTemplateJson),
    };
  }

  WorkoutTemplate copyWith({
    String? id,
    String? name,
    String? summary,
    String? exerciseIdsJson,
    Value<String?> rawTemplateJson = const Value.absent(),
  }) => WorkoutTemplate(
    id: id ?? this.id,
    name: name ?? this.name,
    summary: summary ?? this.summary,
    exerciseIdsJson: exerciseIdsJson ?? this.exerciseIdsJson,
    rawTemplateJson:
        rawTemplateJson.present ? rawTemplateJson.value : this.rawTemplateJson,
  );
  WorkoutTemplate copyWithCompanion(WorkoutTemplatesCompanion data) {
    return WorkoutTemplate(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      summary: data.summary.present ? data.summary.value : this.summary,
      exerciseIdsJson:
          data.exerciseIdsJson.present
              ? data.exerciseIdsJson.value
              : this.exerciseIdsJson,
      rawTemplateJson:
          data.rawTemplateJson.present
              ? data.rawTemplateJson.value
              : this.rawTemplateJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutTemplate(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('summary: $summary, ')
          ..write('exerciseIdsJson: $exerciseIdsJson, ')
          ..write('rawTemplateJson: $rawTemplateJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, summary, exerciseIdsJson, rawTemplateJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutTemplate &&
          other.id == this.id &&
          other.name == this.name &&
          other.summary == this.summary &&
          other.exerciseIdsJson == this.exerciseIdsJson &&
          other.rawTemplateJson == this.rawTemplateJson);
}

class WorkoutTemplatesCompanion extends UpdateCompanion<WorkoutTemplate> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> summary;
  final Value<String> exerciseIdsJson;
  final Value<String?> rawTemplateJson;
  final Value<int> rowid;
  const WorkoutTemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.summary = const Value.absent(),
    this.exerciseIdsJson = const Value.absent(),
    this.rawTemplateJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutTemplatesCompanion.insert({
    required String id,
    required String name,
    this.summary = const Value.absent(),
    this.exerciseIdsJson = const Value.absent(),
    this.rawTemplateJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<WorkoutTemplate> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? summary,
    Expression<String>? exerciseIdsJson,
    Expression<String>? rawTemplateJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (summary != null) 'summary': summary,
      if (exerciseIdsJson != null) 'exercise_ids_json': exerciseIdsJson,
      if (rawTemplateJson != null) 'raw_template_json': rawTemplateJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutTemplatesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? summary,
    Value<String>? exerciseIdsJson,
    Value<String?>? rawTemplateJson,
    Value<int>? rowid,
  }) {
    return WorkoutTemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      summary: summary ?? this.summary,
      exerciseIdsJson: exerciseIdsJson ?? this.exerciseIdsJson,
      rawTemplateJson: rawTemplateJson ?? this.rawTemplateJson,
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
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (exerciseIdsJson.present) {
      map['exercise_ids_json'] = Variable<String>(exerciseIdsJson.value);
    }
    if (rawTemplateJson.present) {
      map['raw_template_json'] = Variable<String>(rawTemplateJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('summary: $summary, ')
          ..write('exerciseIdsJson: $exerciseIdsJson, ')
          ..write('rawTemplateJson: $rawTemplateJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BodyMetricsTable extends BodyMetrics
    with TableInfo<$BodyMetricsTable, BodyMetric> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BodyMetricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
    'weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    date,
    weightKg,
    updatedAt,
    deviceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'body_metrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<BodyMetric> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    } else if (isInserting) {
      context.missing(_weightKgMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BodyMetric map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BodyMetric(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      date:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}date'],
          )!,
      weightKg:
          attachedDatabase.typeMapping.read(
            DriftSqlType.double,
            data['${effectivePrefix}weight_kg'],
          )!,
      updatedAt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}updated_at'],
          )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      ),
    );
  }

  @override
  $BodyMetricsTable createAlias(String alias) {
    return $BodyMetricsTable(attachedDatabase, alias);
  }
}

class BodyMetric extends DataClass implements Insertable<BodyMetric> {
  final String id;
  final String date;
  final double weightKg;
  final String updatedAt;
  final String? deviceId;
  const BodyMetric({
    required this.id,
    required this.date,
    required this.weightKg,
    required this.updatedAt,
    this.deviceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date'] = Variable<String>(date);
    map['weight_kg'] = Variable<double>(weightKg);
    map['updated_at'] = Variable<String>(updatedAt);
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    return map;
  }

  BodyMetricsCompanion toCompanion(bool nullToAbsent) {
    return BodyMetricsCompanion(
      id: Value(id),
      date: Value(date),
      weightKg: Value(weightKg),
      updatedAt: Value(updatedAt),
      deviceId:
          deviceId == null && nullToAbsent
              ? const Value.absent()
              : Value(deviceId),
    );
  }

  factory BodyMetric.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BodyMetric(
      id: serializer.fromJson<String>(json['id']),
      date: serializer.fromJson<String>(json['date']),
      weightKg: serializer.fromJson<double>(json['weightKg']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'date': serializer.toJson<String>(date),
      'weightKg': serializer.toJson<double>(weightKg),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'deviceId': serializer.toJson<String?>(deviceId),
    };
  }

  BodyMetric copyWith({
    String? id,
    String? date,
    double? weightKg,
    String? updatedAt,
    Value<String?> deviceId = const Value.absent(),
  }) => BodyMetric(
    id: id ?? this.id,
    date: date ?? this.date,
    weightKg: weightKg ?? this.weightKg,
    updatedAt: updatedAt ?? this.updatedAt,
    deviceId: deviceId.present ? deviceId.value : this.deviceId,
  );
  BodyMetric copyWithCompanion(BodyMetricsCompanion data) {
    return BodyMetric(
      id: data.id.present ? data.id.value : this.id,
      date: data.date.present ? data.date.value : this.date,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BodyMetric(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('weightKg: $weightKg, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, date, weightKg, updatedAt, deviceId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BodyMetric &&
          other.id == this.id &&
          other.date == this.date &&
          other.weightKg == this.weightKg &&
          other.updatedAt == this.updatedAt &&
          other.deviceId == this.deviceId);
}

class BodyMetricsCompanion extends UpdateCompanion<BodyMetric> {
  final Value<String> id;
  final Value<String> date;
  final Value<double> weightKg;
  final Value<String> updatedAt;
  final Value<String?> deviceId;
  final Value<int> rowid;
  const BodyMetricsCompanion({
    this.id = const Value.absent(),
    this.date = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BodyMetricsCompanion.insert({
    required String id,
    required String date,
    required double weightKg,
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       date = Value(date),
       weightKg = Value(weightKg);
  static Insertable<BodyMetric> custom({
    Expression<String>? id,
    Expression<String>? date,
    Expression<double>? weightKg,
    Expression<String>? updatedAt,
    Expression<String>? deviceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (date != null) 'date': date,
      if (weightKg != null) 'weight_kg': weightKg,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deviceId != null) 'device_id': deviceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BodyMetricsCompanion copyWith({
    Value<String>? id,
    Value<String>? date,
    Value<double>? weightKg,
    Value<String>? updatedAt,
    Value<String?>? deviceId,
    Value<int>? rowid,
  }) {
    return BodyMetricsCompanion(
      id: id ?? this.id,
      date: date ?? this.date,
      weightKg: weightKg ?? this.weightKg,
      updatedAt: updatedAt ?? this.updatedAt,
      deviceId: deviceId ?? this.deviceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BodyMetricsCompanion(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('weightKg: $weightKg, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MealLogsTable extends MealLogs with TableInfo<$MealLogsTable, MealLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MealLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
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
  static const VerificationMeta _mealSlotMeta = const VerificationMeta(
    'mealSlot',
  );
  @override
  late final GeneratedColumn<String> mealSlot = GeneratedColumn<String>(
    'meal_slot',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('meal'),
  );
  static const VerificationMeta _caloriesMeta = const VerificationMeta(
    'calories',
  );
  @override
  late final GeneratedColumn<int> calories = GeneratedColumn<int>(
    'calories',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _proteinGMeta = const VerificationMeta(
    'proteinG',
  );
  @override
  late final GeneratedColumn<int> proteinG = GeneratedColumn<int>(
    'protein_g',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _carbsGMeta = const VerificationMeta('carbsG');
  @override
  late final GeneratedColumn<int> carbsG = GeneratedColumn<int>(
    'carbs_g',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fatGMeta = const VerificationMeta('fatG');
  @override
  late final GeneratedColumn<int> fatG = GeneratedColumn<int>(
    'fat_g',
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
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    date,
    name,
    mealSlot,
    calories,
    proteinG,
    carbsG,
    fatG,
    updatedAt,
    deviceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meal_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<MealLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('meal_slot')) {
      context.handle(
        _mealSlotMeta,
        mealSlot.isAcceptableOrUnknown(data['meal_slot']!, _mealSlotMeta),
      );
    }
    if (data.containsKey('calories')) {
      context.handle(
        _caloriesMeta,
        calories.isAcceptableOrUnknown(data['calories']!, _caloriesMeta),
      );
    }
    if (data.containsKey('protein_g')) {
      context.handle(
        _proteinGMeta,
        proteinG.isAcceptableOrUnknown(data['protein_g']!, _proteinGMeta),
      );
    }
    if (data.containsKey('carbs_g')) {
      context.handle(
        _carbsGMeta,
        carbsG.isAcceptableOrUnknown(data['carbs_g']!, _carbsGMeta),
      );
    }
    if (data.containsKey('fat_g')) {
      context.handle(
        _fatGMeta,
        fatG.isAcceptableOrUnknown(data['fat_g']!, _fatGMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MealLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MealLog(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      date:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}date'],
          )!,
      name:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}name'],
          )!,
      mealSlot:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}meal_slot'],
          )!,
      calories:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}calories'],
          )!,
      proteinG:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}protein_g'],
          )!,
      carbsG:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}carbs_g'],
          )!,
      fatG:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}fat_g'],
          )!,
      updatedAt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}updated_at'],
          )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      ),
    );
  }

  @override
  $MealLogsTable createAlias(String alias) {
    return $MealLogsTable(attachedDatabase, alias);
  }
}

class MealLog extends DataClass implements Insertable<MealLog> {
  final String id;
  final String date;
  final String name;
  final String mealSlot;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final String updatedAt;
  final String? deviceId;
  const MealLog({
    required this.id,
    required this.date,
    required this.name,
    required this.mealSlot,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.updatedAt,
    this.deviceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date'] = Variable<String>(date);
    map['name'] = Variable<String>(name);
    map['meal_slot'] = Variable<String>(mealSlot);
    map['calories'] = Variable<int>(calories);
    map['protein_g'] = Variable<int>(proteinG);
    map['carbs_g'] = Variable<int>(carbsG);
    map['fat_g'] = Variable<int>(fatG);
    map['updated_at'] = Variable<String>(updatedAt);
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    return map;
  }

  MealLogsCompanion toCompanion(bool nullToAbsent) {
    return MealLogsCompanion(
      id: Value(id),
      date: Value(date),
      name: Value(name),
      mealSlot: Value(mealSlot),
      calories: Value(calories),
      proteinG: Value(proteinG),
      carbsG: Value(carbsG),
      fatG: Value(fatG),
      updatedAt: Value(updatedAt),
      deviceId:
          deviceId == null && nullToAbsent
              ? const Value.absent()
              : Value(deviceId),
    );
  }

  factory MealLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MealLog(
      id: serializer.fromJson<String>(json['id']),
      date: serializer.fromJson<String>(json['date']),
      name: serializer.fromJson<String>(json['name']),
      mealSlot: serializer.fromJson<String>(json['mealSlot']),
      calories: serializer.fromJson<int>(json['calories']),
      proteinG: serializer.fromJson<int>(json['proteinG']),
      carbsG: serializer.fromJson<int>(json['carbsG']),
      fatG: serializer.fromJson<int>(json['fatG']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'date': serializer.toJson<String>(date),
      'name': serializer.toJson<String>(name),
      'mealSlot': serializer.toJson<String>(mealSlot),
      'calories': serializer.toJson<int>(calories),
      'proteinG': serializer.toJson<int>(proteinG),
      'carbsG': serializer.toJson<int>(carbsG),
      'fatG': serializer.toJson<int>(fatG),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'deviceId': serializer.toJson<String?>(deviceId),
    };
  }

  MealLog copyWith({
    String? id,
    String? date,
    String? name,
    String? mealSlot,
    int? calories,
    int? proteinG,
    int? carbsG,
    int? fatG,
    String? updatedAt,
    Value<String?> deviceId = const Value.absent(),
  }) => MealLog(
    id: id ?? this.id,
    date: date ?? this.date,
    name: name ?? this.name,
    mealSlot: mealSlot ?? this.mealSlot,
    calories: calories ?? this.calories,
    proteinG: proteinG ?? this.proteinG,
    carbsG: carbsG ?? this.carbsG,
    fatG: fatG ?? this.fatG,
    updatedAt: updatedAt ?? this.updatedAt,
    deviceId: deviceId.present ? deviceId.value : this.deviceId,
  );
  MealLog copyWithCompanion(MealLogsCompanion data) {
    return MealLog(
      id: data.id.present ? data.id.value : this.id,
      date: data.date.present ? data.date.value : this.date,
      name: data.name.present ? data.name.value : this.name,
      mealSlot: data.mealSlot.present ? data.mealSlot.value : this.mealSlot,
      calories: data.calories.present ? data.calories.value : this.calories,
      proteinG: data.proteinG.present ? data.proteinG.value : this.proteinG,
      carbsG: data.carbsG.present ? data.carbsG.value : this.carbsG,
      fatG: data.fatG.present ? data.fatG.value : this.fatG,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MealLog(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('name: $name, ')
          ..write('mealSlot: $mealSlot, ')
          ..write('calories: $calories, ')
          ..write('proteinG: $proteinG, ')
          ..write('carbsG: $carbsG, ')
          ..write('fatG: $fatG, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    date,
    name,
    mealSlot,
    calories,
    proteinG,
    carbsG,
    fatG,
    updatedAt,
    deviceId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MealLog &&
          other.id == this.id &&
          other.date == this.date &&
          other.name == this.name &&
          other.mealSlot == this.mealSlot &&
          other.calories == this.calories &&
          other.proteinG == this.proteinG &&
          other.carbsG == this.carbsG &&
          other.fatG == this.fatG &&
          other.updatedAt == this.updatedAt &&
          other.deviceId == this.deviceId);
}

class MealLogsCompanion extends UpdateCompanion<MealLog> {
  final Value<String> id;
  final Value<String> date;
  final Value<String> name;
  final Value<String> mealSlot;
  final Value<int> calories;
  final Value<int> proteinG;
  final Value<int> carbsG;
  final Value<int> fatG;
  final Value<String> updatedAt;
  final Value<String?> deviceId;
  final Value<int> rowid;
  const MealLogsCompanion({
    this.id = const Value.absent(),
    this.date = const Value.absent(),
    this.name = const Value.absent(),
    this.mealSlot = const Value.absent(),
    this.calories = const Value.absent(),
    this.proteinG = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.fatG = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MealLogsCompanion.insert({
    required String id,
    required String date,
    required String name,
    this.mealSlot = const Value.absent(),
    this.calories = const Value.absent(),
    this.proteinG = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.fatG = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       date = Value(date),
       name = Value(name);
  static Insertable<MealLog> custom({
    Expression<String>? id,
    Expression<String>? date,
    Expression<String>? name,
    Expression<String>? mealSlot,
    Expression<int>? calories,
    Expression<int>? proteinG,
    Expression<int>? carbsG,
    Expression<int>? fatG,
    Expression<String>? updatedAt,
    Expression<String>? deviceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (date != null) 'date': date,
      if (name != null) 'name': name,
      if (mealSlot != null) 'meal_slot': mealSlot,
      if (calories != null) 'calories': calories,
      if (proteinG != null) 'protein_g': proteinG,
      if (carbsG != null) 'carbs_g': carbsG,
      if (fatG != null) 'fat_g': fatG,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deviceId != null) 'device_id': deviceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MealLogsCompanion copyWith({
    Value<String>? id,
    Value<String>? date,
    Value<String>? name,
    Value<String>? mealSlot,
    Value<int>? calories,
    Value<int>? proteinG,
    Value<int>? carbsG,
    Value<int>? fatG,
    Value<String>? updatedAt,
    Value<String?>? deviceId,
    Value<int>? rowid,
  }) {
    return MealLogsCompanion(
      id: id ?? this.id,
      date: date ?? this.date,
      name: name ?? this.name,
      mealSlot: mealSlot ?? this.mealSlot,
      calories: calories ?? this.calories,
      proteinG: proteinG ?? this.proteinG,
      carbsG: carbsG ?? this.carbsG,
      fatG: fatG ?? this.fatG,
      updatedAt: updatedAt ?? this.updatedAt,
      deviceId: deviceId ?? this.deviceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (mealSlot.present) {
      map['meal_slot'] = Variable<String>(mealSlot.value);
    }
    if (calories.present) {
      map['calories'] = Variable<int>(calories.value);
    }
    if (proteinG.present) {
      map['protein_g'] = Variable<int>(proteinG.value);
    }
    if (carbsG.present) {
      map['carbs_g'] = Variable<int>(carbsG.value);
    }
    if (fatG.present) {
      map['fat_g'] = Variable<int>(fatG.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MealLogsCompanion(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('name: $name, ')
          ..write('mealSlot: $mealSlot, ')
          ..write('calories: $calories, ')
          ..write('proteinG: $proteinG, ')
          ..write('carbsG: $carbsG, ')
          ..write('fatG: $fatG, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deviceId: $deviceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomExercisesTable extends CustomExercises
    with TableInfo<$CustomExercisesTable, CustomExercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomExercisesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _primaryMuscleMeta = const VerificationMeta(
    'primaryMuscle',
  );
  @override
  late final GeneratedColumn<String> primaryMuscle = GeneratedColumn<String>(
    'primary_muscle',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _secondaryMusclesJsonMeta =
      const VerificationMeta('secondaryMusclesJson');
  @override
  late final GeneratedColumn<String> secondaryMusclesJson =
      GeneratedColumn<String>(
        'secondary_muscles_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _patternMeta = const VerificationMeta(
    'pattern',
  );
  @override
  late final GeneratedColumn<String> pattern = GeneratedColumn<String>(
    'pattern',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('isolation'),
  );
  static const VerificationMeta _equipmentJsonMeta = const VerificationMeta(
    'equipmentJson',
  );
  @override
  late final GeneratedColumn<String> equipmentJson = GeneratedColumn<String>(
    'equipment_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('["bodyweight"]'),
  );
  static const VerificationMeta _trackingTypeMeta = const VerificationMeta(
    'trackingType',
  );
  @override
  late final GeneratedColumn<String> trackingType = GeneratedColumn<String>(
    'tracking_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('weight_reps'),
  );
  static const VerificationMeta _repLowMeta = const VerificationMeta('repLow');
  @override
  late final GeneratedColumn<int> repLow = GeneratedColumn<int>(
    'rep_low',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repHighMeta = const VerificationMeta(
    'repHigh',
  );
  @override
  late final GeneratedColumn<int> repHigh = GeneratedColumn<int>(
    'rep_high',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restSecondsMeta = const VerificationMeta(
    'restSeconds',
  );
  @override
  late final GeneratedColumn<int> restSeconds = GeneratedColumn<int>(
    'rest_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(90),
  );
  static const VerificationMeta _instructionsMeta = const VerificationMeta(
    'instructions',
  );
  @override
  late final GeneratedColumn<String> instructions = GeneratedColumn<String>(
    'instructions',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _fatigueCostMeta = const VerificationMeta(
    'fatigueCost',
  );
  @override
  late final GeneratedColumn<int> fatigueCost = GeneratedColumn<int>(
    'fatigue_cost',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _loadTypeMeta = const VerificationMeta(
    'loadType',
  );
  @override
  late final GeneratedColumn<String> loadType = GeneratedColumn<String>(
    'load_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('external'),
  );
  static const VerificationMeta _isCompoundMeta = const VerificationMeta(
    'isCompound',
  );
  @override
  late final GeneratedColumn<bool> isCompound = GeneratedColumn<bool>(
    'is_compound',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_compound" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _jointLoadJsonMeta = const VerificationMeta(
    'jointLoadJson',
  );
  @override
  late final GeneratedColumn<String> jointLoadJson = GeneratedColumn<String>(
    'joint_load_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    primaryMuscle,
    secondaryMusclesJson,
    pattern,
    equipmentJson,
    trackingType,
    repLow,
    repHigh,
    restSeconds,
    instructions,
    createdAt,
    fatigueCost,
    loadType,
    isCompound,
    jointLoadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomExercise> instance, {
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
    if (data.containsKey('primary_muscle')) {
      context.handle(
        _primaryMuscleMeta,
        primaryMuscle.isAcceptableOrUnknown(
          data['primary_muscle']!,
          _primaryMuscleMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_primaryMuscleMeta);
    }
    if (data.containsKey('secondary_muscles_json')) {
      context.handle(
        _secondaryMusclesJsonMeta,
        secondaryMusclesJson.isAcceptableOrUnknown(
          data['secondary_muscles_json']!,
          _secondaryMusclesJsonMeta,
        ),
      );
    }
    if (data.containsKey('pattern')) {
      context.handle(
        _patternMeta,
        pattern.isAcceptableOrUnknown(data['pattern']!, _patternMeta),
      );
    }
    if (data.containsKey('equipment_json')) {
      context.handle(
        _equipmentJsonMeta,
        equipmentJson.isAcceptableOrUnknown(
          data['equipment_json']!,
          _equipmentJsonMeta,
        ),
      );
    }
    if (data.containsKey('tracking_type')) {
      context.handle(
        _trackingTypeMeta,
        trackingType.isAcceptableOrUnknown(
          data['tracking_type']!,
          _trackingTypeMeta,
        ),
      );
    }
    if (data.containsKey('rep_low')) {
      context.handle(
        _repLowMeta,
        repLow.isAcceptableOrUnknown(data['rep_low']!, _repLowMeta),
      );
    }
    if (data.containsKey('rep_high')) {
      context.handle(
        _repHighMeta,
        repHigh.isAcceptableOrUnknown(data['rep_high']!, _repHighMeta),
      );
    }
    if (data.containsKey('rest_seconds')) {
      context.handle(
        _restSecondsMeta,
        restSeconds.isAcceptableOrUnknown(
          data['rest_seconds']!,
          _restSecondsMeta,
        ),
      );
    }
    if (data.containsKey('instructions')) {
      context.handle(
        _instructionsMeta,
        instructions.isAcceptableOrUnknown(
          data['instructions']!,
          _instructionsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('fatigue_cost')) {
      context.handle(
        _fatigueCostMeta,
        fatigueCost.isAcceptableOrUnknown(
          data['fatigue_cost']!,
          _fatigueCostMeta,
        ),
      );
    }
    if (data.containsKey('load_type')) {
      context.handle(
        _loadTypeMeta,
        loadType.isAcceptableOrUnknown(data['load_type']!, _loadTypeMeta),
      );
    }
    if (data.containsKey('is_compound')) {
      context.handle(
        _isCompoundMeta,
        isCompound.isAcceptableOrUnknown(data['is_compound']!, _isCompoundMeta),
      );
    }
    if (data.containsKey('joint_load_json')) {
      context.handle(
        _jointLoadJsonMeta,
        jointLoadJson.isAcceptableOrUnknown(
          data['joint_load_json']!,
          _jointLoadJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomExercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomExercise(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      name:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}name'],
          )!,
      primaryMuscle:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}primary_muscle'],
          )!,
      secondaryMusclesJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}secondary_muscles_json'],
          )!,
      pattern:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}pattern'],
          )!,
      equipmentJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}equipment_json'],
          )!,
      trackingType:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}tracking_type'],
          )!,
      repLow: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_low'],
      ),
      repHigh: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_high'],
      ),
      restSeconds:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}rest_seconds'],
          )!,
      instructions: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instructions'],
      ),
      createdAt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}created_at'],
          )!,
      fatigueCost:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}fatigue_cost'],
          )!,
      loadType:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}load_type'],
          )!,
      isCompound:
          attachedDatabase.typeMapping.read(
            DriftSqlType.bool,
            data['${effectivePrefix}is_compound'],
          )!,
      jointLoadJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}joint_load_json'],
          )!,
    );
  }

  @override
  $CustomExercisesTable createAlias(String alias) {
    return $CustomExercisesTable(attachedDatabase, alias);
  }
}

class CustomExercise extends DataClass implements Insertable<CustomExercise> {
  final String id;
  final String name;
  final String primaryMuscle;
  final String secondaryMusclesJson;
  final String pattern;
  final String equipmentJson;
  final String trackingType;
  final int? repLow;
  final int? repHigh;
  final int restSeconds;
  final String? instructions;
  final String createdAt;
  final int fatigueCost;
  final String loadType;
  final bool isCompound;
  final String jointLoadJson;
  const CustomExercise({
    required this.id,
    required this.name,
    required this.primaryMuscle,
    required this.secondaryMusclesJson,
    required this.pattern,
    required this.equipmentJson,
    required this.trackingType,
    this.repLow,
    this.repHigh,
    required this.restSeconds,
    this.instructions,
    required this.createdAt,
    required this.fatigueCost,
    required this.loadType,
    required this.isCompound,
    required this.jointLoadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['primary_muscle'] = Variable<String>(primaryMuscle);
    map['secondary_muscles_json'] = Variable<String>(secondaryMusclesJson);
    map['pattern'] = Variable<String>(pattern);
    map['equipment_json'] = Variable<String>(equipmentJson);
    map['tracking_type'] = Variable<String>(trackingType);
    if (!nullToAbsent || repLow != null) {
      map['rep_low'] = Variable<int>(repLow);
    }
    if (!nullToAbsent || repHigh != null) {
      map['rep_high'] = Variable<int>(repHigh);
    }
    map['rest_seconds'] = Variable<int>(restSeconds);
    if (!nullToAbsent || instructions != null) {
      map['instructions'] = Variable<String>(instructions);
    }
    map['created_at'] = Variable<String>(createdAt);
    map['fatigue_cost'] = Variable<int>(fatigueCost);
    map['load_type'] = Variable<String>(loadType);
    map['is_compound'] = Variable<bool>(isCompound);
    map['joint_load_json'] = Variable<String>(jointLoadJson);
    return map;
  }

  CustomExercisesCompanion toCompanion(bool nullToAbsent) {
    return CustomExercisesCompanion(
      id: Value(id),
      name: Value(name),
      primaryMuscle: Value(primaryMuscle),
      secondaryMusclesJson: Value(secondaryMusclesJson),
      pattern: Value(pattern),
      equipmentJson: Value(equipmentJson),
      trackingType: Value(trackingType),
      repLow:
          repLow == null && nullToAbsent ? const Value.absent() : Value(repLow),
      repHigh:
          repHigh == null && nullToAbsent
              ? const Value.absent()
              : Value(repHigh),
      restSeconds: Value(restSeconds),
      instructions:
          instructions == null && nullToAbsent
              ? const Value.absent()
              : Value(instructions),
      createdAt: Value(createdAt),
      fatigueCost: Value(fatigueCost),
      loadType: Value(loadType),
      isCompound: Value(isCompound),
      jointLoadJson: Value(jointLoadJson),
    );
  }

  factory CustomExercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomExercise(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      primaryMuscle: serializer.fromJson<String>(json['primaryMuscle']),
      secondaryMusclesJson: serializer.fromJson<String>(
        json['secondaryMusclesJson'],
      ),
      pattern: serializer.fromJson<String>(json['pattern']),
      equipmentJson: serializer.fromJson<String>(json['equipmentJson']),
      trackingType: serializer.fromJson<String>(json['trackingType']),
      repLow: serializer.fromJson<int?>(json['repLow']),
      repHigh: serializer.fromJson<int?>(json['repHigh']),
      restSeconds: serializer.fromJson<int>(json['restSeconds']),
      instructions: serializer.fromJson<String?>(json['instructions']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      fatigueCost: serializer.fromJson<int>(json['fatigueCost']),
      loadType: serializer.fromJson<String>(json['loadType']),
      isCompound: serializer.fromJson<bool>(json['isCompound']),
      jointLoadJson: serializer.fromJson<String>(json['jointLoadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'primaryMuscle': serializer.toJson<String>(primaryMuscle),
      'secondaryMusclesJson': serializer.toJson<String>(secondaryMusclesJson),
      'pattern': serializer.toJson<String>(pattern),
      'equipmentJson': serializer.toJson<String>(equipmentJson),
      'trackingType': serializer.toJson<String>(trackingType),
      'repLow': serializer.toJson<int?>(repLow),
      'repHigh': serializer.toJson<int?>(repHigh),
      'restSeconds': serializer.toJson<int>(restSeconds),
      'instructions': serializer.toJson<String?>(instructions),
      'createdAt': serializer.toJson<String>(createdAt),
      'fatigueCost': serializer.toJson<int>(fatigueCost),
      'loadType': serializer.toJson<String>(loadType),
      'isCompound': serializer.toJson<bool>(isCompound),
      'jointLoadJson': serializer.toJson<String>(jointLoadJson),
    };
  }

  CustomExercise copyWith({
    String? id,
    String? name,
    String? primaryMuscle,
    String? secondaryMusclesJson,
    String? pattern,
    String? equipmentJson,
    String? trackingType,
    Value<int?> repLow = const Value.absent(),
    Value<int?> repHigh = const Value.absent(),
    int? restSeconds,
    Value<String?> instructions = const Value.absent(),
    String? createdAt,
    int? fatigueCost,
    String? loadType,
    bool? isCompound,
    String? jointLoadJson,
  }) => CustomExercise(
    id: id ?? this.id,
    name: name ?? this.name,
    primaryMuscle: primaryMuscle ?? this.primaryMuscle,
    secondaryMusclesJson: secondaryMusclesJson ?? this.secondaryMusclesJson,
    pattern: pattern ?? this.pattern,
    equipmentJson: equipmentJson ?? this.equipmentJson,
    trackingType: trackingType ?? this.trackingType,
    repLow: repLow.present ? repLow.value : this.repLow,
    repHigh: repHigh.present ? repHigh.value : this.repHigh,
    restSeconds: restSeconds ?? this.restSeconds,
    instructions: instructions.present ? instructions.value : this.instructions,
    createdAt: createdAt ?? this.createdAt,
    fatigueCost: fatigueCost ?? this.fatigueCost,
    loadType: loadType ?? this.loadType,
    isCompound: isCompound ?? this.isCompound,
    jointLoadJson: jointLoadJson ?? this.jointLoadJson,
  );
  CustomExercise copyWithCompanion(CustomExercisesCompanion data) {
    return CustomExercise(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      primaryMuscle:
          data.primaryMuscle.present
              ? data.primaryMuscle.value
              : this.primaryMuscle,
      secondaryMusclesJson:
          data.secondaryMusclesJson.present
              ? data.secondaryMusclesJson.value
              : this.secondaryMusclesJson,
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      equipmentJson:
          data.equipmentJson.present
              ? data.equipmentJson.value
              : this.equipmentJson,
      trackingType:
          data.trackingType.present
              ? data.trackingType.value
              : this.trackingType,
      repLow: data.repLow.present ? data.repLow.value : this.repLow,
      repHigh: data.repHigh.present ? data.repHigh.value : this.repHigh,
      restSeconds:
          data.restSeconds.present ? data.restSeconds.value : this.restSeconds,
      instructions:
          data.instructions.present
              ? data.instructions.value
              : this.instructions,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      fatigueCost:
          data.fatigueCost.present ? data.fatigueCost.value : this.fatigueCost,
      loadType: data.loadType.present ? data.loadType.value : this.loadType,
      isCompound:
          data.isCompound.present ? data.isCompound.value : this.isCompound,
      jointLoadJson:
          data.jointLoadJson.present
              ? data.jointLoadJson.value
              : this.jointLoadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomExercise(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('primaryMuscle: $primaryMuscle, ')
          ..write('secondaryMusclesJson: $secondaryMusclesJson, ')
          ..write('pattern: $pattern, ')
          ..write('equipmentJson: $equipmentJson, ')
          ..write('trackingType: $trackingType, ')
          ..write('repLow: $repLow, ')
          ..write('repHigh: $repHigh, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('instructions: $instructions, ')
          ..write('createdAt: $createdAt, ')
          ..write('fatigueCost: $fatigueCost, ')
          ..write('loadType: $loadType, ')
          ..write('isCompound: $isCompound, ')
          ..write('jointLoadJson: $jointLoadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    primaryMuscle,
    secondaryMusclesJson,
    pattern,
    equipmentJson,
    trackingType,
    repLow,
    repHigh,
    restSeconds,
    instructions,
    createdAt,
    fatigueCost,
    loadType,
    isCompound,
    jointLoadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomExercise &&
          other.id == this.id &&
          other.name == this.name &&
          other.primaryMuscle == this.primaryMuscle &&
          other.secondaryMusclesJson == this.secondaryMusclesJson &&
          other.pattern == this.pattern &&
          other.equipmentJson == this.equipmentJson &&
          other.trackingType == this.trackingType &&
          other.repLow == this.repLow &&
          other.repHigh == this.repHigh &&
          other.restSeconds == this.restSeconds &&
          other.instructions == this.instructions &&
          other.createdAt == this.createdAt &&
          other.fatigueCost == this.fatigueCost &&
          other.loadType == this.loadType &&
          other.isCompound == this.isCompound &&
          other.jointLoadJson == this.jointLoadJson);
}

class CustomExercisesCompanion extends UpdateCompanion<CustomExercise> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> primaryMuscle;
  final Value<String> secondaryMusclesJson;
  final Value<String> pattern;
  final Value<String> equipmentJson;
  final Value<String> trackingType;
  final Value<int?> repLow;
  final Value<int?> repHigh;
  final Value<int> restSeconds;
  final Value<String?> instructions;
  final Value<String> createdAt;
  final Value<int> fatigueCost;
  final Value<String> loadType;
  final Value<bool> isCompound;
  final Value<String> jointLoadJson;
  final Value<int> rowid;
  const CustomExercisesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.primaryMuscle = const Value.absent(),
    this.secondaryMusclesJson = const Value.absent(),
    this.pattern = const Value.absent(),
    this.equipmentJson = const Value.absent(),
    this.trackingType = const Value.absent(),
    this.repLow = const Value.absent(),
    this.repHigh = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.instructions = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.fatigueCost = const Value.absent(),
    this.loadType = const Value.absent(),
    this.isCompound = const Value.absent(),
    this.jointLoadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomExercisesCompanion.insert({
    required String id,
    required String name,
    required String primaryMuscle,
    this.secondaryMusclesJson = const Value.absent(),
    this.pattern = const Value.absent(),
    this.equipmentJson = const Value.absent(),
    this.trackingType = const Value.absent(),
    this.repLow = const Value.absent(),
    this.repHigh = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.instructions = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.fatigueCost = const Value.absent(),
    this.loadType = const Value.absent(),
    this.isCompound = const Value.absent(),
    this.jointLoadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       primaryMuscle = Value(primaryMuscle);
  static Insertable<CustomExercise> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? primaryMuscle,
    Expression<String>? secondaryMusclesJson,
    Expression<String>? pattern,
    Expression<String>? equipmentJson,
    Expression<String>? trackingType,
    Expression<int>? repLow,
    Expression<int>? repHigh,
    Expression<int>? restSeconds,
    Expression<String>? instructions,
    Expression<String>? createdAt,
    Expression<int>? fatigueCost,
    Expression<String>? loadType,
    Expression<bool>? isCompound,
    Expression<String>? jointLoadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (primaryMuscle != null) 'primary_muscle': primaryMuscle,
      if (secondaryMusclesJson != null)
        'secondary_muscles_json': secondaryMusclesJson,
      if (pattern != null) 'pattern': pattern,
      if (equipmentJson != null) 'equipment_json': equipmentJson,
      if (trackingType != null) 'tracking_type': trackingType,
      if (repLow != null) 'rep_low': repLow,
      if (repHigh != null) 'rep_high': repHigh,
      if (restSeconds != null) 'rest_seconds': restSeconds,
      if (instructions != null) 'instructions': instructions,
      if (createdAt != null) 'created_at': createdAt,
      if (fatigueCost != null) 'fatigue_cost': fatigueCost,
      if (loadType != null) 'load_type': loadType,
      if (isCompound != null) 'is_compound': isCompound,
      if (jointLoadJson != null) 'joint_load_json': jointLoadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomExercisesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? primaryMuscle,
    Value<String>? secondaryMusclesJson,
    Value<String>? pattern,
    Value<String>? equipmentJson,
    Value<String>? trackingType,
    Value<int?>? repLow,
    Value<int?>? repHigh,
    Value<int>? restSeconds,
    Value<String?>? instructions,
    Value<String>? createdAt,
    Value<int>? fatigueCost,
    Value<String>? loadType,
    Value<bool>? isCompound,
    Value<String>? jointLoadJson,
    Value<int>? rowid,
  }) {
    return CustomExercisesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      primaryMuscle: primaryMuscle ?? this.primaryMuscle,
      secondaryMusclesJson: secondaryMusclesJson ?? this.secondaryMusclesJson,
      pattern: pattern ?? this.pattern,
      equipmentJson: equipmentJson ?? this.equipmentJson,
      trackingType: trackingType ?? this.trackingType,
      repLow: repLow ?? this.repLow,
      repHigh: repHigh ?? this.repHigh,
      restSeconds: restSeconds ?? this.restSeconds,
      instructions: instructions ?? this.instructions,
      createdAt: createdAt ?? this.createdAt,
      fatigueCost: fatigueCost ?? this.fatigueCost,
      loadType: loadType ?? this.loadType,
      isCompound: isCompound ?? this.isCompound,
      jointLoadJson: jointLoadJson ?? this.jointLoadJson,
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
    if (primaryMuscle.present) {
      map['primary_muscle'] = Variable<String>(primaryMuscle.value);
    }
    if (secondaryMusclesJson.present) {
      map['secondary_muscles_json'] = Variable<String>(
        secondaryMusclesJson.value,
      );
    }
    if (pattern.present) {
      map['pattern'] = Variable<String>(pattern.value);
    }
    if (equipmentJson.present) {
      map['equipment_json'] = Variable<String>(equipmentJson.value);
    }
    if (trackingType.present) {
      map['tracking_type'] = Variable<String>(trackingType.value);
    }
    if (repLow.present) {
      map['rep_low'] = Variable<int>(repLow.value);
    }
    if (repHigh.present) {
      map['rep_high'] = Variable<int>(repHigh.value);
    }
    if (restSeconds.present) {
      map['rest_seconds'] = Variable<int>(restSeconds.value);
    }
    if (instructions.present) {
      map['instructions'] = Variable<String>(instructions.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (fatigueCost.present) {
      map['fatigue_cost'] = Variable<int>(fatigueCost.value);
    }
    if (loadType.present) {
      map['load_type'] = Variable<String>(loadType.value);
    }
    if (isCompound.present) {
      map['is_compound'] = Variable<bool>(isCompound.value);
    }
    if (jointLoadJson.present) {
      map['joint_load_json'] = Variable<String>(jointLoadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomExercisesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('primaryMuscle: $primaryMuscle, ')
          ..write('secondaryMusclesJson: $secondaryMusclesJson, ')
          ..write('pattern: $pattern, ')
          ..write('equipmentJson: $equipmentJson, ')
          ..write('trackingType: $trackingType, ')
          ..write('repLow: $repLow, ')
          ..write('repHigh: $repHigh, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('instructions: $instructions, ')
          ..write('createdAt: $createdAt, ')
          ..write('fatigueCost: $fatigueCost, ')
          ..write('loadType: $loadType, ')
          ..write('isCompound: $isCompound, ')
          ..write('jointLoadJson: $jointLoadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExerciseGymSetupsTable extends ExerciseGymSetups
    with TableInfo<$ExerciseGymSetupsTable, ExerciseGymSetup> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExerciseGymSetupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _equipmentProfileIdMeta =
      const VerificationMeta('equipmentProfileId');
  @override
  late final GeneratedColumn<String> equipmentProfileId =
      GeneratedColumn<String>(
        'equipment_profile_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _setupNoteMeta = const VerificationMeta(
    'setupNote',
  );
  @override
  late final GeneratedColumn<String> setupNote = GeneratedColumn<String>(
    'setup_note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    exerciseId,
    equipmentProfileId,
    setupNote,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exercise_gym_setups';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExerciseGymSetup> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('equipment_profile_id')) {
      context.handle(
        _equipmentProfileIdMeta,
        equipmentProfileId.isAcceptableOrUnknown(
          data['equipment_profile_id']!,
          _equipmentProfileIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_equipmentProfileIdMeta);
    }
    if (data.containsKey('setup_note')) {
      context.handle(
        _setupNoteMeta,
        setupNote.isAcceptableOrUnknown(data['setup_note']!, _setupNoteMeta),
      );
    } else if (isInserting) {
      context.missing(_setupNoteMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {exerciseId, equipmentProfileId};
  @override
  ExerciseGymSetup map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExerciseGymSetup(
      exerciseId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}exercise_id'],
          )!,
      equipmentProfileId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}equipment_profile_id'],
          )!,
      setupNote:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}setup_note'],
          )!,
      updatedAt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}updated_at'],
          )!,
    );
  }

  @override
  $ExerciseGymSetupsTable createAlias(String alias) {
    return $ExerciseGymSetupsTable(attachedDatabase, alias);
  }
}

class ExerciseGymSetup extends DataClass
    implements Insertable<ExerciseGymSetup> {
  final String exerciseId;
  final String equipmentProfileId;
  final String setupNote;
  final String updatedAt;
  const ExerciseGymSetup({
    required this.exerciseId,
    required this.equipmentProfileId,
    required this.setupNote,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['exercise_id'] = Variable<String>(exerciseId);
    map['equipment_profile_id'] = Variable<String>(equipmentProfileId);
    map['setup_note'] = Variable<String>(setupNote);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  ExerciseGymSetupsCompanion toCompanion(bool nullToAbsent) {
    return ExerciseGymSetupsCompanion(
      exerciseId: Value(exerciseId),
      equipmentProfileId: Value(equipmentProfileId),
      setupNote: Value(setupNote),
      updatedAt: Value(updatedAt),
    );
  }

  factory ExerciseGymSetup.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExerciseGymSetup(
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      equipmentProfileId: serializer.fromJson<String>(
        json['equipmentProfileId'],
      ),
      setupNote: serializer.fromJson<String>(json['setupNote']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'exerciseId': serializer.toJson<String>(exerciseId),
      'equipmentProfileId': serializer.toJson<String>(equipmentProfileId),
      'setupNote': serializer.toJson<String>(setupNote),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  ExerciseGymSetup copyWith({
    String? exerciseId,
    String? equipmentProfileId,
    String? setupNote,
    String? updatedAt,
  }) => ExerciseGymSetup(
    exerciseId: exerciseId ?? this.exerciseId,
    equipmentProfileId: equipmentProfileId ?? this.equipmentProfileId,
    setupNote: setupNote ?? this.setupNote,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ExerciseGymSetup copyWithCompanion(ExerciseGymSetupsCompanion data) {
    return ExerciseGymSetup(
      exerciseId:
          data.exerciseId.present ? data.exerciseId.value : this.exerciseId,
      equipmentProfileId:
          data.equipmentProfileId.present
              ? data.equipmentProfileId.value
              : this.equipmentProfileId,
      setupNote: data.setupNote.present ? data.setupNote.value : this.setupNote,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseGymSetup(')
          ..write('exerciseId: $exerciseId, ')
          ..write('equipmentProfileId: $equipmentProfileId, ')
          ..write('setupNote: $setupNote, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(exerciseId, equipmentProfileId, setupNote, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExerciseGymSetup &&
          other.exerciseId == this.exerciseId &&
          other.equipmentProfileId == this.equipmentProfileId &&
          other.setupNote == this.setupNote &&
          other.updatedAt == this.updatedAt);
}

class ExerciseGymSetupsCompanion extends UpdateCompanion<ExerciseGymSetup> {
  final Value<String> exerciseId;
  final Value<String> equipmentProfileId;
  final Value<String> setupNote;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const ExerciseGymSetupsCompanion({
    this.exerciseId = const Value.absent(),
    this.equipmentProfileId = const Value.absent(),
    this.setupNote = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExerciseGymSetupsCompanion.insert({
    required String exerciseId,
    required String equipmentProfileId,
    required String setupNote,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : exerciseId = Value(exerciseId),
       equipmentProfileId = Value(equipmentProfileId),
       setupNote = Value(setupNote);
  static Insertable<ExerciseGymSetup> custom({
    Expression<String>? exerciseId,
    Expression<String>? equipmentProfileId,
    Expression<String>? setupNote,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (equipmentProfileId != null)
        'equipment_profile_id': equipmentProfileId,
      if (setupNote != null) 'setup_note': setupNote,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExerciseGymSetupsCompanion copyWith({
    Value<String>? exerciseId,
    Value<String>? equipmentProfileId,
    Value<String>? setupNote,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return ExerciseGymSetupsCompanion(
      exerciseId: exerciseId ?? this.exerciseId,
      equipmentProfileId: equipmentProfileId ?? this.equipmentProfileId,
      setupNote: setupNote ?? this.setupNote,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (equipmentProfileId.present) {
      map['equipment_profile_id'] = Variable<String>(equipmentProfileId.value);
    }
    if (setupNote.present) {
      map['setup_note'] = Variable<String>(setupNote.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseGymSetupsCompanion(')
          ..write('exerciseId: $exerciseId, ')
          ..write('equipmentProfileId: $equipmentProfileId, ')
          ..write('setupNote: $setupNote, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $WorkoutSessionsTable workoutSessions = $WorkoutSessionsTable(
    this,
  );
  late final $WorkoutBlocksTable workoutBlocks = $WorkoutBlocksTable(this);
  late final $LoggedSetsTable loggedSets = $LoggedSetsTable(this);
  late final $EquipmentProfilesTable equipmentProfiles =
      $EquipmentProfilesTable(this);
  late final $UserSettingsTable userSettings = $UserSettingsTable(this);
  late final $WorkoutTemplatesTable workoutTemplates = $WorkoutTemplatesTable(
    this,
  );
  late final $BodyMetricsTable bodyMetrics = $BodyMetricsTable(this);
  late final $MealLogsTable mealLogs = $MealLogsTable(this);
  late final $CustomExercisesTable customExercises = $CustomExercisesTable(
    this,
  );
  late final $ExerciseGymSetupsTable exerciseGymSetups =
      $ExerciseGymSetupsTable(this);
  late final Index idxWorkoutSessionsDateStatus = Index(
    'idx_workout_sessions_date_status',
    'CREATE INDEX idx_workout_sessions_date_status ON workout_sessions (date, status)',
  );
  late final Index idxWorkoutSessionsPlanStatus = Index(
    'idx_workout_sessions_plan_status',
    'CREATE INDEX idx_workout_sessions_plan_status ON workout_sessions (plan_id, status)',
  );
  late final Index idxWorkoutBlocksSessionOrder = Index(
    'idx_workout_blocks_session_order',
    'CREATE INDEX idx_workout_blocks_session_order ON workout_blocks (session_id, order_index)',
  );
  late final Index idxLoggedSetsSessionOrder = Index(
    'idx_logged_sets_session_order',
    'CREATE INDEX idx_logged_sets_session_order ON logged_sets (session_id, order_index)',
  );
  late final Index idxLoggedSetsExerciseComplete = Index(
    'idx_logged_sets_exercise_complete',
    'CREATE INDEX idx_logged_sets_exercise_complete ON logged_sets (exercise_id, is_complete)',
  );
  late final Index idxLoggedSetsBlock = Index(
    'idx_logged_sets_block',
    'CREATE INDEX idx_logged_sets_block ON logged_sets (block_id)',
  );
  late final Index idxBodyMetricsDate = Index(
    'idx_body_metrics_date',
    'CREATE INDEX idx_body_metrics_date ON body_metrics (date)',
  );
  late final Index idxMealLogsDate = Index(
    'idx_meal_logs_date',
    'CREATE INDEX idx_meal_logs_date ON meal_logs (date)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    workoutSessions,
    workoutBlocks,
    loggedSets,
    equipmentProfiles,
    userSettings,
    workoutTemplates,
    bodyMetrics,
    mealLogs,
    customExercises,
    exerciseGymSetups,
    idxWorkoutSessionsDateStatus,
    idxWorkoutSessionsPlanStatus,
    idxWorkoutBlocksSessionOrder,
    idxLoggedSetsSessionOrder,
    idxLoggedSetsExerciseComplete,
    idxLoggedSetsBlock,
    idxBodyMetricsDate,
    idxMealLogsDate,
  ];
}

typedef $$WorkoutSessionsTableCreateCompanionBuilder =
    WorkoutSessionsCompanion Function({
      required String id,
      required String date,
      Value<String?> startedAt,
      Value<String?> completedAt,
      required String title,
      Value<String> source,
      Value<String> status,
      Value<String?> planId,
      Value<String?> planSessionId,
      Value<String?> templateId,
      Value<String?> equipmentProfileId,
      Value<String?> location,
      Value<double?> sessionRpe,
      Value<double?> bodyweightKg,
      Value<String?> notes,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });
typedef $$WorkoutSessionsTableUpdateCompanionBuilder =
    WorkoutSessionsCompanion Function({
      Value<String> id,
      Value<String> date,
      Value<String?> startedAt,
      Value<String?> completedAt,
      Value<String> title,
      Value<String> source,
      Value<String> status,
      Value<String?> planId,
      Value<String?> planSessionId,
      Value<String?> templateId,
      Value<String?> equipmentProfileId,
      Value<String?> location,
      Value<double?> sessionRpe,
      Value<double?> bodyweightKg,
      Value<String?> notes,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });

class $$WorkoutSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableFilterComposer({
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

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get planId => $composableBuilder(
    column: $table.planId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get planSessionId => $composableBuilder(
    column: $table.planSessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipmentProfileId => $composableBuilder(
    column: $table.equipmentProfileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sessionRpe => $composableBuilder(
    column: $table.sessionRpe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get bodyweightKg => $composableBuilder(
    column: $table.bodyweightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkoutSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableOrderingComposer({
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

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get planId => $composableBuilder(
    column: $table.planId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get planSessionId => $composableBuilder(
    column: $table.planSessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipmentProfileId => $composableBuilder(
    column: $table.equipmentProfileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sessionRpe => $composableBuilder(
    column: $table.sessionRpe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get bodyweightKg => $composableBuilder(
    column: $table.bodyweightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkoutSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get planId =>
      $composableBuilder(column: $table.planId, builder: (column) => column);

  GeneratedColumn<String> get planSessionId => $composableBuilder(
    column: $table.planSessionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equipmentProfileId => $composableBuilder(
    column: $table.equipmentProfileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<double> get sessionRpe => $composableBuilder(
    column: $table.sessionRpe,
    builder: (column) => column,
  );

  GeneratedColumn<double> get bodyweightKg => $composableBuilder(
    column: $table.bodyweightKg,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);
}

class $$WorkoutSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutSessionsTable,
          WorkoutSession,
          $$WorkoutSessionsTableFilterComposer,
          $$WorkoutSessionsTableOrderingComposer,
          $$WorkoutSessionsTableAnnotationComposer,
          $$WorkoutSessionsTableCreateCompanionBuilder,
          $$WorkoutSessionsTableUpdateCompanionBuilder,
          (
            WorkoutSession,
            BaseReferences<
              _$AppDatabase,
              $WorkoutSessionsTable,
              WorkoutSession
            >,
          ),
          WorkoutSession,
          PrefetchHooks Function()
        > {
  $$WorkoutSessionsTableTableManager(
    _$AppDatabase db,
    $WorkoutSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () =>
                  $$WorkoutSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$WorkoutSessionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$WorkoutSessionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String?> startedAt = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> planId = const Value.absent(),
                Value<String?> planSessionId = const Value.absent(),
                Value<String?> templateId = const Value.absent(),
                Value<String?> equipmentProfileId = const Value.absent(),
                Value<String?> location = const Value.absent(),
                Value<double?> sessionRpe = const Value.absent(),
                Value<double?> bodyweightKg = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSessionsCompanion(
                id: id,
                date: date,
                startedAt: startedAt,
                completedAt: completedAt,
                title: title,
                source: source,
                status: status,
                planId: planId,
                planSessionId: planSessionId,
                templateId: templateId,
                equipmentProfileId: equipmentProfileId,
                location: location,
                sessionRpe: sessionRpe,
                bodyweightKg: bodyweightKg,
                notes: notes,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String date,
                Value<String?> startedAt = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                required String title,
                Value<String> source = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> planId = const Value.absent(),
                Value<String?> planSessionId = const Value.absent(),
                Value<String?> templateId = const Value.absent(),
                Value<String?> equipmentProfileId = const Value.absent(),
                Value<String?> location = const Value.absent(),
                Value<double?> sessionRpe = const Value.absent(),
                Value<double?> bodyweightKg = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSessionsCompanion.insert(
                id: id,
                date: date,
                startedAt: startedAt,
                completedAt: completedAt,
                title: title,
                source: source,
                status: status,
                planId: planId,
                planSessionId: planSessionId,
                templateId: templateId,
                equipmentProfileId: equipmentProfileId,
                location: location,
                sessionRpe: sessionRpe,
                bodyweightKg: bodyweightKg,
                notes: notes,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkoutSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutSessionsTable,
      WorkoutSession,
      $$WorkoutSessionsTableFilterComposer,
      $$WorkoutSessionsTableOrderingComposer,
      $$WorkoutSessionsTableAnnotationComposer,
      $$WorkoutSessionsTableCreateCompanionBuilder,
      $$WorkoutSessionsTableUpdateCompanionBuilder,
      (
        WorkoutSession,
        BaseReferences<_$AppDatabase, $WorkoutSessionsTable, WorkoutSession>,
      ),
      WorkoutSession,
      PrefetchHooks Function()
    >;
typedef $$WorkoutBlocksTableCreateCompanionBuilder =
    WorkoutBlocksCompanion Function({
      required String id,
      required String sessionId,
      required int orderIndex,
      Value<String> blockType,
      Value<String?> title,
      Value<int?> timeCapSec,
      Value<int?> roundsTarget,
      Value<int?> roundsCompleted,
      Value<int?> extraReps,
      Value<int?> durationSec,
      Value<int?> restBetweenRoundsSec,
      Value<String?> notes,
      Value<int> rowid,
    });
typedef $$WorkoutBlocksTableUpdateCompanionBuilder =
    WorkoutBlocksCompanion Function({
      Value<String> id,
      Value<String> sessionId,
      Value<int> orderIndex,
      Value<String> blockType,
      Value<String?> title,
      Value<int?> timeCapSec,
      Value<int?> roundsTarget,
      Value<int?> roundsCompleted,
      Value<int?> extraReps,
      Value<int?> durationSec,
      Value<int?> restBetweenRoundsSec,
      Value<String?> notes,
      Value<int> rowid,
    });

class $$WorkoutBlocksTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutBlocksTable> {
  $$WorkoutBlocksTableFilterComposer({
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

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get blockType => $composableBuilder(
    column: $table.blockType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeCapSec => $composableBuilder(
    column: $table.timeCapSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get roundsTarget => $composableBuilder(
    column: $table.roundsTarget,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get roundsCompleted => $composableBuilder(
    column: $table.roundsCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get extraReps => $composableBuilder(
    column: $table.extraReps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restBetweenRoundsSec => $composableBuilder(
    column: $table.restBetweenRoundsSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkoutBlocksTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutBlocksTable> {
  $$WorkoutBlocksTableOrderingComposer({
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

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get blockType => $composableBuilder(
    column: $table.blockType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeCapSec => $composableBuilder(
    column: $table.timeCapSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get roundsTarget => $composableBuilder(
    column: $table.roundsTarget,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get roundsCompleted => $composableBuilder(
    column: $table.roundsCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get extraReps => $composableBuilder(
    column: $table.extraReps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restBetweenRoundsSec => $composableBuilder(
    column: $table.restBetweenRoundsSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkoutBlocksTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutBlocksTable> {
  $$WorkoutBlocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get blockType =>
      $composableBuilder(column: $table.blockType, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get timeCapSec => $composableBuilder(
    column: $table.timeCapSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get roundsTarget => $composableBuilder(
    column: $table.roundsTarget,
    builder: (column) => column,
  );

  GeneratedColumn<int> get roundsCompleted => $composableBuilder(
    column: $table.roundsCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<int> get extraReps =>
      $composableBuilder(column: $table.extraReps, builder: (column) => column);

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restBetweenRoundsSec => $composableBuilder(
    column: $table.restBetweenRoundsSec,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);
}

class $$WorkoutBlocksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutBlocksTable,
          WorkoutBlock,
          $$WorkoutBlocksTableFilterComposer,
          $$WorkoutBlocksTableOrderingComposer,
          $$WorkoutBlocksTableAnnotationComposer,
          $$WorkoutBlocksTableCreateCompanionBuilder,
          $$WorkoutBlocksTableUpdateCompanionBuilder,
          (
            WorkoutBlock,
            BaseReferences<_$AppDatabase, $WorkoutBlocksTable, WorkoutBlock>,
          ),
          WorkoutBlock,
          PrefetchHooks Function()
        > {
  $$WorkoutBlocksTableTableManager(_$AppDatabase db, $WorkoutBlocksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$WorkoutBlocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () =>
                  $$WorkoutBlocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () => $$WorkoutBlocksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<String> blockType = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int?> timeCapSec = const Value.absent(),
                Value<int?> roundsTarget = const Value.absent(),
                Value<int?> roundsCompleted = const Value.absent(),
                Value<int?> extraReps = const Value.absent(),
                Value<int?> durationSec = const Value.absent(),
                Value<int?> restBetweenRoundsSec = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutBlocksCompanion(
                id: id,
                sessionId: sessionId,
                orderIndex: orderIndex,
                blockType: blockType,
                title: title,
                timeCapSec: timeCapSec,
                roundsTarget: roundsTarget,
                roundsCompleted: roundsCompleted,
                extraReps: extraReps,
                durationSec: durationSec,
                restBetweenRoundsSec: restBetweenRoundsSec,
                notes: notes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sessionId,
                required int orderIndex,
                Value<String> blockType = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int?> timeCapSec = const Value.absent(),
                Value<int?> roundsTarget = const Value.absent(),
                Value<int?> roundsCompleted = const Value.absent(),
                Value<int?> extraReps = const Value.absent(),
                Value<int?> durationSec = const Value.absent(),
                Value<int?> restBetweenRoundsSec = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutBlocksCompanion.insert(
                id: id,
                sessionId: sessionId,
                orderIndex: orderIndex,
                blockType: blockType,
                title: title,
                timeCapSec: timeCapSec,
                roundsTarget: roundsTarget,
                roundsCompleted: roundsCompleted,
                extraReps: extraReps,
                durationSec: durationSec,
                restBetweenRoundsSec: restBetweenRoundsSec,
                notes: notes,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkoutBlocksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutBlocksTable,
      WorkoutBlock,
      $$WorkoutBlocksTableFilterComposer,
      $$WorkoutBlocksTableOrderingComposer,
      $$WorkoutBlocksTableAnnotationComposer,
      $$WorkoutBlocksTableCreateCompanionBuilder,
      $$WorkoutBlocksTableUpdateCompanionBuilder,
      (
        WorkoutBlock,
        BaseReferences<_$AppDatabase, $WorkoutBlocksTable, WorkoutBlock>,
      ),
      WorkoutBlock,
      PrefetchHooks Function()
    >;
typedef $$LoggedSetsTableCreateCompanionBuilder =
    LoggedSetsCompanion Function({
      required String id,
      required String sessionId,
      required String blockId,
      required String exerciseId,
      required int orderIndex,
      Value<String> setType,
      Value<double?> weightKg,
      Value<int?> reps,
      Value<int?> durationSec,
      Value<double?> distanceM,
      Value<double?> rir,
      Value<int?> restSec,
      Value<int> isComplete,
      Value<String?> completedAt,
      Value<int> isPr,
      Value<String?> parentSetId,
      Value<int?> dropIndex,
      Value<String?> notes,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });
typedef $$LoggedSetsTableUpdateCompanionBuilder =
    LoggedSetsCompanion Function({
      Value<String> id,
      Value<String> sessionId,
      Value<String> blockId,
      Value<String> exerciseId,
      Value<int> orderIndex,
      Value<String> setType,
      Value<double?> weightKg,
      Value<int?> reps,
      Value<int?> durationSec,
      Value<double?> distanceM,
      Value<double?> rir,
      Value<int?> restSec,
      Value<int> isComplete,
      Value<String?> completedAt,
      Value<int> isPr,
      Value<String?> parentSetId,
      Value<int?> dropIndex,
      Value<String?> notes,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });

class $$LoggedSetsTableFilterComposer
    extends Composer<_$AppDatabase, $LoggedSetsTable> {
  $$LoggedSetsTableFilterComposer({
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

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get blockId => $composableBuilder(
    column: $table.blockId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rir => $composableBuilder(
    column: $table.rir,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSec => $composableBuilder(
    column: $table.restSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isPr => $composableBuilder(
    column: $table.isPr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentSetId => $composableBuilder(
    column: $table.parentSetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dropIndex => $composableBuilder(
    column: $table.dropIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LoggedSetsTableOrderingComposer
    extends Composer<_$AppDatabase, $LoggedSetsTable> {
  $$LoggedSetsTableOrderingComposer({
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

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get blockId => $composableBuilder(
    column: $table.blockId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rir => $composableBuilder(
    column: $table.rir,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSec => $composableBuilder(
    column: $table.restSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isPr => $composableBuilder(
    column: $table.isPr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentSetId => $composableBuilder(
    column: $table.parentSetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dropIndex => $composableBuilder(
    column: $table.dropIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LoggedSetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LoggedSetsTable> {
  $$LoggedSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get blockId =>
      $composableBuilder(column: $table.blockId, builder: (column) => column);

  GeneratedColumn<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get setType =>
      $composableBuilder(column: $table.setType, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<double> get rir =>
      $composableBuilder(column: $table.rir, builder: (column) => column);

  GeneratedColumn<int> get restSec =>
      $composableBuilder(column: $table.restSec, builder: (column) => column);

  GeneratedColumn<int> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => column,
  );

  GeneratedColumn<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get isPr =>
      $composableBuilder(column: $table.isPr, builder: (column) => column);

  GeneratedColumn<String> get parentSetId => $composableBuilder(
    column: $table.parentSetId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dropIndex =>
      $composableBuilder(column: $table.dropIndex, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);
}

class $$LoggedSetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LoggedSetsTable,
          LoggedSet,
          $$LoggedSetsTableFilterComposer,
          $$LoggedSetsTableOrderingComposer,
          $$LoggedSetsTableAnnotationComposer,
          $$LoggedSetsTableCreateCompanionBuilder,
          $$LoggedSetsTableUpdateCompanionBuilder,
          (
            LoggedSet,
            BaseReferences<_$AppDatabase, $LoggedSetsTable, LoggedSet>,
          ),
          LoggedSet,
          PrefetchHooks Function()
        > {
  $$LoggedSetsTableTableManager(_$AppDatabase db, $LoggedSetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$LoggedSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$LoggedSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () => $$LoggedSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> blockId = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<String> setType = const Value.absent(),
                Value<double?> weightKg = const Value.absent(),
                Value<int?> reps = const Value.absent(),
                Value<int?> durationSec = const Value.absent(),
                Value<double?> distanceM = const Value.absent(),
                Value<double?> rir = const Value.absent(),
                Value<int?> restSec = const Value.absent(),
                Value<int> isComplete = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                Value<int> isPr = const Value.absent(),
                Value<String?> parentSetId = const Value.absent(),
                Value<int?> dropIndex = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LoggedSetsCompanion(
                id: id,
                sessionId: sessionId,
                blockId: blockId,
                exerciseId: exerciseId,
                orderIndex: orderIndex,
                setType: setType,
                weightKg: weightKg,
                reps: reps,
                durationSec: durationSec,
                distanceM: distanceM,
                rir: rir,
                restSec: restSec,
                isComplete: isComplete,
                completedAt: completedAt,
                isPr: isPr,
                parentSetId: parentSetId,
                dropIndex: dropIndex,
                notes: notes,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sessionId,
                required String blockId,
                required String exerciseId,
                required int orderIndex,
                Value<String> setType = const Value.absent(),
                Value<double?> weightKg = const Value.absent(),
                Value<int?> reps = const Value.absent(),
                Value<int?> durationSec = const Value.absent(),
                Value<double?> distanceM = const Value.absent(),
                Value<double?> rir = const Value.absent(),
                Value<int?> restSec = const Value.absent(),
                Value<int> isComplete = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                Value<int> isPr = const Value.absent(),
                Value<String?> parentSetId = const Value.absent(),
                Value<int?> dropIndex = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LoggedSetsCompanion.insert(
                id: id,
                sessionId: sessionId,
                blockId: blockId,
                exerciseId: exerciseId,
                orderIndex: orderIndex,
                setType: setType,
                weightKg: weightKg,
                reps: reps,
                durationSec: durationSec,
                distanceM: distanceM,
                rir: rir,
                restSec: restSec,
                isComplete: isComplete,
                completedAt: completedAt,
                isPr: isPr,
                parentSetId: parentSetId,
                dropIndex: dropIndex,
                notes: notes,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LoggedSetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LoggedSetsTable,
      LoggedSet,
      $$LoggedSetsTableFilterComposer,
      $$LoggedSetsTableOrderingComposer,
      $$LoggedSetsTableAnnotationComposer,
      $$LoggedSetsTableCreateCompanionBuilder,
      $$LoggedSetsTableUpdateCompanionBuilder,
      (LoggedSet, BaseReferences<_$AppDatabase, $LoggedSetsTable, LoggedSet>),
      LoggedSet,
      PrefetchHooks Function()
    >;
typedef $$EquipmentProfilesTableCreateCompanionBuilder =
    EquipmentProfilesCompanion Function({
      required String id,
      required String name,
      Value<String> availableJson,
      Value<bool> isCustom,
      Value<bool> isActive,
      Value<String> updatedAt,
      Value<int> rowid,
    });
typedef $$EquipmentProfilesTableUpdateCompanionBuilder =
    EquipmentProfilesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> availableJson,
      Value<bool> isCustom,
      Value<bool> isActive,
      Value<String> updatedAt,
      Value<int> rowid,
    });

class $$EquipmentProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $EquipmentProfilesTable> {
  $$EquipmentProfilesTableFilterComposer({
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

  ColumnFilters<String> get availableJson => $composableBuilder(
    column: $table.availableJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCustom => $composableBuilder(
    column: $table.isCustom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EquipmentProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $EquipmentProfilesTable> {
  $$EquipmentProfilesTableOrderingComposer({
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

  ColumnOrderings<String> get availableJson => $composableBuilder(
    column: $table.availableJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCustom => $composableBuilder(
    column: $table.isCustom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EquipmentProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EquipmentProfilesTable> {
  $$EquipmentProfilesTableAnnotationComposer({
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

  GeneratedColumn<String> get availableJson => $composableBuilder(
    column: $table.availableJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCustom =>
      $composableBuilder(column: $table.isCustom, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$EquipmentProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EquipmentProfilesTable,
          EquipmentProfile,
          $$EquipmentProfilesTableFilterComposer,
          $$EquipmentProfilesTableOrderingComposer,
          $$EquipmentProfilesTableAnnotationComposer,
          $$EquipmentProfilesTableCreateCompanionBuilder,
          $$EquipmentProfilesTableUpdateCompanionBuilder,
          (
            EquipmentProfile,
            BaseReferences<
              _$AppDatabase,
              $EquipmentProfilesTable,
              EquipmentProfile
            >,
          ),
          EquipmentProfile,
          PrefetchHooks Function()
        > {
  $$EquipmentProfilesTableTableManager(
    _$AppDatabase db,
    $EquipmentProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$EquipmentProfilesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer:
              () => $$EquipmentProfilesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$EquipmentProfilesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> availableJson = const Value.absent(),
                Value<bool> isCustom = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EquipmentProfilesCompanion(
                id: id,
                name: name,
                availableJson: availableJson,
                isCustom: isCustom,
                isActive: isActive,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> availableJson = const Value.absent(),
                Value<bool> isCustom = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EquipmentProfilesCompanion.insert(
                id: id,
                name: name,
                availableJson: availableJson,
                isCustom: isCustom,
                isActive: isActive,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EquipmentProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EquipmentProfilesTable,
      EquipmentProfile,
      $$EquipmentProfilesTableFilterComposer,
      $$EquipmentProfilesTableOrderingComposer,
      $$EquipmentProfilesTableAnnotationComposer,
      $$EquipmentProfilesTableCreateCompanionBuilder,
      $$EquipmentProfilesTableUpdateCompanionBuilder,
      (
        EquipmentProfile,
        BaseReferences<
          _$AppDatabase,
          $EquipmentProfilesTable,
          EquipmentProfile
        >,
      ),
      EquipmentProfile,
      PrefetchHooks Function()
    >;
typedef $$UserSettingsTableCreateCompanionBuilder =
    UserSettingsCompanion Function({
      required String key,
      required String valueJson,
      Value<int> rowid,
    });
typedef $$UserSettingsTableUpdateCompanionBuilder =
    UserSettingsCompanion Function({
      Value<String> key,
      Value<String> valueJson,
      Value<int> rowid,
    });

class $$UserSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);
}

class $$UserSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserSettingsTable,
          UserSetting,
          $$UserSettingsTableFilterComposer,
          $$UserSettingsTableOrderingComposer,
          $$UserSettingsTableAnnotationComposer,
          $$UserSettingsTableCreateCompanionBuilder,
          $$UserSettingsTableUpdateCompanionBuilder,
          (
            UserSetting,
            BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
          ),
          UserSetting,
          PrefetchHooks Function()
        > {
  $$UserSettingsTableTableManager(_$AppDatabase db, $UserSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$UserSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$UserSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () =>
                  $$UserSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> valueJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion(
                key: key,
                valueJson: valueJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String valueJson,
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion.insert(
                key: key,
                valueJson: valueJson,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserSettingsTable,
      UserSetting,
      $$UserSettingsTableFilterComposer,
      $$UserSettingsTableOrderingComposer,
      $$UserSettingsTableAnnotationComposer,
      $$UserSettingsTableCreateCompanionBuilder,
      $$UserSettingsTableUpdateCompanionBuilder,
      (
        UserSetting,
        BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
      ),
      UserSetting,
      PrefetchHooks Function()
    >;
typedef $$WorkoutTemplatesTableCreateCompanionBuilder =
    WorkoutTemplatesCompanion Function({
      required String id,
      required String name,
      Value<String> summary,
      Value<String> exerciseIdsJson,
      Value<String?> rawTemplateJson,
      Value<int> rowid,
    });
typedef $$WorkoutTemplatesTableUpdateCompanionBuilder =
    WorkoutTemplatesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> summary,
      Value<String> exerciseIdsJson,
      Value<String?> rawTemplateJson,
      Value<int> rowid,
    });

class $$WorkoutTemplatesTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutTemplatesTable> {
  $$WorkoutTemplatesTableFilterComposer({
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

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exerciseIdsJson => $composableBuilder(
    column: $table.exerciseIdsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawTemplateJson => $composableBuilder(
    column: $table.rawTemplateJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkoutTemplatesTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutTemplatesTable> {
  $$WorkoutTemplatesTableOrderingComposer({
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

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exerciseIdsJson => $composableBuilder(
    column: $table.exerciseIdsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawTemplateJson => $composableBuilder(
    column: $table.rawTemplateJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkoutTemplatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutTemplatesTable> {
  $$WorkoutTemplatesTableAnnotationComposer({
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

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get exerciseIdsJson => $composableBuilder(
    column: $table.exerciseIdsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rawTemplateJson => $composableBuilder(
    column: $table.rawTemplateJson,
    builder: (column) => column,
  );
}

class $$WorkoutTemplatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutTemplatesTable,
          WorkoutTemplate,
          $$WorkoutTemplatesTableFilterComposer,
          $$WorkoutTemplatesTableOrderingComposer,
          $$WorkoutTemplatesTableAnnotationComposer,
          $$WorkoutTemplatesTableCreateCompanionBuilder,
          $$WorkoutTemplatesTableUpdateCompanionBuilder,
          (
            WorkoutTemplate,
            BaseReferences<
              _$AppDatabase,
              $WorkoutTemplatesTable,
              WorkoutTemplate
            >,
          ),
          WorkoutTemplate,
          PrefetchHooks Function()
        > {
  $$WorkoutTemplatesTableTableManager(
    _$AppDatabase db,
    $WorkoutTemplatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () =>
                  $$WorkoutTemplatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$WorkoutTemplatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$WorkoutTemplatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> summary = const Value.absent(),
                Value<String> exerciseIdsJson = const Value.absent(),
                Value<String?> rawTemplateJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutTemplatesCompanion(
                id: id,
                name: name,
                summary: summary,
                exerciseIdsJson: exerciseIdsJson,
                rawTemplateJson: rawTemplateJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> summary = const Value.absent(),
                Value<String> exerciseIdsJson = const Value.absent(),
                Value<String?> rawTemplateJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutTemplatesCompanion.insert(
                id: id,
                name: name,
                summary: summary,
                exerciseIdsJson: exerciseIdsJson,
                rawTemplateJson: rawTemplateJson,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkoutTemplatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutTemplatesTable,
      WorkoutTemplate,
      $$WorkoutTemplatesTableFilterComposer,
      $$WorkoutTemplatesTableOrderingComposer,
      $$WorkoutTemplatesTableAnnotationComposer,
      $$WorkoutTemplatesTableCreateCompanionBuilder,
      $$WorkoutTemplatesTableUpdateCompanionBuilder,
      (
        WorkoutTemplate,
        BaseReferences<_$AppDatabase, $WorkoutTemplatesTable, WorkoutTemplate>,
      ),
      WorkoutTemplate,
      PrefetchHooks Function()
    >;
typedef $$BodyMetricsTableCreateCompanionBuilder =
    BodyMetricsCompanion Function({
      required String id,
      required String date,
      required double weightKg,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });
typedef $$BodyMetricsTableUpdateCompanionBuilder =
    BodyMetricsCompanion Function({
      Value<String> id,
      Value<String> date,
      Value<double> weightKg,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });

class $$BodyMetricsTableFilterComposer
    extends Composer<_$AppDatabase, $BodyMetricsTable> {
  $$BodyMetricsTableFilterComposer({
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

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BodyMetricsTableOrderingComposer
    extends Composer<_$AppDatabase, $BodyMetricsTable> {
  $$BodyMetricsTableOrderingComposer({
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

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BodyMetricsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BodyMetricsTable> {
  $$BodyMetricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);
}

class $$BodyMetricsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BodyMetricsTable,
          BodyMetric,
          $$BodyMetricsTableFilterComposer,
          $$BodyMetricsTableOrderingComposer,
          $$BodyMetricsTableAnnotationComposer,
          $$BodyMetricsTableCreateCompanionBuilder,
          $$BodyMetricsTableUpdateCompanionBuilder,
          (
            BodyMetric,
            BaseReferences<_$AppDatabase, $BodyMetricsTable, BodyMetric>,
          ),
          BodyMetric,
          PrefetchHooks Function()
        > {
  $$BodyMetricsTableTableManager(_$AppDatabase db, $BodyMetricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$BodyMetricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$BodyMetricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () =>
                  $$BodyMetricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double> weightKg = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BodyMetricsCompanion(
                id: id,
                date: date,
                weightKg: weightKg,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String date,
                required double weightKg,
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BodyMetricsCompanion.insert(
                id: id,
                date: date,
                weightKg: weightKg,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BodyMetricsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BodyMetricsTable,
      BodyMetric,
      $$BodyMetricsTableFilterComposer,
      $$BodyMetricsTableOrderingComposer,
      $$BodyMetricsTableAnnotationComposer,
      $$BodyMetricsTableCreateCompanionBuilder,
      $$BodyMetricsTableUpdateCompanionBuilder,
      (
        BodyMetric,
        BaseReferences<_$AppDatabase, $BodyMetricsTable, BodyMetric>,
      ),
      BodyMetric,
      PrefetchHooks Function()
    >;
typedef $$MealLogsTableCreateCompanionBuilder =
    MealLogsCompanion Function({
      required String id,
      required String date,
      required String name,
      Value<String> mealSlot,
      Value<int> calories,
      Value<int> proteinG,
      Value<int> carbsG,
      Value<int> fatG,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });
typedef $$MealLogsTableUpdateCompanionBuilder =
    MealLogsCompanion Function({
      Value<String> id,
      Value<String> date,
      Value<String> name,
      Value<String> mealSlot,
      Value<int> calories,
      Value<int> proteinG,
      Value<int> carbsG,
      Value<int> fatG,
      Value<String> updatedAt,
      Value<String?> deviceId,
      Value<int> rowid,
    });

class $$MealLogsTableFilterComposer
    extends Composer<_$AppDatabase, $MealLogsTable> {
  $$MealLogsTableFilterComposer({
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

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mealSlot => $composableBuilder(
    column: $table.mealSlot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get calories => $composableBuilder(
    column: $table.calories,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get proteinG => $composableBuilder(
    column: $table.proteinG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fatG => $composableBuilder(
    column: $table.fatG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MealLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $MealLogsTable> {
  $$MealLogsTableOrderingComposer({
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

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mealSlot => $composableBuilder(
    column: $table.mealSlot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get calories => $composableBuilder(
    column: $table.calories,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get proteinG => $composableBuilder(
    column: $table.proteinG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fatG => $composableBuilder(
    column: $table.fatG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MealLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MealLogsTable> {
  $$MealLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get mealSlot =>
      $composableBuilder(column: $table.mealSlot, builder: (column) => column);

  GeneratedColumn<int> get calories =>
      $composableBuilder(column: $table.calories, builder: (column) => column);

  GeneratedColumn<int> get proteinG =>
      $composableBuilder(column: $table.proteinG, builder: (column) => column);

  GeneratedColumn<int> get carbsG =>
      $composableBuilder(column: $table.carbsG, builder: (column) => column);

  GeneratedColumn<int> get fatG =>
      $composableBuilder(column: $table.fatG, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);
}

class $$MealLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MealLogsTable,
          MealLog,
          $$MealLogsTableFilterComposer,
          $$MealLogsTableOrderingComposer,
          $$MealLogsTableAnnotationComposer,
          $$MealLogsTableCreateCompanionBuilder,
          $$MealLogsTableUpdateCompanionBuilder,
          (MealLog, BaseReferences<_$AppDatabase, $MealLogsTable, MealLog>),
          MealLog,
          PrefetchHooks Function()
        > {
  $$MealLogsTableTableManager(_$AppDatabase db, $MealLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$MealLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$MealLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () => $$MealLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> mealSlot = const Value.absent(),
                Value<int> calories = const Value.absent(),
                Value<int> proteinG = const Value.absent(),
                Value<int> carbsG = const Value.absent(),
                Value<int> fatG = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MealLogsCompanion(
                id: id,
                date: date,
                name: name,
                mealSlot: mealSlot,
                calories: calories,
                proteinG: proteinG,
                carbsG: carbsG,
                fatG: fatG,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String date,
                required String name,
                Value<String> mealSlot = const Value.absent(),
                Value<int> calories = const Value.absent(),
                Value<int> proteinG = const Value.absent(),
                Value<int> carbsG = const Value.absent(),
                Value<int> fatG = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MealLogsCompanion.insert(
                id: id,
                date: date,
                name: name,
                mealSlot: mealSlot,
                calories: calories,
                proteinG: proteinG,
                carbsG: carbsG,
                fatG: fatG,
                updatedAt: updatedAt,
                deviceId: deviceId,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MealLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MealLogsTable,
      MealLog,
      $$MealLogsTableFilterComposer,
      $$MealLogsTableOrderingComposer,
      $$MealLogsTableAnnotationComposer,
      $$MealLogsTableCreateCompanionBuilder,
      $$MealLogsTableUpdateCompanionBuilder,
      (MealLog, BaseReferences<_$AppDatabase, $MealLogsTable, MealLog>),
      MealLog,
      PrefetchHooks Function()
    >;
typedef $$CustomExercisesTableCreateCompanionBuilder =
    CustomExercisesCompanion Function({
      required String id,
      required String name,
      required String primaryMuscle,
      Value<String> secondaryMusclesJson,
      Value<String> pattern,
      Value<String> equipmentJson,
      Value<String> trackingType,
      Value<int?> repLow,
      Value<int?> repHigh,
      Value<int> restSeconds,
      Value<String?> instructions,
      Value<String> createdAt,
      Value<int> fatigueCost,
      Value<String> loadType,
      Value<bool> isCompound,
      Value<String> jointLoadJson,
      Value<int> rowid,
    });
typedef $$CustomExercisesTableUpdateCompanionBuilder =
    CustomExercisesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> primaryMuscle,
      Value<String> secondaryMusclesJson,
      Value<String> pattern,
      Value<String> equipmentJson,
      Value<String> trackingType,
      Value<int?> repLow,
      Value<int?> repHigh,
      Value<int> restSeconds,
      Value<String?> instructions,
      Value<String> createdAt,
      Value<int> fatigueCost,
      Value<String> loadType,
      Value<bool> isCompound,
      Value<String> jointLoadJson,
      Value<int> rowid,
    });

class $$CustomExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $CustomExercisesTable> {
  $$CustomExercisesTableFilterComposer({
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

  ColumnFilters<String> get primaryMuscle => $composableBuilder(
    column: $table.primaryMuscle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get secondaryMusclesJson => $composableBuilder(
    column: $table.secondaryMusclesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipmentJson => $composableBuilder(
    column: $table.equipmentJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackingType => $composableBuilder(
    column: $table.trackingType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repLow => $composableBuilder(
    column: $table.repLow,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repHigh => $composableBuilder(
    column: $table.repHigh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fatigueCost => $composableBuilder(
    column: $table.fatigueCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loadType => $composableBuilder(
    column: $table.loadType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompound => $composableBuilder(
    column: $table.isCompound,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jointLoadJson => $composableBuilder(
    column: $table.jointLoadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomExercisesTable> {
  $$CustomExercisesTableOrderingComposer({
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

  ColumnOrderings<String> get primaryMuscle => $composableBuilder(
    column: $table.primaryMuscle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get secondaryMusclesJson => $composableBuilder(
    column: $table.secondaryMusclesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipmentJson => $composableBuilder(
    column: $table.equipmentJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackingType => $composableBuilder(
    column: $table.trackingType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repLow => $composableBuilder(
    column: $table.repLow,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repHigh => $composableBuilder(
    column: $table.repHigh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fatigueCost => $composableBuilder(
    column: $table.fatigueCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loadType => $composableBuilder(
    column: $table.loadType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompound => $composableBuilder(
    column: $table.isCompound,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jointLoadJson => $composableBuilder(
    column: $table.jointLoadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomExercisesTable> {
  $$CustomExercisesTableAnnotationComposer({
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

  GeneratedColumn<String> get primaryMuscle => $composableBuilder(
    column: $table.primaryMuscle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get secondaryMusclesJson => $composableBuilder(
    column: $table.secondaryMusclesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pattern =>
      $composableBuilder(column: $table.pattern, builder: (column) => column);

  GeneratedColumn<String> get equipmentJson => $composableBuilder(
    column: $table.equipmentJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trackingType => $composableBuilder(
    column: $table.trackingType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get repLow =>
      $composableBuilder(column: $table.repLow, builder: (column) => column);

  GeneratedColumn<int> get repHigh =>
      $composableBuilder(column: $table.repHigh, builder: (column) => column);

  GeneratedColumn<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get fatigueCost => $composableBuilder(
    column: $table.fatigueCost,
    builder: (column) => column,
  );

  GeneratedColumn<String> get loadType =>
      $composableBuilder(column: $table.loadType, builder: (column) => column);

  GeneratedColumn<bool> get isCompound => $composableBuilder(
    column: $table.isCompound,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jointLoadJson => $composableBuilder(
    column: $table.jointLoadJson,
    builder: (column) => column,
  );
}

class $$CustomExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CustomExercisesTable,
          CustomExercise,
          $$CustomExercisesTableFilterComposer,
          $$CustomExercisesTableOrderingComposer,
          $$CustomExercisesTableAnnotationComposer,
          $$CustomExercisesTableCreateCompanionBuilder,
          $$CustomExercisesTableUpdateCompanionBuilder,
          (
            CustomExercise,
            BaseReferences<
              _$AppDatabase,
              $CustomExercisesTable,
              CustomExercise
            >,
          ),
          CustomExercise,
          PrefetchHooks Function()
        > {
  $$CustomExercisesTableTableManager(
    _$AppDatabase db,
    $CustomExercisesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () =>
                  $$CustomExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$CustomExercisesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$CustomExercisesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> primaryMuscle = const Value.absent(),
                Value<String> secondaryMusclesJson = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<String> equipmentJson = const Value.absent(),
                Value<String> trackingType = const Value.absent(),
                Value<int?> repLow = const Value.absent(),
                Value<int?> repHigh = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<String?> instructions = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> fatigueCost = const Value.absent(),
                Value<String> loadType = const Value.absent(),
                Value<bool> isCompound = const Value.absent(),
                Value<String> jointLoadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomExercisesCompanion(
                id: id,
                name: name,
                primaryMuscle: primaryMuscle,
                secondaryMusclesJson: secondaryMusclesJson,
                pattern: pattern,
                equipmentJson: equipmentJson,
                trackingType: trackingType,
                repLow: repLow,
                repHigh: repHigh,
                restSeconds: restSeconds,
                instructions: instructions,
                createdAt: createdAt,
                fatigueCost: fatigueCost,
                loadType: loadType,
                isCompound: isCompound,
                jointLoadJson: jointLoadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String primaryMuscle,
                Value<String> secondaryMusclesJson = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<String> equipmentJson = const Value.absent(),
                Value<String> trackingType = const Value.absent(),
                Value<int?> repLow = const Value.absent(),
                Value<int?> repHigh = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<String?> instructions = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> fatigueCost = const Value.absent(),
                Value<String> loadType = const Value.absent(),
                Value<bool> isCompound = const Value.absent(),
                Value<String> jointLoadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomExercisesCompanion.insert(
                id: id,
                name: name,
                primaryMuscle: primaryMuscle,
                secondaryMusclesJson: secondaryMusclesJson,
                pattern: pattern,
                equipmentJson: equipmentJson,
                trackingType: trackingType,
                repLow: repLow,
                repHigh: repHigh,
                restSeconds: restSeconds,
                instructions: instructions,
                createdAt: createdAt,
                fatigueCost: fatigueCost,
                loadType: loadType,
                isCompound: isCompound,
                jointLoadJson: jointLoadJson,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CustomExercisesTable,
      CustomExercise,
      $$CustomExercisesTableFilterComposer,
      $$CustomExercisesTableOrderingComposer,
      $$CustomExercisesTableAnnotationComposer,
      $$CustomExercisesTableCreateCompanionBuilder,
      $$CustomExercisesTableUpdateCompanionBuilder,
      (
        CustomExercise,
        BaseReferences<_$AppDatabase, $CustomExercisesTable, CustomExercise>,
      ),
      CustomExercise,
      PrefetchHooks Function()
    >;
typedef $$ExerciseGymSetupsTableCreateCompanionBuilder =
    ExerciseGymSetupsCompanion Function({
      required String exerciseId,
      required String equipmentProfileId,
      required String setupNote,
      Value<String> updatedAt,
      Value<int> rowid,
    });
typedef $$ExerciseGymSetupsTableUpdateCompanionBuilder =
    ExerciseGymSetupsCompanion Function({
      Value<String> exerciseId,
      Value<String> equipmentProfileId,
      Value<String> setupNote,
      Value<String> updatedAt,
      Value<int> rowid,
    });

class $$ExerciseGymSetupsTableFilterComposer
    extends Composer<_$AppDatabase, $ExerciseGymSetupsTable> {
  $$ExerciseGymSetupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipmentProfileId => $composableBuilder(
    column: $table.equipmentProfileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get setupNote => $composableBuilder(
    column: $table.setupNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExerciseGymSetupsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExerciseGymSetupsTable> {
  $$ExerciseGymSetupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipmentProfileId => $composableBuilder(
    column: $table.equipmentProfileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get setupNote => $composableBuilder(
    column: $table.setupNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExerciseGymSetupsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExerciseGymSetupsTable> {
  $$ExerciseGymSetupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equipmentProfileId => $composableBuilder(
    column: $table.equipmentProfileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get setupNote =>
      $composableBuilder(column: $table.setupNote, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ExerciseGymSetupsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExerciseGymSetupsTable,
          ExerciseGymSetup,
          $$ExerciseGymSetupsTableFilterComposer,
          $$ExerciseGymSetupsTableOrderingComposer,
          $$ExerciseGymSetupsTableAnnotationComposer,
          $$ExerciseGymSetupsTableCreateCompanionBuilder,
          $$ExerciseGymSetupsTableUpdateCompanionBuilder,
          (
            ExerciseGymSetup,
            BaseReferences<
              _$AppDatabase,
              $ExerciseGymSetupsTable,
              ExerciseGymSetup
            >,
          ),
          ExerciseGymSetup,
          PrefetchHooks Function()
        > {
  $$ExerciseGymSetupsTableTableManager(
    _$AppDatabase db,
    $ExerciseGymSetupsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$ExerciseGymSetupsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer:
              () => $$ExerciseGymSetupsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$ExerciseGymSetupsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> exerciseId = const Value.absent(),
                Value<String> equipmentProfileId = const Value.absent(),
                Value<String> setupNote = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExerciseGymSetupsCompanion(
                exerciseId: exerciseId,
                equipmentProfileId: equipmentProfileId,
                setupNote: setupNote,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String exerciseId,
                required String equipmentProfileId,
                required String setupNote,
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExerciseGymSetupsCompanion.insert(
                exerciseId: exerciseId,
                equipmentProfileId: equipmentProfileId,
                setupNote: setupNote,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ExerciseGymSetupsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExerciseGymSetupsTable,
      ExerciseGymSetup,
      $$ExerciseGymSetupsTableFilterComposer,
      $$ExerciseGymSetupsTableOrderingComposer,
      $$ExerciseGymSetupsTableAnnotationComposer,
      $$ExerciseGymSetupsTableCreateCompanionBuilder,
      $$ExerciseGymSetupsTableUpdateCompanionBuilder,
      (
        ExerciseGymSetup,
        BaseReferences<
          _$AppDatabase,
          $ExerciseGymSetupsTable,
          ExerciseGymSetup
        >,
      ),
      ExerciseGymSetup,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$WorkoutSessionsTableTableManager get workoutSessions =>
      $$WorkoutSessionsTableTableManager(_db, _db.workoutSessions);
  $$WorkoutBlocksTableTableManager get workoutBlocks =>
      $$WorkoutBlocksTableTableManager(_db, _db.workoutBlocks);
  $$LoggedSetsTableTableManager get loggedSets =>
      $$LoggedSetsTableTableManager(_db, _db.loggedSets);
  $$EquipmentProfilesTableTableManager get equipmentProfiles =>
      $$EquipmentProfilesTableTableManager(_db, _db.equipmentProfiles);
  $$UserSettingsTableTableManager get userSettings =>
      $$UserSettingsTableTableManager(_db, _db.userSettings);
  $$WorkoutTemplatesTableTableManager get workoutTemplates =>
      $$WorkoutTemplatesTableTableManager(_db, _db.workoutTemplates);
  $$BodyMetricsTableTableManager get bodyMetrics =>
      $$BodyMetricsTableTableManager(_db, _db.bodyMetrics);
  $$MealLogsTableTableManager get mealLogs =>
      $$MealLogsTableTableManager(_db, _db.mealLogs);
  $$CustomExercisesTableTableManager get customExercises =>
      $$CustomExercisesTableTableManager(_db, _db.customExercises);
  $$ExerciseGymSetupsTableTableManager get exerciseGymSetups =>
      $$ExerciseGymSetupsTableTableManager(_db, _db.exerciseGymSetups);
}
