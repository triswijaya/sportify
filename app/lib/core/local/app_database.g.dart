// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $OutboxEntriesTable extends OutboxEntries with TableInfo<$OutboxEntriesTable, OutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta('ownerId');
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _otherIdMeta = const VerificationMeta('otherId');
  @override
  late final GeneratedColumn<String> otherId = GeneratedColumn<String>(
    'other_id',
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
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('queued'),
  );
  static const VerificationMeta _failureMeta = const VerificationMeta('failure');
  @override
  late final GeneratedColumn<String> failure = GeneratedColumn<String>(
    'failure',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta('attempts');
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, ownerId, clientId, otherId, body, createdAt, status, failure, attempts];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox_entries';
  @override
  VerificationContext validateIntegrity(Insertable<OutboxRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('owner_id')) {
      context.handle(_ownerIdMeta, ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta));
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta, clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('other_id')) {
      context.handle(_otherIdMeta, otherId.isAcceptableOrUnknown(data['other_id']!, _otherIdMeta));
    } else if (isInserting) {
      context.missing(_otherIdMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta, status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('failure')) {
      context.handle(_failureMeta, failure.isAcceptableOrUnknown(data['failure']!, _failureMeta));
    }
    if (data.containsKey('attempts')) {
      context.handle(_attemptsMeta, attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {ownerId, clientId},
  ];
  @override
  OutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      ownerId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}owner_id'])!,
      clientId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      otherId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}other_id'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      status: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      failure: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}failure']),
      attempts: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}attempts'])!,
    );
  }

  @override
  $OutboxEntriesTable createAlias(String alias) {
    return $OutboxEntriesTable(attachedDatabase, alias);
  }
}

class OutboxRow extends DataClass implements Insertable<OutboxRow> {
  final int id;

  /// The signed-in user. Every row is scoped to one, so another account on the same
  /// device never sees or sends someone else's messages.
  final String ownerId;
  final String clientId;
  final String otherId;
  final String body;
  final DateTime createdAt;

  /// 'queued' is waiting for the network; 'failed' was refused and will not be retried.
  final String status;
  final String? failure;
  final int attempts;
  const OutboxRow({
    required this.id,
    required this.ownerId,
    required this.clientId,
    required this.otherId,
    required this.body,
    required this.createdAt,
    required this.status,
    this.failure,
    required this.attempts,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['owner_id'] = Variable<String>(ownerId);
    map['client_id'] = Variable<String>(clientId);
    map['other_id'] = Variable<String>(otherId);
    map['body'] = Variable<String>(body);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || failure != null) {
      map['failure'] = Variable<String>(failure);
    }
    map['attempts'] = Variable<int>(attempts);
    return map;
  }

  OutboxEntriesCompanion toCompanion(bool nullToAbsent) {
    return OutboxEntriesCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      clientId: Value(clientId),
      otherId: Value(otherId),
      body: Value(body),
      createdAt: Value(createdAt),
      status: Value(status),
      failure: failure == null && nullToAbsent ? const Value.absent() : Value(failure),
      attempts: Value(attempts),
    );
  }

  factory OutboxRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxRow(
      id: serializer.fromJson<int>(json['id']),
      ownerId: serializer.fromJson<String>(json['ownerId']),
      clientId: serializer.fromJson<String>(json['clientId']),
      otherId: serializer.fromJson<String>(json['otherId']),
      body: serializer.fromJson<String>(json['body']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      status: serializer.fromJson<String>(json['status']),
      failure: serializer.fromJson<String?>(json['failure']),
      attempts: serializer.fromJson<int>(json['attempts']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'ownerId': serializer.toJson<String>(ownerId),
      'clientId': serializer.toJson<String>(clientId),
      'otherId': serializer.toJson<String>(otherId),
      'body': serializer.toJson<String>(body),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'status': serializer.toJson<String>(status),
      'failure': serializer.toJson<String?>(failure),
      'attempts': serializer.toJson<int>(attempts),
    };
  }

  OutboxRow copyWith({
    int? id,
    String? ownerId,
    String? clientId,
    String? otherId,
    String? body,
    DateTime? createdAt,
    String? status,
    Value<String?> failure = const Value.absent(),
    int? attempts,
  }) => OutboxRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    clientId: clientId ?? this.clientId,
    otherId: otherId ?? this.otherId,
    body: body ?? this.body,
    createdAt: createdAt ?? this.createdAt,
    status: status ?? this.status,
    failure: failure.present ? failure.value : this.failure,
    attempts: attempts ?? this.attempts,
  );
  OutboxRow copyWithCompanion(OutboxEntriesCompanion data) {
    return OutboxRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      otherId: data.otherId.present ? data.otherId.value : this.otherId,
      body: data.body.present ? data.body.value : this.body,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      status: data.status.present ? data.status.value : this.status,
      failure: data.failure.present ? data.failure.value : this.failure,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientId: $clientId, ')
          ..write('otherId: $otherId, ')
          ..write('body: $body, ')
          ..write('createdAt: $createdAt, ')
          ..write('status: $status, ')
          ..write('failure: $failure, ')
          ..write('attempts: $attempts')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, ownerId, clientId, otherId, body, createdAt, status, failure, attempts);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientId == this.clientId &&
          other.otherId == this.otherId &&
          other.body == this.body &&
          other.createdAt == this.createdAt &&
          other.status == this.status &&
          other.failure == this.failure &&
          other.attempts == this.attempts);
}

class OutboxEntriesCompanion extends UpdateCompanion<OutboxRow> {
  final Value<int> id;
  final Value<String> ownerId;
  final Value<String> clientId;
  final Value<String> otherId;
  final Value<String> body;
  final Value<DateTime> createdAt;
  final Value<String> status;
  final Value<String?> failure;
  final Value<int> attempts;
  const OutboxEntriesCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientId = const Value.absent(),
    this.otherId = const Value.absent(),
    this.body = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.status = const Value.absent(),
    this.failure = const Value.absent(),
    this.attempts = const Value.absent(),
  });
  OutboxEntriesCompanion.insert({
    this.id = const Value.absent(),
    required String ownerId,
    required String clientId,
    required String otherId,
    required String body,
    required DateTime createdAt,
    this.status = const Value.absent(),
    this.failure = const Value.absent(),
    this.attempts = const Value.absent(),
  }) : ownerId = Value(ownerId),
       clientId = Value(clientId),
       otherId = Value(otherId),
       body = Value(body),
       createdAt = Value(createdAt);
  static Insertable<OutboxRow> custom({
    Expression<int>? id,
    Expression<String>? ownerId,
    Expression<String>? clientId,
    Expression<String>? otherId,
    Expression<String>? body,
    Expression<DateTime>? createdAt,
    Expression<String>? status,
    Expression<String>? failure,
    Expression<int>? attempts,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientId != null) 'client_id': clientId,
      if (otherId != null) 'other_id': otherId,
      if (body != null) 'body': body,
      if (createdAt != null) 'created_at': createdAt,
      if (status != null) 'status': status,
      if (failure != null) 'failure': failure,
      if (attempts != null) 'attempts': attempts,
    });
  }

  OutboxEntriesCompanion copyWith({
    Value<int>? id,
    Value<String>? ownerId,
    Value<String>? clientId,
    Value<String>? otherId,
    Value<String>? body,
    Value<DateTime>? createdAt,
    Value<String>? status,
    Value<String?>? failure,
    Value<int>? attempts,
  }) {
    return OutboxEntriesCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientId: clientId ?? this.clientId,
      otherId: otherId ?? this.otherId,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      failure: failure ?? this.failure,
      attempts: attempts ?? this.attempts,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (otherId.present) {
      map['other_id'] = Variable<String>(otherId.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (failure.present) {
      map['failure'] = Variable<String>(failure.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxEntriesCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientId: $clientId, ')
          ..write('otherId: $otherId, ')
          ..write('body: $body, ')
          ..write('createdAt: $createdAt, ')
          ..write('status: $status, ')
          ..write('failure: $failure, ')
          ..write('attempts: $attempts')
          ..write(')'))
        .toString();
  }
}

class $CachedMessagesTable extends CachedMessages with TableInfo<$CachedMessagesTable, CachedMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerIdMeta = const VerificationMeta('ownerId');
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _otherIdMeta = const VerificationMeta('otherId');
  @override
  late final GeneratedColumn<String> otherId = GeneratedColumn<String>(
    'other_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderIdMeta = const VerificationMeta('senderId');
  @override
  late final GeneratedColumn<String> senderId = GeneratedColumn<String>(
    'sender_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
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
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [ownerId, otherId, id, seq, senderId, clientId, body, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_messages';
  @override
  VerificationContext validateIntegrity(Insertable<CachedMessage> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_id')) {
      context.handle(_ownerIdMeta, ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta));
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('other_id')) {
      context.handle(_otherIdMeta, otherId.isAcceptableOrUnknown(data['other_id']!, _otherIdMeta));
    } else if (isInserting) {
      context.missing(_otherIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(_seqMeta, seq.isAcceptableOrUnknown(data['seq']!, _seqMeta));
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('sender_id')) {
      context.handle(_senderIdMeta, senderId.isAcceptableOrUnknown(data['sender_id']!, _senderIdMeta));
    } else if (isInserting) {
      context.missing(_senderIdMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta, clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownerId, senderId, clientId};
  @override
  CachedMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedMessage(
      ownerId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}owner_id'])!,
      otherId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}other_id'])!,
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      seq: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}seq'])!,
      senderId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sender_id'])!,
      clientId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $CachedMessagesTable createAlias(String alias) {
    return $CachedMessagesTable(attachedDatabase, alias);
  }
}

class CachedMessage extends DataClass implements Insertable<CachedMessage> {
  final String ownerId;
  final String otherId;
  final String id;
  final int seq;
  final String senderId;
  final String clientId;
  final String body;
  final DateTime createdAt;
  const CachedMessage({
    required this.ownerId,
    required this.otherId,
    required this.id,
    required this.seq,
    required this.senderId,
    required this.clientId,
    required this.body,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_id'] = Variable<String>(ownerId);
    map['other_id'] = Variable<String>(otherId);
    map['id'] = Variable<String>(id);
    map['seq'] = Variable<int>(seq);
    map['sender_id'] = Variable<String>(senderId);
    map['client_id'] = Variable<String>(clientId);
    map['body'] = Variable<String>(body);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CachedMessagesCompanion toCompanion(bool nullToAbsent) {
    return CachedMessagesCompanion(
      ownerId: Value(ownerId),
      otherId: Value(otherId),
      id: Value(id),
      seq: Value(seq),
      senderId: Value(senderId),
      clientId: Value(clientId),
      body: Value(body),
      createdAt: Value(createdAt),
    );
  }

  factory CachedMessage.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedMessage(
      ownerId: serializer.fromJson<String>(json['ownerId']),
      otherId: serializer.fromJson<String>(json['otherId']),
      id: serializer.fromJson<String>(json['id']),
      seq: serializer.fromJson<int>(json['seq']),
      senderId: serializer.fromJson<String>(json['senderId']),
      clientId: serializer.fromJson<String>(json['clientId']),
      body: serializer.fromJson<String>(json['body']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerId': serializer.toJson<String>(ownerId),
      'otherId': serializer.toJson<String>(otherId),
      'id': serializer.toJson<String>(id),
      'seq': serializer.toJson<int>(seq),
      'senderId': serializer.toJson<String>(senderId),
      'clientId': serializer.toJson<String>(clientId),
      'body': serializer.toJson<String>(body),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CachedMessage copyWith({
    String? ownerId,
    String? otherId,
    String? id,
    int? seq,
    String? senderId,
    String? clientId,
    String? body,
    DateTime? createdAt,
  }) => CachedMessage(
    ownerId: ownerId ?? this.ownerId,
    otherId: otherId ?? this.otherId,
    id: id ?? this.id,
    seq: seq ?? this.seq,
    senderId: senderId ?? this.senderId,
    clientId: clientId ?? this.clientId,
    body: body ?? this.body,
    createdAt: createdAt ?? this.createdAt,
  );
  CachedMessage copyWithCompanion(CachedMessagesCompanion data) {
    return CachedMessage(
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      otherId: data.otherId.present ? data.otherId.value : this.otherId,
      id: data.id.present ? data.id.value : this.id,
      seq: data.seq.present ? data.seq.value : this.seq,
      senderId: data.senderId.present ? data.senderId.value : this.senderId,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      body: data.body.present ? data.body.value : this.body,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessage(')
          ..write('ownerId: $ownerId, ')
          ..write('otherId: $otherId, ')
          ..write('id: $id, ')
          ..write('seq: $seq, ')
          ..write('senderId: $senderId, ')
          ..write('clientId: $clientId, ')
          ..write('body: $body, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(ownerId, otherId, id, seq, senderId, clientId, body, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedMessage &&
          other.ownerId == this.ownerId &&
          other.otherId == this.otherId &&
          other.id == this.id &&
          other.seq == this.seq &&
          other.senderId == this.senderId &&
          other.clientId == this.clientId &&
          other.body == this.body &&
          other.createdAt == this.createdAt);
}

class CachedMessagesCompanion extends UpdateCompanion<CachedMessage> {
  final Value<String> ownerId;
  final Value<String> otherId;
  final Value<String> id;
  final Value<int> seq;
  final Value<String> senderId;
  final Value<String> clientId;
  final Value<String> body;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CachedMessagesCompanion({
    this.ownerId = const Value.absent(),
    this.otherId = const Value.absent(),
    this.id = const Value.absent(),
    this.seq = const Value.absent(),
    this.senderId = const Value.absent(),
    this.clientId = const Value.absent(),
    this.body = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedMessagesCompanion.insert({
    required String ownerId,
    required String otherId,
    required String id,
    required int seq,
    required String senderId,
    required String clientId,
    required String body,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : ownerId = Value(ownerId),
       otherId = Value(otherId),
       id = Value(id),
       seq = Value(seq),
       senderId = Value(senderId),
       clientId = Value(clientId),
       body = Value(body),
       createdAt = Value(createdAt);
  static Insertable<CachedMessage> custom({
    Expression<String>? ownerId,
    Expression<String>? otherId,
    Expression<String>? id,
    Expression<int>? seq,
    Expression<String>? senderId,
    Expression<String>? clientId,
    Expression<String>? body,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerId != null) 'owner_id': ownerId,
      if (otherId != null) 'other_id': otherId,
      if (id != null) 'id': id,
      if (seq != null) 'seq': seq,
      if (senderId != null) 'sender_id': senderId,
      if (clientId != null) 'client_id': clientId,
      if (body != null) 'body': body,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedMessagesCompanion copyWith({
    Value<String>? ownerId,
    Value<String>? otherId,
    Value<String>? id,
    Value<int>? seq,
    Value<String>? senderId,
    Value<String>? clientId,
    Value<String>? body,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return CachedMessagesCompanion(
      ownerId: ownerId ?? this.ownerId,
      otherId: otherId ?? this.otherId,
      id: id ?? this.id,
      seq: seq ?? this.seq,
      senderId: senderId ?? this.senderId,
      clientId: clientId ?? this.clientId,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (otherId.present) {
      map['other_id'] = Variable<String>(otherId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (senderId.present) {
      map['sender_id'] = Variable<String>(senderId.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessagesCompanion(')
          ..write('ownerId: $ownerId, ')
          ..write('otherId: $otherId, ')
          ..write('id: $id, ')
          ..write('seq: $seq, ')
          ..write('senderId: $senderId, ')
          ..write('clientId: $clientId, ')
          ..write('body: $body, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedGameMessagesTable extends CachedGameMessages with TableInfo<$CachedGameMessagesTable, CachedGameMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedGameMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerIdMeta = const VerificationMeta('ownerId');
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gameIdMeta = const VerificationMeta('gameId');
  @override
  late final GeneratedColumn<String> gameId = GeneratedColumn<String>(
    'game_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderIdMeta = const VerificationMeta('senderId');
  @override
  late final GeneratedColumn<String> senderId = GeneratedColumn<String>(
    'sender_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderNameMeta = const VerificationMeta('senderName');
  @override
  late final GeneratedColumn<String> senderName = GeneratedColumn<String>(
    'sender_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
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
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [ownerId, gameId, id, seq, senderId, senderName, clientId, body, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_game_messages';
  @override
  VerificationContext validateIntegrity(Insertable<CachedGameMessage> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_id')) {
      context.handle(_ownerIdMeta, ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta));
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('game_id')) {
      context.handle(_gameIdMeta, gameId.isAcceptableOrUnknown(data['game_id']!, _gameIdMeta));
    } else if (isInserting) {
      context.missing(_gameIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(_seqMeta, seq.isAcceptableOrUnknown(data['seq']!, _seqMeta));
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('sender_id')) {
      context.handle(_senderIdMeta, senderId.isAcceptableOrUnknown(data['sender_id']!, _senderIdMeta));
    } else if (isInserting) {
      context.missing(_senderIdMeta);
    }
    if (data.containsKey('sender_name')) {
      context.handle(_senderNameMeta, senderName.isAcceptableOrUnknown(data['sender_name']!, _senderNameMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta, clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownerId, senderId, clientId};
  @override
  CachedGameMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedGameMessage(
      ownerId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}owner_id'])!,
      gameId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}game_id'])!,
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      seq: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}seq'])!,
      senderId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sender_id'])!,
      senderName: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sender_name']),
      clientId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $CachedGameMessagesTable createAlias(String alias) {
    return $CachedGameMessagesTable(attachedDatabase, alias);
  }
}

class CachedGameMessage extends DataClass implements Insertable<CachedGameMessage> {
  final String ownerId;
  final String gameId;
  final String id;
  final int seq;
  final String senderId;

  /// Kept so names show offline too.
  final String? senderName;
  final String clientId;
  final String body;
  final DateTime createdAt;
  const CachedGameMessage({
    required this.ownerId,
    required this.gameId,
    required this.id,
    required this.seq,
    required this.senderId,
    this.senderName,
    required this.clientId,
    required this.body,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_id'] = Variable<String>(ownerId);
    map['game_id'] = Variable<String>(gameId);
    map['id'] = Variable<String>(id);
    map['seq'] = Variable<int>(seq);
    map['sender_id'] = Variable<String>(senderId);
    if (!nullToAbsent || senderName != null) {
      map['sender_name'] = Variable<String>(senderName);
    }
    map['client_id'] = Variable<String>(clientId);
    map['body'] = Variable<String>(body);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CachedGameMessagesCompanion toCompanion(bool nullToAbsent) {
    return CachedGameMessagesCompanion(
      ownerId: Value(ownerId),
      gameId: Value(gameId),
      id: Value(id),
      seq: Value(seq),
      senderId: Value(senderId),
      senderName: senderName == null && nullToAbsent ? const Value.absent() : Value(senderName),
      clientId: Value(clientId),
      body: Value(body),
      createdAt: Value(createdAt),
    );
  }

  factory CachedGameMessage.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedGameMessage(
      ownerId: serializer.fromJson<String>(json['ownerId']),
      gameId: serializer.fromJson<String>(json['gameId']),
      id: serializer.fromJson<String>(json['id']),
      seq: serializer.fromJson<int>(json['seq']),
      senderId: serializer.fromJson<String>(json['senderId']),
      senderName: serializer.fromJson<String?>(json['senderName']),
      clientId: serializer.fromJson<String>(json['clientId']),
      body: serializer.fromJson<String>(json['body']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerId': serializer.toJson<String>(ownerId),
      'gameId': serializer.toJson<String>(gameId),
      'id': serializer.toJson<String>(id),
      'seq': serializer.toJson<int>(seq),
      'senderId': serializer.toJson<String>(senderId),
      'senderName': serializer.toJson<String?>(senderName),
      'clientId': serializer.toJson<String>(clientId),
      'body': serializer.toJson<String>(body),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CachedGameMessage copyWith({
    String? ownerId,
    String? gameId,
    String? id,
    int? seq,
    String? senderId,
    Value<String?> senderName = const Value.absent(),
    String? clientId,
    String? body,
    DateTime? createdAt,
  }) => CachedGameMessage(
    ownerId: ownerId ?? this.ownerId,
    gameId: gameId ?? this.gameId,
    id: id ?? this.id,
    seq: seq ?? this.seq,
    senderId: senderId ?? this.senderId,
    senderName: senderName.present ? senderName.value : this.senderName,
    clientId: clientId ?? this.clientId,
    body: body ?? this.body,
    createdAt: createdAt ?? this.createdAt,
  );
  CachedGameMessage copyWithCompanion(CachedGameMessagesCompanion data) {
    return CachedGameMessage(
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      gameId: data.gameId.present ? data.gameId.value : this.gameId,
      id: data.id.present ? data.id.value : this.id,
      seq: data.seq.present ? data.seq.value : this.seq,
      senderId: data.senderId.present ? data.senderId.value : this.senderId,
      senderName: data.senderName.present ? data.senderName.value : this.senderName,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      body: data.body.present ? data.body.value : this.body,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedGameMessage(')
          ..write('ownerId: $ownerId, ')
          ..write('gameId: $gameId, ')
          ..write('id: $id, ')
          ..write('seq: $seq, ')
          ..write('senderId: $senderId, ')
          ..write('senderName: $senderName, ')
          ..write('clientId: $clientId, ')
          ..write('body: $body, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(ownerId, gameId, id, seq, senderId, senderName, clientId, body, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedGameMessage &&
          other.ownerId == this.ownerId &&
          other.gameId == this.gameId &&
          other.id == this.id &&
          other.seq == this.seq &&
          other.senderId == this.senderId &&
          other.senderName == this.senderName &&
          other.clientId == this.clientId &&
          other.body == this.body &&
          other.createdAt == this.createdAt);
}

class CachedGameMessagesCompanion extends UpdateCompanion<CachedGameMessage> {
  final Value<String> ownerId;
  final Value<String> gameId;
  final Value<String> id;
  final Value<int> seq;
  final Value<String> senderId;
  final Value<String?> senderName;
  final Value<String> clientId;
  final Value<String> body;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CachedGameMessagesCompanion({
    this.ownerId = const Value.absent(),
    this.gameId = const Value.absent(),
    this.id = const Value.absent(),
    this.seq = const Value.absent(),
    this.senderId = const Value.absent(),
    this.senderName = const Value.absent(),
    this.clientId = const Value.absent(),
    this.body = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedGameMessagesCompanion.insert({
    required String ownerId,
    required String gameId,
    required String id,
    required int seq,
    required String senderId,
    this.senderName = const Value.absent(),
    required String clientId,
    required String body,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : ownerId = Value(ownerId),
       gameId = Value(gameId),
       id = Value(id),
       seq = Value(seq),
       senderId = Value(senderId),
       clientId = Value(clientId),
       body = Value(body),
       createdAt = Value(createdAt);
  static Insertable<CachedGameMessage> custom({
    Expression<String>? ownerId,
    Expression<String>? gameId,
    Expression<String>? id,
    Expression<int>? seq,
    Expression<String>? senderId,
    Expression<String>? senderName,
    Expression<String>? clientId,
    Expression<String>? body,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerId != null) 'owner_id': ownerId,
      if (gameId != null) 'game_id': gameId,
      if (id != null) 'id': id,
      if (seq != null) 'seq': seq,
      if (senderId != null) 'sender_id': senderId,
      if (senderName != null) 'sender_name': senderName,
      if (clientId != null) 'client_id': clientId,
      if (body != null) 'body': body,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedGameMessagesCompanion copyWith({
    Value<String>? ownerId,
    Value<String>? gameId,
    Value<String>? id,
    Value<int>? seq,
    Value<String>? senderId,
    Value<String?>? senderName,
    Value<String>? clientId,
    Value<String>? body,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return CachedGameMessagesCompanion(
      ownerId: ownerId ?? this.ownerId,
      gameId: gameId ?? this.gameId,
      id: id ?? this.id,
      seq: seq ?? this.seq,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      clientId: clientId ?? this.clientId,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (gameId.present) {
      map['game_id'] = Variable<String>(gameId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (senderId.present) {
      map['sender_id'] = Variable<String>(senderId.value);
    }
    if (senderName.present) {
      map['sender_name'] = Variable<String>(senderName.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedGameMessagesCompanion(')
          ..write('ownerId: $ownerId, ')
          ..write('gameId: $gameId, ')
          ..write('id: $id, ')
          ..write('seq: $seq, ')
          ..write('senderId: $senderId, ')
          ..write('senderName: $senderName, ')
          ..write('clientId: $clientId, ')
          ..write('body: $body, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedConversationsTable extends CachedConversations
    with TableInfo<$CachedConversationsTable, CachedConversation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedConversationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerIdMeta = const VerificationMeta('ownerId');
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _otherIdMeta = const VerificationMeta('otherId');
  @override
  late final GeneratedColumn<String> otherId = GeneratedColumn<String>(
    'other_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _usernameMeta = const VerificationMeta('username');
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
    'username',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta('displayName');
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _matchedAtMeta = const VerificationMeta('matchedAt');
  @override
  late final GeneratedColumn<DateTime> matchedAt = GeneratedColumn<DateTime>(
    'matched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastBodyMeta = const VerificationMeta('lastBody');
  @override
  late final GeneratedColumn<String> lastBody = GeneratedColumn<String>(
    'last_body',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastAtMeta = const VerificationMeta('lastAt');
  @override
  late final GeneratedColumn<DateTime> lastAt = GeneratedColumn<DateTime>(
    'last_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSenderIdMeta = const VerificationMeta('lastSenderId');
  @override
  late final GeneratedColumn<String> lastSenderId = GeneratedColumn<String>(
    'last_sender_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownerId,
    otherId,
    position,
    username,
    displayName,
    matchedAt,
    lastBody,
    lastAt,
    lastSenderId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_conversations';
  @override
  VerificationContext validateIntegrity(Insertable<CachedConversation> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_id')) {
      context.handle(_ownerIdMeta, ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta));
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('other_id')) {
      context.handle(_otherIdMeta, otherId.isAcceptableOrUnknown(data['other_id']!, _otherIdMeta));
    } else if (isInserting) {
      context.missing(_otherIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(_positionMeta, position.isAcceptableOrUnknown(data['position']!, _positionMeta));
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('username')) {
      context.handle(_usernameMeta, username.isAcceptableOrUnknown(data['username']!, _usernameMeta));
    } else if (isInserting) {
      context.missing(_usernameMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(_displayNameMeta, displayName.isAcceptableOrUnknown(data['display_name']!, _displayNameMeta));
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('matched_at')) {
      context.handle(_matchedAtMeta, matchedAt.isAcceptableOrUnknown(data['matched_at']!, _matchedAtMeta));
    } else if (isInserting) {
      context.missing(_matchedAtMeta);
    }
    if (data.containsKey('last_body')) {
      context.handle(_lastBodyMeta, lastBody.isAcceptableOrUnknown(data['last_body']!, _lastBodyMeta));
    }
    if (data.containsKey('last_at')) {
      context.handle(_lastAtMeta, lastAt.isAcceptableOrUnknown(data['last_at']!, _lastAtMeta));
    }
    if (data.containsKey('last_sender_id')) {
      context.handle(_lastSenderIdMeta, lastSenderId.isAcceptableOrUnknown(data['last_sender_id']!, _lastSenderIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownerId, otherId};
  @override
  CachedConversation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedConversation(
      ownerId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}owner_id'])!,
      otherId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}other_id'])!,
      position: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}position'])!,
      username: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}username'])!,
      displayName: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}display_name'])!,
      matchedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}matched_at'])!,
      lastBody: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}last_body']),
      lastAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}last_at']),
      lastSenderId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}last_sender_id']),
    );
  }

  @override
  $CachedConversationsTable createAlias(String alias) {
    return $CachedConversationsTable(attachedDatabase, alias);
  }
}

class CachedConversation extends DataClass implements Insertable<CachedConversation> {
  final String ownerId;
  final String otherId;

  /// The place in the list as it was saved; SQLite does not promise any row order of its own.
  final int position;
  final String username;
  final String displayName;
  final DateTime matchedAt;
  final String? lastBody;
  final DateTime? lastAt;
  final String? lastSenderId;
  const CachedConversation({
    required this.ownerId,
    required this.otherId,
    required this.position,
    required this.username,
    required this.displayName,
    required this.matchedAt,
    this.lastBody,
    this.lastAt,
    this.lastSenderId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_id'] = Variable<String>(ownerId);
    map['other_id'] = Variable<String>(otherId);
    map['position'] = Variable<int>(position);
    map['username'] = Variable<String>(username);
    map['display_name'] = Variable<String>(displayName);
    map['matched_at'] = Variable<DateTime>(matchedAt);
    if (!nullToAbsent || lastBody != null) {
      map['last_body'] = Variable<String>(lastBody);
    }
    if (!nullToAbsent || lastAt != null) {
      map['last_at'] = Variable<DateTime>(lastAt);
    }
    if (!nullToAbsent || lastSenderId != null) {
      map['last_sender_id'] = Variable<String>(lastSenderId);
    }
    return map;
  }

  CachedConversationsCompanion toCompanion(bool nullToAbsent) {
    return CachedConversationsCompanion(
      ownerId: Value(ownerId),
      otherId: Value(otherId),
      position: Value(position),
      username: Value(username),
      displayName: Value(displayName),
      matchedAt: Value(matchedAt),
      lastBody: lastBody == null && nullToAbsent ? const Value.absent() : Value(lastBody),
      lastAt: lastAt == null && nullToAbsent ? const Value.absent() : Value(lastAt),
      lastSenderId: lastSenderId == null && nullToAbsent ? const Value.absent() : Value(lastSenderId),
    );
  }

  factory CachedConversation.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedConversation(
      ownerId: serializer.fromJson<String>(json['ownerId']),
      otherId: serializer.fromJson<String>(json['otherId']),
      position: serializer.fromJson<int>(json['position']),
      username: serializer.fromJson<String>(json['username']),
      displayName: serializer.fromJson<String>(json['displayName']),
      matchedAt: serializer.fromJson<DateTime>(json['matchedAt']),
      lastBody: serializer.fromJson<String?>(json['lastBody']),
      lastAt: serializer.fromJson<DateTime?>(json['lastAt']),
      lastSenderId: serializer.fromJson<String?>(json['lastSenderId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerId': serializer.toJson<String>(ownerId),
      'otherId': serializer.toJson<String>(otherId),
      'position': serializer.toJson<int>(position),
      'username': serializer.toJson<String>(username),
      'displayName': serializer.toJson<String>(displayName),
      'matchedAt': serializer.toJson<DateTime>(matchedAt),
      'lastBody': serializer.toJson<String?>(lastBody),
      'lastAt': serializer.toJson<DateTime?>(lastAt),
      'lastSenderId': serializer.toJson<String?>(lastSenderId),
    };
  }

  CachedConversation copyWith({
    String? ownerId,
    String? otherId,
    int? position,
    String? username,
    String? displayName,
    DateTime? matchedAt,
    Value<String?> lastBody = const Value.absent(),
    Value<DateTime?> lastAt = const Value.absent(),
    Value<String?> lastSenderId = const Value.absent(),
  }) => CachedConversation(
    ownerId: ownerId ?? this.ownerId,
    otherId: otherId ?? this.otherId,
    position: position ?? this.position,
    username: username ?? this.username,
    displayName: displayName ?? this.displayName,
    matchedAt: matchedAt ?? this.matchedAt,
    lastBody: lastBody.present ? lastBody.value : this.lastBody,
    lastAt: lastAt.present ? lastAt.value : this.lastAt,
    lastSenderId: lastSenderId.present ? lastSenderId.value : this.lastSenderId,
  );
  CachedConversation copyWithCompanion(CachedConversationsCompanion data) {
    return CachedConversation(
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      otherId: data.otherId.present ? data.otherId.value : this.otherId,
      position: data.position.present ? data.position.value : this.position,
      username: data.username.present ? data.username.value : this.username,
      displayName: data.displayName.present ? data.displayName.value : this.displayName,
      matchedAt: data.matchedAt.present ? data.matchedAt.value : this.matchedAt,
      lastBody: data.lastBody.present ? data.lastBody.value : this.lastBody,
      lastAt: data.lastAt.present ? data.lastAt.value : this.lastAt,
      lastSenderId: data.lastSenderId.present ? data.lastSenderId.value : this.lastSenderId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedConversation(')
          ..write('ownerId: $ownerId, ')
          ..write('otherId: $otherId, ')
          ..write('position: $position, ')
          ..write('username: $username, ')
          ..write('displayName: $displayName, ')
          ..write('matchedAt: $matchedAt, ')
          ..write('lastBody: $lastBody, ')
          ..write('lastAt: $lastAt, ')
          ..write('lastSenderId: $lastSenderId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(ownerId, otherId, position, username, displayName, matchedAt, lastBody, lastAt, lastSenderId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedConversation &&
          other.ownerId == this.ownerId &&
          other.otherId == this.otherId &&
          other.position == this.position &&
          other.username == this.username &&
          other.displayName == this.displayName &&
          other.matchedAt == this.matchedAt &&
          other.lastBody == this.lastBody &&
          other.lastAt == this.lastAt &&
          other.lastSenderId == this.lastSenderId);
}

class CachedConversationsCompanion extends UpdateCompanion<CachedConversation> {
  final Value<String> ownerId;
  final Value<String> otherId;
  final Value<int> position;
  final Value<String> username;
  final Value<String> displayName;
  final Value<DateTime> matchedAt;
  final Value<String?> lastBody;
  final Value<DateTime?> lastAt;
  final Value<String?> lastSenderId;
  final Value<int> rowid;
  const CachedConversationsCompanion({
    this.ownerId = const Value.absent(),
    this.otherId = const Value.absent(),
    this.position = const Value.absent(),
    this.username = const Value.absent(),
    this.displayName = const Value.absent(),
    this.matchedAt = const Value.absent(),
    this.lastBody = const Value.absent(),
    this.lastAt = const Value.absent(),
    this.lastSenderId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedConversationsCompanion.insert({
    required String ownerId,
    required String otherId,
    required int position,
    required String username,
    required String displayName,
    required DateTime matchedAt,
    this.lastBody = const Value.absent(),
    this.lastAt = const Value.absent(),
    this.lastSenderId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ownerId = Value(ownerId),
       otherId = Value(otherId),
       position = Value(position),
       username = Value(username),
       displayName = Value(displayName),
       matchedAt = Value(matchedAt);
  static Insertable<CachedConversation> custom({
    Expression<String>? ownerId,
    Expression<String>? otherId,
    Expression<int>? position,
    Expression<String>? username,
    Expression<String>? displayName,
    Expression<DateTime>? matchedAt,
    Expression<String>? lastBody,
    Expression<DateTime>? lastAt,
    Expression<String>? lastSenderId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerId != null) 'owner_id': ownerId,
      if (otherId != null) 'other_id': otherId,
      if (position != null) 'position': position,
      if (username != null) 'username': username,
      if (displayName != null) 'display_name': displayName,
      if (matchedAt != null) 'matched_at': matchedAt,
      if (lastBody != null) 'last_body': lastBody,
      if (lastAt != null) 'last_at': lastAt,
      if (lastSenderId != null) 'last_sender_id': lastSenderId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedConversationsCompanion copyWith({
    Value<String>? ownerId,
    Value<String>? otherId,
    Value<int>? position,
    Value<String>? username,
    Value<String>? displayName,
    Value<DateTime>? matchedAt,
    Value<String?>? lastBody,
    Value<DateTime?>? lastAt,
    Value<String?>? lastSenderId,
    Value<int>? rowid,
  }) {
    return CachedConversationsCompanion(
      ownerId: ownerId ?? this.ownerId,
      otherId: otherId ?? this.otherId,
      position: position ?? this.position,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      matchedAt: matchedAt ?? this.matchedAt,
      lastBody: lastBody ?? this.lastBody,
      lastAt: lastAt ?? this.lastAt,
      lastSenderId: lastSenderId ?? this.lastSenderId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (otherId.present) {
      map['other_id'] = Variable<String>(otherId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (matchedAt.present) {
      map['matched_at'] = Variable<DateTime>(matchedAt.value);
    }
    if (lastBody.present) {
      map['last_body'] = Variable<String>(lastBody.value);
    }
    if (lastAt.present) {
      map['last_at'] = Variable<DateTime>(lastAt.value);
    }
    if (lastSenderId.present) {
      map['last_sender_id'] = Variable<String>(lastSenderId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedConversationsCompanion(')
          ..write('ownerId: $ownerId, ')
          ..write('otherId: $otherId, ')
          ..write('position: $position, ')
          ..write('username: $username, ')
          ..write('displayName: $displayName, ')
          ..write('matchedAt: $matchedAt, ')
          ..write('lastBody: $lastBody, ')
          ..write('lastAt: $lastAt, ')
          ..write('lastSenderId: $lastSenderId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $OutboxEntriesTable outboxEntries = $OutboxEntriesTable(this);
  late final $CachedMessagesTable cachedMessages = $CachedMessagesTable(this);
  late final $CachedGameMessagesTable cachedGameMessages = $CachedGameMessagesTable(this);
  late final $CachedConversationsTable cachedConversations = $CachedConversationsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    outboxEntries,
    cachedMessages,
    cachedGameMessages,
    cachedConversations,
  ];
}

typedef $$OutboxEntriesTableCreateCompanionBuilder = OutboxEntriesCompanion Function({
  Value<int> id,
  required String ownerId,
  required String clientId,
  required String otherId,
  required String body,
  required DateTime createdAt,
  Value<String> status,
  Value<String?> failure,
  Value<int> attempts,
});
typedef $$OutboxEntriesTableUpdateCompanionBuilder = OutboxEntriesCompanion Function({
  Value<int> id,
  Value<String> ownerId,
  Value<String> clientId,
  Value<String> otherId,
  Value<String> body,
  Value<DateTime> createdAt,
  Value<String> status,
  Value<String?> failure,
  Value<int> attempts,
});

class $$OutboxEntriesTableFilterComposer extends Composer<_$AppDatabase, $OutboxEntriesTable> {
  $$OutboxEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get otherId =>
      $composableBuilder(column: $table.otherId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get failure =>
      $composableBuilder(column: $table.failure, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnFilters(column));
}

class $$OutboxEntriesTableOrderingComposer extends Composer<_$AppDatabase, $OutboxEntriesTable> {
  $$OutboxEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get otherId =>
      $composableBuilder(column: $table.otherId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get failure =>
      $composableBuilder(column: $table.failure, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnOrderings(column));
}

class $$OutboxEntriesTableAnnotationComposer extends Composer<_$AppDatabase, $OutboxEntriesTable> {
  $$OutboxEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ownerId => $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get clientId => $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get otherId => $composableBuilder(column: $table.otherId, builder: (column) => column);

  GeneratedColumn<String> get body => $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get status => $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get failure => $composableBuilder(column: $table.failure, builder: (column) => column);

  GeneratedColumn<int> get attempts => $composableBuilder(column: $table.attempts, builder: (column) => column);
}

class $$OutboxEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OutboxEntriesTable,
          OutboxRow,
          $$OutboxEntriesTableFilterComposer,
          $$OutboxEntriesTableOrderingComposer,
          $$OutboxEntriesTableAnnotationComposer,
          $$OutboxEntriesTableCreateCompanionBuilder,
          $$OutboxEntriesTableUpdateCompanionBuilder,
          (OutboxRow, BaseReferences<_$AppDatabase, $OutboxEntriesTable, OutboxRow>),
          OutboxRow,
          PrefetchHooks Function()
        > {
  $$OutboxEntriesTableTableManager(_$AppDatabase db, $OutboxEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$OutboxEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$OutboxEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$OutboxEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> ownerId = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<String> otherId = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> failure = const Value.absent(),
                Value<int> attempts = const Value.absent(),
              }) => OutboxEntriesCompanion(
                id: id,
                ownerId: ownerId,
                clientId: clientId,
                otherId: otherId,
                body: body,
                createdAt: createdAt,
                status: status,
                failure: failure,
                attempts: attempts,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String ownerId,
                required String clientId,
                required String otherId,
                required String body,
                required DateTime createdAt,
                Value<String> status = const Value.absent(),
                Value<String?> failure = const Value.absent(),
                Value<int> attempts = const Value.absent(),
              }) => OutboxEntriesCompanion.insert(
                id: id,
                ownerId: ownerId,
                clientId: clientId,
                otherId: otherId,
                body: body,
                createdAt: createdAt,
                status: status,
                failure: failure,
                attempts: attempts,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxEntriesTable, OutboxRow>(table),
                  BaseReferences<_$AppDatabase, $OutboxEntriesTable, OutboxRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OutboxEntriesTable,
      OutboxRow,
      $$OutboxEntriesTableFilterComposer,
      $$OutboxEntriesTableOrderingComposer,
      $$OutboxEntriesTableAnnotationComposer,
      $$OutboxEntriesTableCreateCompanionBuilder,
      $$OutboxEntriesTableUpdateCompanionBuilder,
      (OutboxRow, BaseReferences<_$AppDatabase, $OutboxEntriesTable, OutboxRow>),
      OutboxRow,
      PrefetchHooks Function()
    >;
typedef $$CachedMessagesTableCreateCompanionBuilder = CachedMessagesCompanion Function({
  required String ownerId,
  required String otherId,
  required String id,
  required int seq,
  required String senderId,
  required String clientId,
  required String body,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$CachedMessagesTableUpdateCompanionBuilder = CachedMessagesCompanion Function({
  Value<String> ownerId,
  Value<String> otherId,
  Value<String> id,
  Value<int> seq,
  Value<String> senderId,
  Value<String> clientId,
  Value<String> body,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$CachedMessagesTableFilterComposer extends Composer<_$AppDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get otherId =>
      $composableBuilder(column: $table.otherId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get seq => $composableBuilder(column: $table.seq, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$CachedMessagesTableOrderingComposer extends Composer<_$AppDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get otherId =>
      $composableBuilder(column: $table.otherId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get seq => $composableBuilder(column: $table.seq, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$CachedMessagesTableAnnotationComposer extends Composer<_$AppDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerId => $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get otherId => $composableBuilder(column: $table.otherId, builder: (column) => column);

  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get seq => $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get senderId => $composableBuilder(column: $table.senderId, builder: (column) => column);

  GeneratedColumn<String> get clientId => $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get body => $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CachedMessagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedMessagesTable,
          CachedMessage,
          $$CachedMessagesTableFilterComposer,
          $$CachedMessagesTableOrderingComposer,
          $$CachedMessagesTableAnnotationComposer,
          $$CachedMessagesTableCreateCompanionBuilder,
          $$CachedMessagesTableUpdateCompanionBuilder,
          (CachedMessage, BaseReferences<_$AppDatabase, $CachedMessagesTable, CachedMessage>),
          CachedMessage,
          PrefetchHooks Function()
        > {
  $$CachedMessagesTableTableManager(_$AppDatabase db, $CachedMessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CachedMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CachedMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CachedMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownerId = const Value.absent(),
                Value<String> otherId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<String> senderId = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedMessagesCompanion(
                ownerId: ownerId,
                otherId: otherId,
                id: id,
                seq: seq,
                senderId: senderId,
                clientId: clientId,
                body: body,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerId,
                required String otherId,
                required String id,
                required int seq,
                required String senderId,
                required String clientId,
                required String body,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedMessagesCompanion.insert(
                ownerId: ownerId,
                otherId: otherId,
                id: id,
                seq: seq,
                senderId: senderId,
                clientId: clientId,
                body: body,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedMessagesTable, CachedMessage>(table),
                  BaseReferences<_$AppDatabase, $CachedMessagesTable, CachedMessage>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedMessagesTable,
      CachedMessage,
      $$CachedMessagesTableFilterComposer,
      $$CachedMessagesTableOrderingComposer,
      $$CachedMessagesTableAnnotationComposer,
      $$CachedMessagesTableCreateCompanionBuilder,
      $$CachedMessagesTableUpdateCompanionBuilder,
      (CachedMessage, BaseReferences<_$AppDatabase, $CachedMessagesTable, CachedMessage>),
      CachedMessage,
      PrefetchHooks Function()
    >;
typedef $$CachedGameMessagesTableCreateCompanionBuilder = CachedGameMessagesCompanion Function({
  required String ownerId,
  required String gameId,
  required String id,
  required int seq,
  required String senderId,
  Value<String?> senderName,
  required String clientId,
  required String body,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$CachedGameMessagesTableUpdateCompanionBuilder = CachedGameMessagesCompanion Function({
  Value<String> ownerId,
  Value<String> gameId,
  Value<String> id,
  Value<int> seq,
  Value<String> senderId,
  Value<String?> senderName,
  Value<String> clientId,
  Value<String> body,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$CachedGameMessagesTableFilterComposer extends Composer<_$AppDatabase, $CachedGameMessagesTable> {
  $$CachedGameMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get gameId =>
      $composableBuilder(column: $table.gameId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get seq => $composableBuilder(column: $table.seq, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get senderName =>
      $composableBuilder(column: $table.senderName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$CachedGameMessagesTableOrderingComposer extends Composer<_$AppDatabase, $CachedGameMessagesTable> {
  $$CachedGameMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get gameId =>
      $composableBuilder(column: $table.gameId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get seq => $composableBuilder(column: $table.seq, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get senderName =>
      $composableBuilder(column: $table.senderName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$CachedGameMessagesTableAnnotationComposer extends Composer<_$AppDatabase, $CachedGameMessagesTable> {
  $$CachedGameMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerId => $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get gameId => $composableBuilder(column: $table.gameId, builder: (column) => column);

  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get seq => $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get senderId => $composableBuilder(column: $table.senderId, builder: (column) => column);

  GeneratedColumn<String> get senderName => $composableBuilder(column: $table.senderName, builder: (column) => column);

  GeneratedColumn<String> get clientId => $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get body => $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CachedGameMessagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedGameMessagesTable,
          CachedGameMessage,
          $$CachedGameMessagesTableFilterComposer,
          $$CachedGameMessagesTableOrderingComposer,
          $$CachedGameMessagesTableAnnotationComposer,
          $$CachedGameMessagesTableCreateCompanionBuilder,
          $$CachedGameMessagesTableUpdateCompanionBuilder,
          (CachedGameMessage, BaseReferences<_$AppDatabase, $CachedGameMessagesTable, CachedGameMessage>),
          CachedGameMessage,
          PrefetchHooks Function()
        > {
  $$CachedGameMessagesTableTableManager(_$AppDatabase db, $CachedGameMessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CachedGameMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CachedGameMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CachedGameMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownerId = const Value.absent(),
                Value<String> gameId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<String> senderId = const Value.absent(),
                Value<String?> senderName = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedGameMessagesCompanion(
                ownerId: ownerId,
                gameId: gameId,
                id: id,
                seq: seq,
                senderId: senderId,
                senderName: senderName,
                clientId: clientId,
                body: body,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerId,
                required String gameId,
                required String id,
                required int seq,
                required String senderId,
                Value<String?> senderName = const Value.absent(),
                required String clientId,
                required String body,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedGameMessagesCompanion.insert(
                ownerId: ownerId,
                gameId: gameId,
                id: id,
                seq: seq,
                senderId: senderId,
                senderName: senderName,
                clientId: clientId,
                body: body,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedGameMessagesTable, CachedGameMessage>(table),
                  BaseReferences<_$AppDatabase, $CachedGameMessagesTable, CachedGameMessage>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedGameMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedGameMessagesTable,
      CachedGameMessage,
      $$CachedGameMessagesTableFilterComposer,
      $$CachedGameMessagesTableOrderingComposer,
      $$CachedGameMessagesTableAnnotationComposer,
      $$CachedGameMessagesTableCreateCompanionBuilder,
      $$CachedGameMessagesTableUpdateCompanionBuilder,
      (CachedGameMessage, BaseReferences<_$AppDatabase, $CachedGameMessagesTable, CachedGameMessage>),
      CachedGameMessage,
      PrefetchHooks Function()
    >;
typedef $$CachedConversationsTableCreateCompanionBuilder = CachedConversationsCompanion Function({
  required String ownerId,
  required String otherId,
  required int position,
  required String username,
  required String displayName,
  required DateTime matchedAt,
  Value<String?> lastBody,
  Value<DateTime?> lastAt,
  Value<String?> lastSenderId,
  Value<int> rowid,
});
typedef $$CachedConversationsTableUpdateCompanionBuilder = CachedConversationsCompanion Function({
  Value<String> ownerId,
  Value<String> otherId,
  Value<int> position,
  Value<String> username,
  Value<String> displayName,
  Value<DateTime> matchedAt,
  Value<String?> lastBody,
  Value<DateTime?> lastAt,
  Value<String?> lastSenderId,
  Value<int> rowid,
});

class $$CachedConversationsTableFilterComposer extends Composer<_$AppDatabase, $CachedConversationsTable> {
  $$CachedConversationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get otherId =>
      $composableBuilder(column: $table.otherId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get displayName =>
      $composableBuilder(column: $table.displayName, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get matchedAt =>
      $composableBuilder(column: $table.matchedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastBody =>
      $composableBuilder(column: $table.lastBody, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastAt =>
      $composableBuilder(column: $table.lastAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastSenderId =>
      $composableBuilder(column: $table.lastSenderId, builder: (column) => ColumnFilters(column));
}

class $$CachedConversationsTableOrderingComposer extends Composer<_$AppDatabase, $CachedConversationsTable> {
  $$CachedConversationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get otherId =>
      $composableBuilder(column: $table.otherId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get displayName =>
      $composableBuilder(column: $table.displayName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get matchedAt =>
      $composableBuilder(column: $table.matchedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastBody =>
      $composableBuilder(column: $table.lastBody, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastAt =>
      $composableBuilder(column: $table.lastAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastSenderId =>
      $composableBuilder(column: $table.lastSenderId, builder: (column) => ColumnOrderings(column));
}

class $$CachedConversationsTableAnnotationComposer extends Composer<_$AppDatabase, $CachedConversationsTable> {
  $$CachedConversationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerId => $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get otherId => $composableBuilder(column: $table.otherId, builder: (column) => column);

  GeneratedColumn<int> get position => $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get username => $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get displayName =>
      $composableBuilder(column: $table.displayName, builder: (column) => column);

  GeneratedColumn<DateTime> get matchedAt => $composableBuilder(column: $table.matchedAt, builder: (column) => column);

  GeneratedColumn<String> get lastBody => $composableBuilder(column: $table.lastBody, builder: (column) => column);

  GeneratedColumn<DateTime> get lastAt => $composableBuilder(column: $table.lastAt, builder: (column) => column);

  GeneratedColumn<String> get lastSenderId =>
      $composableBuilder(column: $table.lastSenderId, builder: (column) => column);
}

class $$CachedConversationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedConversationsTable,
          CachedConversation,
          $$CachedConversationsTableFilterComposer,
          $$CachedConversationsTableOrderingComposer,
          $$CachedConversationsTableAnnotationComposer,
          $$CachedConversationsTableCreateCompanionBuilder,
          $$CachedConversationsTableUpdateCompanionBuilder,
          (CachedConversation, BaseReferences<_$AppDatabase, $CachedConversationsTable, CachedConversation>),
          CachedConversation,
          PrefetchHooks Function()
        > {
  $$CachedConversationsTableTableManager(_$AppDatabase db, $CachedConversationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CachedConversationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CachedConversationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CachedConversationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownerId = const Value.absent(),
                Value<String> otherId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> username = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<DateTime> matchedAt = const Value.absent(),
                Value<String?> lastBody = const Value.absent(),
                Value<DateTime?> lastAt = const Value.absent(),
                Value<String?> lastSenderId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedConversationsCompanion(
                ownerId: ownerId,
                otherId: otherId,
                position: position,
                username: username,
                displayName: displayName,
                matchedAt: matchedAt,
                lastBody: lastBody,
                lastAt: lastAt,
                lastSenderId: lastSenderId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerId,
                required String otherId,
                required int position,
                required String username,
                required String displayName,
                required DateTime matchedAt,
                Value<String?> lastBody = const Value.absent(),
                Value<DateTime?> lastAt = const Value.absent(),
                Value<String?> lastSenderId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedConversationsCompanion.insert(
                ownerId: ownerId,
                otherId: otherId,
                position: position,
                username: username,
                displayName: displayName,
                matchedAt: matchedAt,
                lastBody: lastBody,
                lastAt: lastAt,
                lastSenderId: lastSenderId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedConversationsTable, CachedConversation>(table),
                  BaseReferences<_$AppDatabase, $CachedConversationsTable, CachedConversation>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedConversationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedConversationsTable,
      CachedConversation,
      $$CachedConversationsTableFilterComposer,
      $$CachedConversationsTableOrderingComposer,
      $$CachedConversationsTableAnnotationComposer,
      $$CachedConversationsTableCreateCompanionBuilder,
      $$CachedConversationsTableUpdateCompanionBuilder,
      (CachedConversation, BaseReferences<_$AppDatabase, $CachedConversationsTable, CachedConversation>),
      CachedConversation,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$OutboxEntriesTableTableManager get outboxEntries => $$OutboxEntriesTableTableManager(_db, _db.outboxEntries);
  $$CachedMessagesTableTableManager get cachedMessages => $$CachedMessagesTableTableManager(_db, _db.cachedMessages);
  $$CachedGameMessagesTableTableManager get cachedGameMessages =>
      $$CachedGameMessagesTableTableManager(_db, _db.cachedGameMessages);
  $$CachedConversationsTableTableManager get cachedConversations =>
      $$CachedConversationsTableTableManager(_db, _db.cachedConversations);
}
