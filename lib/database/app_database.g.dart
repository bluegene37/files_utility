// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ProfilesTable extends Profiles
    with TableInfo<$ProfilesTable, ProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfilesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isPinnedMeta = const VerificationMeta(
    'isPinned',
  );
  @override
  late final GeneratedColumn<bool> isPinned = GeneratedColumn<bool>(
    'is_pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastUsedAtMeta = const VerificationMeta(
    'lastUsedAt',
  );
  @override
  late final GeneratedColumn<String> lastUsedAt = GeneratedColumn<String>(
    'last_used_at',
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
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    description,
    isPinned,
    lastUsedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProfileRow> instance, {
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
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('is_pinned')) {
      context.handle(
        _isPinnedMeta,
        isPinned.isAcceptableOrUnknown(data['is_pinned']!, _isPinnedMeta),
      );
    }
    if (data.containsKey('last_used_at')) {
      context.handle(
        _lastUsedAtMeta,
        lastUsedAt.isAcceptableOrUnknown(
          data['last_used_at']!,
          _lastUsedAtMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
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
  ProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProfileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      isPinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pinned'],
      )!,
      lastUsedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_used_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      ),
    );
  }

  @override
  $ProfilesTable createAlias(String alias) {
    return $ProfilesTable(attachedDatabase, alias);
  }
}

class ProfileRow extends DataClass implements Insertable<ProfileRow> {
  final String id;
  final String name;
  final String? description;
  final bool isPinned;
  final String? lastUsedAt;
  final String? createdAt;
  final String? updatedAt;
  const ProfileRow({
    required this.id,
    required this.name,
    this.description,
    required this.isPinned,
    this.lastUsedAt,
    this.createdAt,
    this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['is_pinned'] = Variable<bool>(isPinned);
    if (!nullToAbsent || lastUsedAt != null) {
      map['last_used_at'] = Variable<String>(lastUsedAt);
    }
    if (!nullToAbsent || createdAt != null) {
      map['created_at'] = Variable<String>(createdAt);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<String>(updatedAt);
    }
    return map;
  }

  ProfilesCompanion toCompanion(bool nullToAbsent) {
    return ProfilesCompanion(
      id: Value(id),
      name: Value(name),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      isPinned: Value(isPinned),
      lastUsedAt: lastUsedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastUsedAt),
      createdAt: createdAt == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
    );
  }

  factory ProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProfileRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String?>(json['description']),
      isPinned: serializer.fromJson<bool>(json['isPinned']),
      lastUsedAt: serializer.fromJson<String?>(json['lastUsedAt']),
      createdAt: serializer.fromJson<String?>(json['createdAt']),
      updatedAt: serializer.fromJson<String?>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String?>(description),
      'isPinned': serializer.toJson<bool>(isPinned),
      'lastUsedAt': serializer.toJson<String?>(lastUsedAt),
      'createdAt': serializer.toJson<String?>(createdAt),
      'updatedAt': serializer.toJson<String?>(updatedAt),
    };
  }

  ProfileRow copyWith({
    String? id,
    String? name,
    Value<String?> description = const Value.absent(),
    bool? isPinned,
    Value<String?> lastUsedAt = const Value.absent(),
    Value<String?> createdAt = const Value.absent(),
    Value<String?> updatedAt = const Value.absent(),
  }) => ProfileRow(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description.present ? description.value : this.description,
    isPinned: isPinned ?? this.isPinned,
    lastUsedAt: lastUsedAt.present ? lastUsedAt.value : this.lastUsedAt,
    createdAt: createdAt.present ? createdAt.value : this.createdAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
  );
  ProfileRow copyWithCompanion(ProfilesCompanion data) {
    return ProfileRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present
          ? data.description.value
          : this.description,
      isPinned: data.isPinned.present ? data.isPinned.value : this.isPinned,
      lastUsedAt: data.lastUsedAt.present
          ? data.lastUsedAt.value
          : this.lastUsedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProfileRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('isPinned: $isPinned, ')
          ..write('lastUsedAt: $lastUsedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    isPinned,
    lastUsedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProfileRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.description == this.description &&
          other.isPinned == this.isPinned &&
          other.lastUsedAt == this.lastUsedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ProfilesCompanion extends UpdateCompanion<ProfileRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> description;
  final Value<bool> isPinned;
  final Value<String?> lastUsedAt;
  final Value<String?> createdAt;
  final Value<String?> updatedAt;
  final Value<int> rowid;
  const ProfilesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.lastUsedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfilesCompanion.insert({
    required String id,
    required String name,
    this.description = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.lastUsedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<ProfileRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? description,
    Expression<bool>? isPinned,
    Expression<String>? lastUsedAt,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (isPinned != null) 'is_pinned': isPinned,
      if (lastUsedAt != null) 'last_used_at': lastUsedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? description,
    Value<bool>? isPinned,
    Value<String?>? lastUsedAt,
    Value<String?>? createdAt,
    Value<String?>? updatedAt,
    Value<int>? rowid,
  }) {
    return ProfilesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      isPinned: isPinned ?? this.isPinned,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      createdAt: createdAt ?? this.createdAt,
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
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (isPinned.present) {
      map['is_pinned'] = Variable<bool>(isPinned.value);
    }
    if (lastUsedAt.present) {
      map['last_used_at'] = Variable<String>(lastUsedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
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
    return (StringBuffer('ProfilesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('isPinned: $isPinned, ')
          ..write('lastUsedAt: $lastUsedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProfileConfigsTable extends ProfileConfigs
    with TableInfo<$ProfileConfigsTable, ProfileConfigRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfileConfigsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueTypeMeta = const VerificationMeta(
    'valueType',
  );
  @override
  late final GeneratedColumn<String> valueType = GeneratedColumn<String>(
    'value_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [profileId, key, valueType, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profile_configs';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProfileConfigRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value_type')) {
      context.handle(
        _valueTypeMeta,
        valueType.isAcceptableOrUnknown(data['value_type']!, _valueTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_valueTypeMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, key};
  @override
  ProfileConfigRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProfileConfigRow(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      valueType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_type'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      ),
    );
  }

  @override
  $ProfileConfigsTable createAlias(String alias) {
    return $ProfileConfigsTable(attachedDatabase, alias);
  }
}

class ProfileConfigRow extends DataClass
    implements Insertable<ProfileConfigRow> {
  final String profileId;
  final String key;
  final String valueType;
  final String? value;
  const ProfileConfigRow({
    required this.profileId,
    required this.key,
    required this.valueType,
    this.value,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['key'] = Variable<String>(key);
    map['value_type'] = Variable<String>(valueType);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<String>(value);
    }
    return map;
  }

  ProfileConfigsCompanion toCompanion(bool nullToAbsent) {
    return ProfileConfigsCompanion(
      profileId: Value(profileId),
      key: Value(key),
      valueType: Value(valueType),
      value: value == null && nullToAbsent
          ? const Value.absent()
          : Value(value),
    );
  }

  factory ProfileConfigRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProfileConfigRow(
      profileId: serializer.fromJson<String>(json['profileId']),
      key: serializer.fromJson<String>(json['key']),
      valueType: serializer.fromJson<String>(json['valueType']),
      value: serializer.fromJson<String?>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'key': serializer.toJson<String>(key),
      'valueType': serializer.toJson<String>(valueType),
      'value': serializer.toJson<String?>(value),
    };
  }

  ProfileConfigRow copyWith({
    String? profileId,
    String? key,
    String? valueType,
    Value<String?> value = const Value.absent(),
  }) => ProfileConfigRow(
    profileId: profileId ?? this.profileId,
    key: key ?? this.key,
    valueType: valueType ?? this.valueType,
    value: value.present ? value.value : this.value,
  );
  ProfileConfigRow copyWithCompanion(ProfileConfigsCompanion data) {
    return ProfileConfigRow(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      key: data.key.present ? data.key.value : this.key,
      valueType: data.valueType.present ? data.valueType.value : this.valueType,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProfileConfigRow(')
          ..write('profileId: $profileId, ')
          ..write('key: $key, ')
          ..write('valueType: $valueType, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(profileId, key, valueType, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProfileConfigRow &&
          other.profileId == this.profileId &&
          other.key == this.key &&
          other.valueType == this.valueType &&
          other.value == this.value);
}

class ProfileConfigsCompanion extends UpdateCompanion<ProfileConfigRow> {
  final Value<String> profileId;
  final Value<String> key;
  final Value<String> valueType;
  final Value<String?> value;
  final Value<int> rowid;
  const ProfileConfigsCompanion({
    this.profileId = const Value.absent(),
    this.key = const Value.absent(),
    this.valueType = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfileConfigsCompanion.insert({
    required String profileId,
    required String key,
    required String valueType,
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       key = Value(key),
       valueType = Value(valueType);
  static Insertable<ProfileConfigRow> custom({
    Expression<String>? profileId,
    Expression<String>? key,
    Expression<String>? valueType,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (key != null) 'key': key,
      if (valueType != null) 'value_type': valueType,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfileConfigsCompanion copyWith({
    Value<String>? profileId,
    Value<String>? key,
    Value<String>? valueType,
    Value<String?>? value,
    Value<int>? rowid,
  }) {
    return ProfileConfigsCompanion(
      profileId: profileId ?? this.profileId,
      key: key ?? this.key,
      valueType: valueType ?? this.valueType,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (valueType.present) {
      map['value_type'] = Variable<String>(valueType.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfileConfigsCompanion(')
          ..write('profileId: $profileId, ')
          ..write('key: $key, ')
          ..write('valueType: $valueType, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GlobalSettingsTable extends GlobalSettings
    with TableInfo<$GlobalSettingsTable, GlobalSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GlobalSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'global_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<GlobalSettingRow> instance, {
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
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  GlobalSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GlobalSettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      ),
    );
  }

  @override
  $GlobalSettingsTable createAlias(String alias) {
    return $GlobalSettingsTable(attachedDatabase, alias);
  }
}

class GlobalSettingRow extends DataClass
    implements Insertable<GlobalSettingRow> {
  final String key;
  final String? value;
  const GlobalSettingRow({required this.key, this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<String>(value);
    }
    return map;
  }

  GlobalSettingsCompanion toCompanion(bool nullToAbsent) {
    return GlobalSettingsCompanion(
      key: Value(key),
      value: value == null && nullToAbsent
          ? const Value.absent()
          : Value(value),
    );
  }

  factory GlobalSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GlobalSettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String?>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String?>(value),
    };
  }

  GlobalSettingRow copyWith({
    String? key,
    Value<String?> value = const Value.absent(),
  }) => GlobalSettingRow(
    key: key ?? this.key,
    value: value.present ? value.value : this.value,
  );
  GlobalSettingRow copyWithCompanion(GlobalSettingsCompanion data) {
    return GlobalSettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GlobalSettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GlobalSettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class GlobalSettingsCompanion extends UpdateCompanion<GlobalSettingRow> {
  final Value<String> key;
  final Value<String?> value;
  final Value<int> rowid;
  const GlobalSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GlobalSettingsCompanion.insert({
    required String key,
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : key = Value(key);
  static Insertable<GlobalSettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GlobalSettingsCompanion copyWith({
    Value<String>? key,
    Value<String?>? value,
    Value<int>? rowid,
  }) {
    return GlobalSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GlobalSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RunHistoryEntriesTable extends RunHistoryEntries
    with TableInfo<$RunHistoryEntriesTable, RunHistoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RunHistoryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('default'),
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
    'start_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
    'end_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filesProcessedMeta = const VerificationMeta(
    'filesProcessed',
  );
  @override
  late final GeneratedColumn<int> filesProcessed = GeneratedColumn<int>(
    'files_processed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _foldersProcessedMeta = const VerificationMeta(
    'foldersProcessed',
  );
  @override
  late final GeneratedColumn<int> foldersProcessed = GeneratedColumn<int>(
    'folders_processed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _errorsMeta = const VerificationMeta('errors');
  @override
  late final GeneratedColumn<int> errors = GeneratedColumn<int>(
    'errors',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _configSummaryMeta = const VerificationMeta(
    'configSummary',
  );
  @override
  late final GeneratedColumn<String> configSummary = GeneratedColumn<String>(
    'config_summary',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourcePathMeta = const VerificationMeta(
    'sourcePath',
  );
  @override
  late final GeneratedColumn<String> sourcePath = GeneratedColumn<String>(
    'source_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _destPathMeta = const VerificationMeta(
    'destPath',
  );
  @override
  late final GeneratedColumn<String> destPath = GeneratedColumn<String>(
    'dest_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bytesProcessedMeta = const VerificationMeta(
    'bytesProcessed',
  );
  @override
  late final GeneratedColumn<int> bytesProcessed = GeneratedColumn<int>(
    'bytes_processed',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avgBytesPerSecMeta = const VerificationMeta(
    'avgBytesPerSec',
  );
  @override
  late final GeneratedColumn<int> avgBytesPerSec = GeneratedColumn<int>(
    'avg_bytes_per_sec',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    profileId,
    operation,
    startTime,
    endTime,
    filesProcessed,
    foldersProcessed,
    errors,
    status,
    configSummary,
    sourcePath,
    destPath,
    bytesProcessed,
    avgBytesPerSec,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'run_history';
  @override
  VerificationContext validateIntegrity(
    Insertable<RunHistoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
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
    if (data.containsKey('files_processed')) {
      context.handle(
        _filesProcessedMeta,
        filesProcessed.isAcceptableOrUnknown(
          data['files_processed']!,
          _filesProcessedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_filesProcessedMeta);
    }
    if (data.containsKey('folders_processed')) {
      context.handle(
        _foldersProcessedMeta,
        foldersProcessed.isAcceptableOrUnknown(
          data['folders_processed']!,
          _foldersProcessedMeta,
        ),
      );
    }
    if (data.containsKey('errors')) {
      context.handle(
        _errorsMeta,
        errors.isAcceptableOrUnknown(data['errors']!, _errorsMeta),
      );
    } else if (isInserting) {
      context.missing(_errorsMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('config_summary')) {
      context.handle(
        _configSummaryMeta,
        configSummary.isAcceptableOrUnknown(
          data['config_summary']!,
          _configSummaryMeta,
        ),
      );
    }
    if (data.containsKey('source_path')) {
      context.handle(
        _sourcePathMeta,
        sourcePath.isAcceptableOrUnknown(data['source_path']!, _sourcePathMeta),
      );
    }
    if (data.containsKey('dest_path')) {
      context.handle(
        _destPathMeta,
        destPath.isAcceptableOrUnknown(data['dest_path']!, _destPathMeta),
      );
    }
    if (data.containsKey('bytes_processed')) {
      context.handle(
        _bytesProcessedMeta,
        bytesProcessed.isAcceptableOrUnknown(
          data['bytes_processed']!,
          _bytesProcessedMeta,
        ),
      );
    }
    if (data.containsKey('avg_bytes_per_sec')) {
      context.handle(
        _avgBytesPerSecMeta,
        avgBytesPerSec.isAcceptableOrUnknown(
          data['avg_bytes_per_sec']!,
          _avgBytesPerSecMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RunHistoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RunHistoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_time'],
      )!,
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_time'],
      )!,
      filesProcessed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}files_processed'],
      )!,
      foldersProcessed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}folders_processed'],
      )!,
      errors: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}errors'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      configSummary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config_summary'],
      ),
      sourcePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_path'],
      ),
      destPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dest_path'],
      ),
      bytesProcessed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes_processed'],
      ),
      avgBytesPerSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}avg_bytes_per_sec'],
      ),
    );
  }

  @override
  $RunHistoryEntriesTable createAlias(String alias) {
    return $RunHistoryEntriesTable(attachedDatabase, alias);
  }
}

class RunHistoryRow extends DataClass implements Insertable<RunHistoryRow> {
  final String id;
  final String profileId;
  final String operation;
  final String startTime;
  final String endTime;
  final int filesProcessed;
  final int foldersProcessed;
  final int errors;
  final String status;
  final String? configSummary;
  final String? sourcePath;
  final String? destPath;
  final int? bytesProcessed;
  final int? avgBytesPerSec;
  const RunHistoryRow({
    required this.id,
    required this.profileId,
    required this.operation,
    required this.startTime,
    required this.endTime,
    required this.filesProcessed,
    required this.foldersProcessed,
    required this.errors,
    required this.status,
    this.configSummary,
    this.sourcePath,
    this.destPath,
    this.bytesProcessed,
    this.avgBytesPerSec,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['profile_id'] = Variable<String>(profileId);
    map['operation'] = Variable<String>(operation);
    map['start_time'] = Variable<String>(startTime);
    map['end_time'] = Variable<String>(endTime);
    map['files_processed'] = Variable<int>(filesProcessed);
    map['folders_processed'] = Variable<int>(foldersProcessed);
    map['errors'] = Variable<int>(errors);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || configSummary != null) {
      map['config_summary'] = Variable<String>(configSummary);
    }
    if (!nullToAbsent || sourcePath != null) {
      map['source_path'] = Variable<String>(sourcePath);
    }
    if (!nullToAbsent || destPath != null) {
      map['dest_path'] = Variable<String>(destPath);
    }
    if (!nullToAbsent || bytesProcessed != null) {
      map['bytes_processed'] = Variable<int>(bytesProcessed);
    }
    if (!nullToAbsent || avgBytesPerSec != null) {
      map['avg_bytes_per_sec'] = Variable<int>(avgBytesPerSec);
    }
    return map;
  }

  RunHistoryEntriesCompanion toCompanion(bool nullToAbsent) {
    return RunHistoryEntriesCompanion(
      id: Value(id),
      profileId: Value(profileId),
      operation: Value(operation),
      startTime: Value(startTime),
      endTime: Value(endTime),
      filesProcessed: Value(filesProcessed),
      foldersProcessed: Value(foldersProcessed),
      errors: Value(errors),
      status: Value(status),
      configSummary: configSummary == null && nullToAbsent
          ? const Value.absent()
          : Value(configSummary),
      sourcePath: sourcePath == null && nullToAbsent
          ? const Value.absent()
          : Value(sourcePath),
      destPath: destPath == null && nullToAbsent
          ? const Value.absent()
          : Value(destPath),
      bytesProcessed: bytesProcessed == null && nullToAbsent
          ? const Value.absent()
          : Value(bytesProcessed),
      avgBytesPerSec: avgBytesPerSec == null && nullToAbsent
          ? const Value.absent()
          : Value(avgBytesPerSec),
    );
  }

  factory RunHistoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RunHistoryRow(
      id: serializer.fromJson<String>(json['id']),
      profileId: serializer.fromJson<String>(json['profileId']),
      operation: serializer.fromJson<String>(json['operation']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String>(json['endTime']),
      filesProcessed: serializer.fromJson<int>(json['filesProcessed']),
      foldersProcessed: serializer.fromJson<int>(json['foldersProcessed']),
      errors: serializer.fromJson<int>(json['errors']),
      status: serializer.fromJson<String>(json['status']),
      configSummary: serializer.fromJson<String?>(json['configSummary']),
      sourcePath: serializer.fromJson<String?>(json['sourcePath']),
      destPath: serializer.fromJson<String?>(json['destPath']),
      bytesProcessed: serializer.fromJson<int?>(json['bytesProcessed']),
      avgBytesPerSec: serializer.fromJson<int?>(json['avgBytesPerSec']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'profileId': serializer.toJson<String>(profileId),
      'operation': serializer.toJson<String>(operation),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String>(endTime),
      'filesProcessed': serializer.toJson<int>(filesProcessed),
      'foldersProcessed': serializer.toJson<int>(foldersProcessed),
      'errors': serializer.toJson<int>(errors),
      'status': serializer.toJson<String>(status),
      'configSummary': serializer.toJson<String?>(configSummary),
      'sourcePath': serializer.toJson<String?>(sourcePath),
      'destPath': serializer.toJson<String?>(destPath),
      'bytesProcessed': serializer.toJson<int?>(bytesProcessed),
      'avgBytesPerSec': serializer.toJson<int?>(avgBytesPerSec),
    };
  }

  RunHistoryRow copyWith({
    String? id,
    String? profileId,
    String? operation,
    String? startTime,
    String? endTime,
    int? filesProcessed,
    int? foldersProcessed,
    int? errors,
    String? status,
    Value<String?> configSummary = const Value.absent(),
    Value<String?> sourcePath = const Value.absent(),
    Value<String?> destPath = const Value.absent(),
    Value<int?> bytesProcessed = const Value.absent(),
    Value<int?> avgBytesPerSec = const Value.absent(),
  }) => RunHistoryRow(
    id: id ?? this.id,
    profileId: profileId ?? this.profileId,
    operation: operation ?? this.operation,
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    filesProcessed: filesProcessed ?? this.filesProcessed,
    foldersProcessed: foldersProcessed ?? this.foldersProcessed,
    errors: errors ?? this.errors,
    status: status ?? this.status,
    configSummary: configSummary.present
        ? configSummary.value
        : this.configSummary,
    sourcePath: sourcePath.present ? sourcePath.value : this.sourcePath,
    destPath: destPath.present ? destPath.value : this.destPath,
    bytesProcessed: bytesProcessed.present
        ? bytesProcessed.value
        : this.bytesProcessed,
    avgBytesPerSec: avgBytesPerSec.present
        ? avgBytesPerSec.value
        : this.avgBytesPerSec,
  );
  RunHistoryRow copyWithCompanion(RunHistoryEntriesCompanion data) {
    return RunHistoryRow(
      id: data.id.present ? data.id.value : this.id,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      operation: data.operation.present ? data.operation.value : this.operation,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      filesProcessed: data.filesProcessed.present
          ? data.filesProcessed.value
          : this.filesProcessed,
      foldersProcessed: data.foldersProcessed.present
          ? data.foldersProcessed.value
          : this.foldersProcessed,
      errors: data.errors.present ? data.errors.value : this.errors,
      status: data.status.present ? data.status.value : this.status,
      configSummary: data.configSummary.present
          ? data.configSummary.value
          : this.configSummary,
      sourcePath: data.sourcePath.present
          ? data.sourcePath.value
          : this.sourcePath,
      destPath: data.destPath.present ? data.destPath.value : this.destPath,
      bytesProcessed: data.bytesProcessed.present
          ? data.bytesProcessed.value
          : this.bytesProcessed,
      avgBytesPerSec: data.avgBytesPerSec.present
          ? data.avgBytesPerSec.value
          : this.avgBytesPerSec,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RunHistoryRow(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('operation: $operation, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('filesProcessed: $filesProcessed, ')
          ..write('foldersProcessed: $foldersProcessed, ')
          ..write('errors: $errors, ')
          ..write('status: $status, ')
          ..write('configSummary: $configSummary, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('destPath: $destPath, ')
          ..write('bytesProcessed: $bytesProcessed, ')
          ..write('avgBytesPerSec: $avgBytesPerSec')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    profileId,
    operation,
    startTime,
    endTime,
    filesProcessed,
    foldersProcessed,
    errors,
    status,
    configSummary,
    sourcePath,
    destPath,
    bytesProcessed,
    avgBytesPerSec,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RunHistoryRow &&
          other.id == this.id &&
          other.profileId == this.profileId &&
          other.operation == this.operation &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.filesProcessed == this.filesProcessed &&
          other.foldersProcessed == this.foldersProcessed &&
          other.errors == this.errors &&
          other.status == this.status &&
          other.configSummary == this.configSummary &&
          other.sourcePath == this.sourcePath &&
          other.destPath == this.destPath &&
          other.bytesProcessed == this.bytesProcessed &&
          other.avgBytesPerSec == this.avgBytesPerSec);
}

class RunHistoryEntriesCompanion extends UpdateCompanion<RunHistoryRow> {
  final Value<String> id;
  final Value<String> profileId;
  final Value<String> operation;
  final Value<String> startTime;
  final Value<String> endTime;
  final Value<int> filesProcessed;
  final Value<int> foldersProcessed;
  final Value<int> errors;
  final Value<String> status;
  final Value<String?> configSummary;
  final Value<String?> sourcePath;
  final Value<String?> destPath;
  final Value<int?> bytesProcessed;
  final Value<int?> avgBytesPerSec;
  final Value<int> rowid;
  const RunHistoryEntriesCompanion({
    this.id = const Value.absent(),
    this.profileId = const Value.absent(),
    this.operation = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.filesProcessed = const Value.absent(),
    this.foldersProcessed = const Value.absent(),
    this.errors = const Value.absent(),
    this.status = const Value.absent(),
    this.configSummary = const Value.absent(),
    this.sourcePath = const Value.absent(),
    this.destPath = const Value.absent(),
    this.bytesProcessed = const Value.absent(),
    this.avgBytesPerSec = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RunHistoryEntriesCompanion.insert({
    required String id,
    this.profileId = const Value.absent(),
    required String operation,
    required String startTime,
    required String endTime,
    required int filesProcessed,
    this.foldersProcessed = const Value.absent(),
    required int errors,
    required String status,
    this.configSummary = const Value.absent(),
    this.sourcePath = const Value.absent(),
    this.destPath = const Value.absent(),
    this.bytesProcessed = const Value.absent(),
    this.avgBytesPerSec = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operation = Value(operation),
       startTime = Value(startTime),
       endTime = Value(endTime),
       filesProcessed = Value(filesProcessed),
       errors = Value(errors),
       status = Value(status);
  static Insertable<RunHistoryRow> custom({
    Expression<String>? id,
    Expression<String>? profileId,
    Expression<String>? operation,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<int>? filesProcessed,
    Expression<int>? foldersProcessed,
    Expression<int>? errors,
    Expression<String>? status,
    Expression<String>? configSummary,
    Expression<String>? sourcePath,
    Expression<String>? destPath,
    Expression<int>? bytesProcessed,
    Expression<int>? avgBytesPerSec,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (profileId != null) 'profile_id': profileId,
      if (operation != null) 'operation': operation,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (filesProcessed != null) 'files_processed': filesProcessed,
      if (foldersProcessed != null) 'folders_processed': foldersProcessed,
      if (errors != null) 'errors': errors,
      if (status != null) 'status': status,
      if (configSummary != null) 'config_summary': configSummary,
      if (sourcePath != null) 'source_path': sourcePath,
      if (destPath != null) 'dest_path': destPath,
      if (bytesProcessed != null) 'bytes_processed': bytesProcessed,
      if (avgBytesPerSec != null) 'avg_bytes_per_sec': avgBytesPerSec,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RunHistoryEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? profileId,
    Value<String>? operation,
    Value<String>? startTime,
    Value<String>? endTime,
    Value<int>? filesProcessed,
    Value<int>? foldersProcessed,
    Value<int>? errors,
    Value<String>? status,
    Value<String?>? configSummary,
    Value<String?>? sourcePath,
    Value<String?>? destPath,
    Value<int?>? bytesProcessed,
    Value<int?>? avgBytesPerSec,
    Value<int>? rowid,
  }) {
    return RunHistoryEntriesCompanion(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      operation: operation ?? this.operation,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      filesProcessed: filesProcessed ?? this.filesProcessed,
      foldersProcessed: foldersProcessed ?? this.foldersProcessed,
      errors: errors ?? this.errors,
      status: status ?? this.status,
      configSummary: configSummary ?? this.configSummary,
      sourcePath: sourcePath ?? this.sourcePath,
      destPath: destPath ?? this.destPath,
      bytesProcessed: bytesProcessed ?? this.bytesProcessed,
      avgBytesPerSec: avgBytesPerSec ?? this.avgBytesPerSec,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (filesProcessed.present) {
      map['files_processed'] = Variable<int>(filesProcessed.value);
    }
    if (foldersProcessed.present) {
      map['folders_processed'] = Variable<int>(foldersProcessed.value);
    }
    if (errors.present) {
      map['errors'] = Variable<int>(errors.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (configSummary.present) {
      map['config_summary'] = Variable<String>(configSummary.value);
    }
    if (sourcePath.present) {
      map['source_path'] = Variable<String>(sourcePath.value);
    }
    if (destPath.present) {
      map['dest_path'] = Variable<String>(destPath.value);
    }
    if (bytesProcessed.present) {
      map['bytes_processed'] = Variable<int>(bytesProcessed.value);
    }
    if (avgBytesPerSec.present) {
      map['avg_bytes_per_sec'] = Variable<int>(avgBytesPerSec.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RunHistoryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('operation: $operation, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('filesProcessed: $filesProcessed, ')
          ..write('foldersProcessed: $foldersProcessed, ')
          ..write('errors: $errors, ')
          ..write('status: $status, ')
          ..write('configSummary: $configSummary, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('destPath: $destPath, ')
          ..write('bytesProcessed: $bytesProcessed, ')
          ..write('avgBytesPerSec: $avgBytesPerSec, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PipelinesTable extends Pipelines
    with TableInfo<$PipelinesTable, PipelineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PipelinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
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
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stepsJsonMeta = const VerificationMeta(
    'stepsJson',
  );
  @override
  late final GeneratedColumn<String> stepsJson = GeneratedColumn<String>(
    'steps_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduleJsonMeta = const VerificationMeta(
    'scheduleJson',
  );
  @override
  late final GeneratedColumn<String> scheduleJson = GeneratedColumn<String>(
    'schedule_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _lastRunAtMeta = const VerificationMeta(
    'lastRunAt',
  );
  @override
  late final GeneratedColumn<String> lastRunAt = GeneratedColumn<String>(
    'last_run_at',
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
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    profileId,
    name,
    description,
    stepsJson,
    scheduleJson,
    isEnabled,
    lastRunAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pipelines';
  @override
  VerificationContext validateIntegrity(
    Insertable<PipelineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('steps_json')) {
      context.handle(
        _stepsJsonMeta,
        stepsJson.isAcceptableOrUnknown(data['steps_json']!, _stepsJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_stepsJsonMeta);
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
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('last_run_at')) {
      context.handle(
        _lastRunAtMeta,
        lastRunAt.isAcceptableOrUnknown(data['last_run_at']!, _lastRunAtMeta),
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
  PipelineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PipelineRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      stepsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}steps_json'],
      )!,
      scheduleJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}schedule_json'],
      ),
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      lastRunAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_run_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      ),
    );
  }

  @override
  $PipelinesTable createAlias(String alias) {
    return $PipelinesTable(attachedDatabase, alias);
  }
}

class PipelineRow extends DataClass implements Insertable<PipelineRow> {
  final String id;
  final String profileId;
  final String name;
  final String? description;
  final String stepsJson;
  final String? scheduleJson;
  final bool isEnabled;
  final String? lastRunAt;
  final String? updatedAt;
  const PipelineRow({
    required this.id,
    required this.profileId,
    required this.name,
    this.description,
    required this.stepsJson,
    this.scheduleJson,
    required this.isEnabled,
    this.lastRunAt,
    this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['profile_id'] = Variable<String>(profileId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['steps_json'] = Variable<String>(stepsJson);
    if (!nullToAbsent || scheduleJson != null) {
      map['schedule_json'] = Variable<String>(scheduleJson);
    }
    map['is_enabled'] = Variable<bool>(isEnabled);
    if (!nullToAbsent || lastRunAt != null) {
      map['last_run_at'] = Variable<String>(lastRunAt);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<String>(updatedAt);
    }
    return map;
  }

  PipelinesCompanion toCompanion(bool nullToAbsent) {
    return PipelinesCompanion(
      id: Value(id),
      profileId: Value(profileId),
      name: Value(name),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      stepsJson: Value(stepsJson),
      scheduleJson: scheduleJson == null && nullToAbsent
          ? const Value.absent()
          : Value(scheduleJson),
      isEnabled: Value(isEnabled),
      lastRunAt: lastRunAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastRunAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
    );
  }

  factory PipelineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PipelineRow(
      id: serializer.fromJson<String>(json['id']),
      profileId: serializer.fromJson<String>(json['profileId']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String?>(json['description']),
      stepsJson: serializer.fromJson<String>(json['stepsJson']),
      scheduleJson: serializer.fromJson<String?>(json['scheduleJson']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      lastRunAt: serializer.fromJson<String?>(json['lastRunAt']),
      updatedAt: serializer.fromJson<String?>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'profileId': serializer.toJson<String>(profileId),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String?>(description),
      'stepsJson': serializer.toJson<String>(stepsJson),
      'scheduleJson': serializer.toJson<String?>(scheduleJson),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'lastRunAt': serializer.toJson<String?>(lastRunAt),
      'updatedAt': serializer.toJson<String?>(updatedAt),
    };
  }

  PipelineRow copyWith({
    String? id,
    String? profileId,
    String? name,
    Value<String?> description = const Value.absent(),
    String? stepsJson,
    Value<String?> scheduleJson = const Value.absent(),
    bool? isEnabled,
    Value<String?> lastRunAt = const Value.absent(),
    Value<String?> updatedAt = const Value.absent(),
  }) => PipelineRow(
    id: id ?? this.id,
    profileId: profileId ?? this.profileId,
    name: name ?? this.name,
    description: description.present ? description.value : this.description,
    stepsJson: stepsJson ?? this.stepsJson,
    scheduleJson: scheduleJson.present ? scheduleJson.value : this.scheduleJson,
    isEnabled: isEnabled ?? this.isEnabled,
    lastRunAt: lastRunAt.present ? lastRunAt.value : this.lastRunAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
  );
  PipelineRow copyWithCompanion(PipelinesCompanion data) {
    return PipelineRow(
      id: data.id.present ? data.id.value : this.id,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present
          ? data.description.value
          : this.description,
      stepsJson: data.stepsJson.present ? data.stepsJson.value : this.stepsJson,
      scheduleJson: data.scheduleJson.present
          ? data.scheduleJson.value
          : this.scheduleJson,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      lastRunAt: data.lastRunAt.present ? data.lastRunAt.value : this.lastRunAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PipelineRow(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('scheduleJson: $scheduleJson, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('lastRunAt: $lastRunAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    profileId,
    name,
    description,
    stepsJson,
    scheduleJson,
    isEnabled,
    lastRunAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PipelineRow &&
          other.id == this.id &&
          other.profileId == this.profileId &&
          other.name == this.name &&
          other.description == this.description &&
          other.stepsJson == this.stepsJson &&
          other.scheduleJson == this.scheduleJson &&
          other.isEnabled == this.isEnabled &&
          other.lastRunAt == this.lastRunAt &&
          other.updatedAt == this.updatedAt);
}

class PipelinesCompanion extends UpdateCompanion<PipelineRow> {
  final Value<String> id;
  final Value<String> profileId;
  final Value<String> name;
  final Value<String?> description;
  final Value<String> stepsJson;
  final Value<String?> scheduleJson;
  final Value<bool> isEnabled;
  final Value<String?> lastRunAt;
  final Value<String?> updatedAt;
  final Value<int> rowid;
  const PipelinesCompanion({
    this.id = const Value.absent(),
    this.profileId = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.stepsJson = const Value.absent(),
    this.scheduleJson = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.lastRunAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PipelinesCompanion.insert({
    required String id,
    required String profileId,
    required String name,
    this.description = const Value.absent(),
    required String stepsJson,
    this.scheduleJson = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.lastRunAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       profileId = Value(profileId),
       name = Value(name),
       stepsJson = Value(stepsJson);
  static Insertable<PipelineRow> custom({
    Expression<String>? id,
    Expression<String>? profileId,
    Expression<String>? name,
    Expression<String>? description,
    Expression<String>? stepsJson,
    Expression<String>? scheduleJson,
    Expression<bool>? isEnabled,
    Expression<String>? lastRunAt,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (profileId != null) 'profile_id': profileId,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (stepsJson != null) 'steps_json': stepsJson,
      if (scheduleJson != null) 'schedule_json': scheduleJson,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (lastRunAt != null) 'last_run_at': lastRunAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PipelinesCompanion copyWith({
    Value<String>? id,
    Value<String>? profileId,
    Value<String>? name,
    Value<String?>? description,
    Value<String>? stepsJson,
    Value<String?>? scheduleJson,
    Value<bool>? isEnabled,
    Value<String?>? lastRunAt,
    Value<String?>? updatedAt,
    Value<int>? rowid,
  }) {
    return PipelinesCompanion(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      name: name ?? this.name,
      description: description ?? this.description,
      stepsJson: stepsJson ?? this.stepsJson,
      scheduleJson: scheduleJson ?? this.scheduleJson,
      isEnabled: isEnabled ?? this.isEnabled,
      lastRunAt: lastRunAt ?? this.lastRunAt,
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
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (stepsJson.present) {
      map['steps_json'] = Variable<String>(stepsJson.value);
    }
    if (scheduleJson.present) {
      map['schedule_json'] = Variable<String>(scheduleJson.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (lastRunAt.present) {
      map['last_run_at'] = Variable<String>(lastRunAt.value);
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
    return (StringBuffer('PipelinesCompanion(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('scheduleJson: $scheduleJson, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('lastRunAt: $lastRunAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FailedFileEntriesTable extends FailedFileEntries
    with TableInfo<$FailedFileEntriesTable, FailedFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FailedFileEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _runIdMeta = const VerificationMeta('runId');
  @override
  late final GeneratedColumn<String> runId = GeneratedColumn<String>(
    'run_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourcePathMeta = const VerificationMeta(
    'sourcePath',
  );
  @override
  late final GeneratedColumn<String> sourcePath = GeneratedColumn<String>(
    'source_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _destPathMeta = const VerificationMeta(
    'destPath',
  );
  @override
  late final GeneratedColumn<String> destPath = GeneratedColumn<String>(
    'dest_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    runId,
    profileId,
    operation,
    sourcePath,
    destPath,
    reason,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'failed_file_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<FailedFileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('run_id')) {
      context.handle(
        _runIdMeta,
        runId.isAcceptableOrUnknown(data['run_id']!, _runIdMeta),
      );
    } else if (isInserting) {
      context.missing(_runIdMeta);
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('source_path')) {
      context.handle(
        _sourcePathMeta,
        sourcePath.isAcceptableOrUnknown(data['source_path']!, _sourcePathMeta),
      );
    } else if (isInserting) {
      context.missing(_sourcePathMeta);
    }
    if (data.containsKey('dest_path')) {
      context.handle(
        _destPathMeta,
        destPath.isAcceptableOrUnknown(data['dest_path']!, _destPathMeta),
      );
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FailedFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FailedFileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      runId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}run_id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      sourcePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_path'],
      )!,
      destPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dest_path'],
      ),
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $FailedFileEntriesTable createAlias(String alias) {
    return $FailedFileEntriesTable(attachedDatabase, alias);
  }
}

class FailedFileRow extends DataClass implements Insertable<FailedFileRow> {
  final String id;
  final String runId;
  final String profileId;
  final String operation;
  final String sourcePath;
  final String? destPath;
  final String reason;
  final String createdAt;
  const FailedFileRow({
    required this.id,
    required this.runId,
    required this.profileId,
    required this.operation,
    required this.sourcePath,
    this.destPath,
    required this.reason,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['run_id'] = Variable<String>(runId);
    map['profile_id'] = Variable<String>(profileId);
    map['operation'] = Variable<String>(operation);
    map['source_path'] = Variable<String>(sourcePath);
    if (!nullToAbsent || destPath != null) {
      map['dest_path'] = Variable<String>(destPath);
    }
    map['reason'] = Variable<String>(reason);
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  FailedFileEntriesCompanion toCompanion(bool nullToAbsent) {
    return FailedFileEntriesCompanion(
      id: Value(id),
      runId: Value(runId),
      profileId: Value(profileId),
      operation: Value(operation),
      sourcePath: Value(sourcePath),
      destPath: destPath == null && nullToAbsent
          ? const Value.absent()
          : Value(destPath),
      reason: Value(reason),
      createdAt: Value(createdAt),
    );
  }

  factory FailedFileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FailedFileRow(
      id: serializer.fromJson<String>(json['id']),
      runId: serializer.fromJson<String>(json['runId']),
      profileId: serializer.fromJson<String>(json['profileId']),
      operation: serializer.fromJson<String>(json['operation']),
      sourcePath: serializer.fromJson<String>(json['sourcePath']),
      destPath: serializer.fromJson<String?>(json['destPath']),
      reason: serializer.fromJson<String>(json['reason']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'runId': serializer.toJson<String>(runId),
      'profileId': serializer.toJson<String>(profileId),
      'operation': serializer.toJson<String>(operation),
      'sourcePath': serializer.toJson<String>(sourcePath),
      'destPath': serializer.toJson<String?>(destPath),
      'reason': serializer.toJson<String>(reason),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  FailedFileRow copyWith({
    String? id,
    String? runId,
    String? profileId,
    String? operation,
    String? sourcePath,
    Value<String?> destPath = const Value.absent(),
    String? reason,
    String? createdAt,
  }) => FailedFileRow(
    id: id ?? this.id,
    runId: runId ?? this.runId,
    profileId: profileId ?? this.profileId,
    operation: operation ?? this.operation,
    sourcePath: sourcePath ?? this.sourcePath,
    destPath: destPath.present ? destPath.value : this.destPath,
    reason: reason ?? this.reason,
    createdAt: createdAt ?? this.createdAt,
  );
  FailedFileRow copyWithCompanion(FailedFileEntriesCompanion data) {
    return FailedFileRow(
      id: data.id.present ? data.id.value : this.id,
      runId: data.runId.present ? data.runId.value : this.runId,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      operation: data.operation.present ? data.operation.value : this.operation,
      sourcePath: data.sourcePath.present
          ? data.sourcePath.value
          : this.sourcePath,
      destPath: data.destPath.present ? data.destPath.value : this.destPath,
      reason: data.reason.present ? data.reason.value : this.reason,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FailedFileRow(')
          ..write('id: $id, ')
          ..write('runId: $runId, ')
          ..write('profileId: $profileId, ')
          ..write('operation: $operation, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('destPath: $destPath, ')
          ..write('reason: $reason, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    runId,
    profileId,
    operation,
    sourcePath,
    destPath,
    reason,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FailedFileRow &&
          other.id == this.id &&
          other.runId == this.runId &&
          other.profileId == this.profileId &&
          other.operation == this.operation &&
          other.sourcePath == this.sourcePath &&
          other.destPath == this.destPath &&
          other.reason == this.reason &&
          other.createdAt == this.createdAt);
}

class FailedFileEntriesCompanion extends UpdateCompanion<FailedFileRow> {
  final Value<String> id;
  final Value<String> runId;
  final Value<String> profileId;
  final Value<String> operation;
  final Value<String> sourcePath;
  final Value<String?> destPath;
  final Value<String> reason;
  final Value<String> createdAt;
  final Value<int> rowid;
  const FailedFileEntriesCompanion({
    this.id = const Value.absent(),
    this.runId = const Value.absent(),
    this.profileId = const Value.absent(),
    this.operation = const Value.absent(),
    this.sourcePath = const Value.absent(),
    this.destPath = const Value.absent(),
    this.reason = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FailedFileEntriesCompanion.insert({
    required String id,
    required String runId,
    required String profileId,
    required String operation,
    required String sourcePath,
    this.destPath = const Value.absent(),
    required String reason,
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       runId = Value(runId),
       profileId = Value(profileId),
       operation = Value(operation),
       sourcePath = Value(sourcePath),
       reason = Value(reason),
       createdAt = Value(createdAt);
  static Insertable<FailedFileRow> custom({
    Expression<String>? id,
    Expression<String>? runId,
    Expression<String>? profileId,
    Expression<String>? operation,
    Expression<String>? sourcePath,
    Expression<String>? destPath,
    Expression<String>? reason,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (runId != null) 'run_id': runId,
      if (profileId != null) 'profile_id': profileId,
      if (operation != null) 'operation': operation,
      if (sourcePath != null) 'source_path': sourcePath,
      if (destPath != null) 'dest_path': destPath,
      if (reason != null) 'reason': reason,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FailedFileEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? runId,
    Value<String>? profileId,
    Value<String>? operation,
    Value<String>? sourcePath,
    Value<String?>? destPath,
    Value<String>? reason,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return FailedFileEntriesCompanion(
      id: id ?? this.id,
      runId: runId ?? this.runId,
      profileId: profileId ?? this.profileId,
      operation: operation ?? this.operation,
      sourcePath: sourcePath ?? this.sourcePath,
      destPath: destPath ?? this.destPath,
      reason: reason ?? this.reason,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (runId.present) {
      map['run_id'] = Variable<String>(runId.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (sourcePath.present) {
      map['source_path'] = Variable<String>(sourcePath.value);
    }
    if (destPath.present) {
      map['dest_path'] = Variable<String>(destPath.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FailedFileEntriesCompanion(')
          ..write('id: $id, ')
          ..write('runId: $runId, ')
          ..write('profileId: $profileId, ')
          ..write('operation: $operation, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('destPath: $destPath, ')
          ..write('reason: $reason, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ProfilesTable profiles = $ProfilesTable(this);
  late final $ProfileConfigsTable profileConfigs = $ProfileConfigsTable(this);
  late final $GlobalSettingsTable globalSettings = $GlobalSettingsTable(this);
  late final $RunHistoryEntriesTable runHistoryEntries =
      $RunHistoryEntriesTable(this);
  late final $PipelinesTable pipelines = $PipelinesTable(this);
  late final $FailedFileEntriesTable failedFileEntries =
      $FailedFileEntriesTable(this);
  late final Index idxRunHistoryProfile = Index(
    'idx_run_history_profile',
    'CREATE INDEX idx_run_history_profile ON run_history (profile_id)',
  );
  late final Index idxRunHistoryOperation = Index(
    'idx_run_history_operation',
    'CREATE INDEX idx_run_history_operation ON run_history (operation)',
  );
  late final Index idxRunHistoryStartTime = Index(
    'idx_run_history_start_time',
    'CREATE INDEX idx_run_history_start_time ON run_history (start_time)',
  );
  late final Index idxPipelinesProfile = Index(
    'idx_pipelines_profile',
    'CREATE INDEX idx_pipelines_profile ON pipelines (profile_id)',
  );
  late final Index idxFailedFilesRun = Index(
    'idx_failed_files_run',
    'CREATE INDEX idx_failed_files_run ON failed_file_entries (run_id)',
  );
  late final Index idxFailedFilesProfile = Index(
    'idx_failed_files_profile',
    'CREATE INDEX idx_failed_files_profile ON failed_file_entries (profile_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    profiles,
    profileConfigs,
    globalSettings,
    runHistoryEntries,
    pipelines,
    failedFileEntries,
    idxRunHistoryProfile,
    idxRunHistoryOperation,
    idxRunHistoryStartTime,
    idxPipelinesProfile,
    idxFailedFilesRun,
    idxFailedFilesProfile,
  ];
}

typedef $$ProfilesTableCreateCompanionBuilder =
    ProfilesCompanion Function({
      required String id,
      required String name,
      Value<String?> description,
      Value<bool> isPinned,
      Value<String?> lastUsedAt,
      Value<String?> createdAt,
      Value<String?> updatedAt,
      Value<int> rowid,
    });
typedef $$ProfilesTableUpdateCompanionBuilder =
    ProfilesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> description,
      Value<bool> isPinned,
      Value<String?> lastUsedAt,
      Value<String?> createdAt,
      Value<String?> updatedAt,
      Value<int> rowid,
    });

class $$ProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $ProfilesTable> {
  $$ProfilesTableFilterComposer({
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

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $ProfilesTable> {
  $$ProfilesTableOrderingComposer({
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

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProfilesTable> {
  $$ProfilesTableAnnotationComposer({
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

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => column);

  GeneratedColumn<String> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProfilesTable,
          ProfileRow,
          $$ProfilesTableFilterComposer,
          $$ProfilesTableOrderingComposer,
          $$ProfilesTableAnnotationComposer,
          $$ProfilesTableCreateCompanionBuilder,
          $$ProfilesTableUpdateCompanionBuilder,
          (
            ProfileRow,
            BaseReferences<_$AppDatabase, $ProfilesTable, ProfileRow>,
          ),
          ProfileRow,
          PrefetchHooks Function()
        > {
  $$ProfilesTableTableManager(_$AppDatabase db, $ProfilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<String?> lastUsedAt = const Value.absent(),
                Value<String?> createdAt = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion(
                id: id,
                name: name,
                description: description,
                isPinned: isPinned,
                lastUsedAt: lastUsedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> description = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<String?> lastUsedAt = const Value.absent(),
                Value<String?> createdAt = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion.insert(
                id: id,
                name: name,
                description: description,
                isPinned: isPinned,
                lastUsedAt: lastUsedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProfilesTable, ProfileRow>(table),
                  BaseReferences<_$AppDatabase, $ProfilesTable, ProfileRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProfilesTable,
      ProfileRow,
      $$ProfilesTableFilterComposer,
      $$ProfilesTableOrderingComposer,
      $$ProfilesTableAnnotationComposer,
      $$ProfilesTableCreateCompanionBuilder,
      $$ProfilesTableUpdateCompanionBuilder,
      (ProfileRow, BaseReferences<_$AppDatabase, $ProfilesTable, ProfileRow>),
      ProfileRow,
      PrefetchHooks Function()
    >;
typedef $$ProfileConfigsTableCreateCompanionBuilder =
    ProfileConfigsCompanion Function({
      required String profileId,
      required String key,
      required String valueType,
      Value<String?> value,
      Value<int> rowid,
    });
typedef $$ProfileConfigsTableUpdateCompanionBuilder =
    ProfileConfigsCompanion Function({
      Value<String> profileId,
      Value<String> key,
      Value<String> valueType,
      Value<String?> value,
      Value<int> rowid,
    });

class $$ProfileConfigsTableFilterComposer
    extends Composer<_$AppDatabase, $ProfileConfigsTable> {
  $$ProfileConfigsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueType => $composableBuilder(
    column: $table.valueType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProfileConfigsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProfileConfigsTable> {
  $$ProfileConfigsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueType => $composableBuilder(
    column: $table.valueType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProfileConfigsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProfileConfigsTable> {
  $$ProfileConfigsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get valueType =>
      $composableBuilder(column: $table.valueType, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$ProfileConfigsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProfileConfigsTable,
          ProfileConfigRow,
          $$ProfileConfigsTableFilterComposer,
          $$ProfileConfigsTableOrderingComposer,
          $$ProfileConfigsTableAnnotationComposer,
          $$ProfileConfigsTableCreateCompanionBuilder,
          $$ProfileConfigsTableUpdateCompanionBuilder,
          (
            ProfileConfigRow,
            BaseReferences<
              _$AppDatabase,
              $ProfileConfigsTable,
              ProfileConfigRow
            >,
          ),
          ProfileConfigRow,
          PrefetchHooks Function()
        > {
  $$ProfileConfigsTableTableManager(
    _$AppDatabase db,
    $ProfileConfigsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfileConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfileConfigsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfileConfigsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> valueType = const Value.absent(),
                Value<String?> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfileConfigsCompanion(
                profileId: profileId,
                key: key,
                valueType: valueType,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String key,
                required String valueType,
                Value<String?> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfileConfigsCompanion.insert(
                profileId: profileId,
                key: key,
                valueType: valueType,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProfileConfigsTable, ProfileConfigRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ProfileConfigsTable,
                    ProfileConfigRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProfileConfigsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProfileConfigsTable,
      ProfileConfigRow,
      $$ProfileConfigsTableFilterComposer,
      $$ProfileConfigsTableOrderingComposer,
      $$ProfileConfigsTableAnnotationComposer,
      $$ProfileConfigsTableCreateCompanionBuilder,
      $$ProfileConfigsTableUpdateCompanionBuilder,
      (
        ProfileConfigRow,
        BaseReferences<_$AppDatabase, $ProfileConfigsTable, ProfileConfigRow>,
      ),
      ProfileConfigRow,
      PrefetchHooks Function()
    >;
typedef $$GlobalSettingsTableCreateCompanionBuilder =
    GlobalSettingsCompanion Function({
      required String key,
      Value<String?> value,
      Value<int> rowid,
    });
typedef $$GlobalSettingsTableUpdateCompanionBuilder =
    GlobalSettingsCompanion Function({
      Value<String> key,
      Value<String?> value,
      Value<int> rowid,
    });

class $$GlobalSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $GlobalSettingsTable> {
  $$GlobalSettingsTableFilterComposer({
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

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GlobalSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $GlobalSettingsTable> {
  $$GlobalSettingsTableOrderingComposer({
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

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GlobalSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GlobalSettingsTable> {
  $$GlobalSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$GlobalSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GlobalSettingsTable,
          GlobalSettingRow,
          $$GlobalSettingsTableFilterComposer,
          $$GlobalSettingsTableOrderingComposer,
          $$GlobalSettingsTableAnnotationComposer,
          $$GlobalSettingsTableCreateCompanionBuilder,
          $$GlobalSettingsTableUpdateCompanionBuilder,
          (
            GlobalSettingRow,
            BaseReferences<
              _$AppDatabase,
              $GlobalSettingsTable,
              GlobalSettingRow
            >,
          ),
          GlobalSettingRow,
          PrefetchHooks Function()
        > {
  $$GlobalSettingsTableTableManager(
    _$AppDatabase db,
    $GlobalSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GlobalSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GlobalSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GlobalSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String?> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) =>
                  GlobalSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                Value<String?> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GlobalSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GlobalSettingsTable, GlobalSettingRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $GlobalSettingsTable,
                    GlobalSettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GlobalSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GlobalSettingsTable,
      GlobalSettingRow,
      $$GlobalSettingsTableFilterComposer,
      $$GlobalSettingsTableOrderingComposer,
      $$GlobalSettingsTableAnnotationComposer,
      $$GlobalSettingsTableCreateCompanionBuilder,
      $$GlobalSettingsTableUpdateCompanionBuilder,
      (
        GlobalSettingRow,
        BaseReferences<_$AppDatabase, $GlobalSettingsTable, GlobalSettingRow>,
      ),
      GlobalSettingRow,
      PrefetchHooks Function()
    >;
typedef $$RunHistoryEntriesTableCreateCompanionBuilder =
    RunHistoryEntriesCompanion Function({
      required String id,
      Value<String> profileId,
      required String operation,
      required String startTime,
      required String endTime,
      required int filesProcessed,
      Value<int> foldersProcessed,
      required int errors,
      required String status,
      Value<String?> configSummary,
      Value<String?> sourcePath,
      Value<String?> destPath,
      Value<int?> bytesProcessed,
      Value<int?> avgBytesPerSec,
      Value<int> rowid,
    });
typedef $$RunHistoryEntriesTableUpdateCompanionBuilder =
    RunHistoryEntriesCompanion Function({
      Value<String> id,
      Value<String> profileId,
      Value<String> operation,
      Value<String> startTime,
      Value<String> endTime,
      Value<int> filesProcessed,
      Value<int> foldersProcessed,
      Value<int> errors,
      Value<String> status,
      Value<String?> configSummary,
      Value<String?> sourcePath,
      Value<String?> destPath,
      Value<int?> bytesProcessed,
      Value<int?> avgBytesPerSec,
      Value<int> rowid,
    });

class $$RunHistoryEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $RunHistoryEntriesTable> {
  $$RunHistoryEntriesTableFilterComposer({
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

  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get filesProcessed => $composableBuilder(
    column: $table.filesProcessed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get foldersProcessed => $composableBuilder(
    column: $table.foldersProcessed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get errors => $composableBuilder(
    column: $table.errors,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configSummary => $composableBuilder(
    column: $table.configSummary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get destPath => $composableBuilder(
    column: $table.destPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytesProcessed => $composableBuilder(
    column: $table.bytesProcessed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get avgBytesPerSec => $composableBuilder(
    column: $table.avgBytesPerSec,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RunHistoryEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $RunHistoryEntriesTable> {
  $$RunHistoryEntriesTableOrderingComposer({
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

  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get filesProcessed => $composableBuilder(
    column: $table.filesProcessed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get foldersProcessed => $composableBuilder(
    column: $table.foldersProcessed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get errors => $composableBuilder(
    column: $table.errors,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get configSummary => $composableBuilder(
    column: $table.configSummary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get destPath => $composableBuilder(
    column: $table.destPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytesProcessed => $composableBuilder(
    column: $table.bytesProcessed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get avgBytesPerSec => $composableBuilder(
    column: $table.avgBytesPerSec,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RunHistoryEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RunHistoryEntriesTable> {
  $$RunHistoryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<int> get filesProcessed => $composableBuilder(
    column: $table.filesProcessed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get foldersProcessed => $composableBuilder(
    column: $table.foldersProcessed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get errors =>
      $composableBuilder(column: $table.errors, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get configSummary => $composableBuilder(
    column: $table.configSummary,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get destPath =>
      $composableBuilder(column: $table.destPath, builder: (column) => column);

  GeneratedColumn<int> get bytesProcessed => $composableBuilder(
    column: $table.bytesProcessed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get avgBytesPerSec => $composableBuilder(
    column: $table.avgBytesPerSec,
    builder: (column) => column,
  );
}

class $$RunHistoryEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RunHistoryEntriesTable,
          RunHistoryRow,
          $$RunHistoryEntriesTableFilterComposer,
          $$RunHistoryEntriesTableOrderingComposer,
          $$RunHistoryEntriesTableAnnotationComposer,
          $$RunHistoryEntriesTableCreateCompanionBuilder,
          $$RunHistoryEntriesTableUpdateCompanionBuilder,
          (
            RunHistoryRow,
            BaseReferences<
              _$AppDatabase,
              $RunHistoryEntriesTable,
              RunHistoryRow
            >,
          ),
          RunHistoryRow,
          PrefetchHooks Function()
        > {
  $$RunHistoryEntriesTableTableManager(
    _$AppDatabase db,
    $RunHistoryEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RunHistoryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RunHistoryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RunHistoryEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> startTime = const Value.absent(),
                Value<String> endTime = const Value.absent(),
                Value<int> filesProcessed = const Value.absent(),
                Value<int> foldersProcessed = const Value.absent(),
                Value<int> errors = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> configSummary = const Value.absent(),
                Value<String?> sourcePath = const Value.absent(),
                Value<String?> destPath = const Value.absent(),
                Value<int?> bytesProcessed = const Value.absent(),
                Value<int?> avgBytesPerSec = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RunHistoryEntriesCompanion(
                id: id,
                profileId: profileId,
                operation: operation,
                startTime: startTime,
                endTime: endTime,
                filesProcessed: filesProcessed,
                foldersProcessed: foldersProcessed,
                errors: errors,
                status: status,
                configSummary: configSummary,
                sourcePath: sourcePath,
                destPath: destPath,
                bytesProcessed: bytesProcessed,
                avgBytesPerSec: avgBytesPerSec,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> profileId = const Value.absent(),
                required String operation,
                required String startTime,
                required String endTime,
                required int filesProcessed,
                Value<int> foldersProcessed = const Value.absent(),
                required int errors,
                required String status,
                Value<String?> configSummary = const Value.absent(),
                Value<String?> sourcePath = const Value.absent(),
                Value<String?> destPath = const Value.absent(),
                Value<int?> bytesProcessed = const Value.absent(),
                Value<int?> avgBytesPerSec = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RunHistoryEntriesCompanion.insert(
                id: id,
                profileId: profileId,
                operation: operation,
                startTime: startTime,
                endTime: endTime,
                filesProcessed: filesProcessed,
                foldersProcessed: foldersProcessed,
                errors: errors,
                status: status,
                configSummary: configSummary,
                sourcePath: sourcePath,
                destPath: destPath,
                bytesProcessed: bytesProcessed,
                avgBytesPerSec: avgBytesPerSec,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RunHistoryEntriesTable, RunHistoryRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RunHistoryEntriesTable,
                    RunHistoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RunHistoryEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RunHistoryEntriesTable,
      RunHistoryRow,
      $$RunHistoryEntriesTableFilterComposer,
      $$RunHistoryEntriesTableOrderingComposer,
      $$RunHistoryEntriesTableAnnotationComposer,
      $$RunHistoryEntriesTableCreateCompanionBuilder,
      $$RunHistoryEntriesTableUpdateCompanionBuilder,
      (
        RunHistoryRow,
        BaseReferences<_$AppDatabase, $RunHistoryEntriesTable, RunHistoryRow>,
      ),
      RunHistoryRow,
      PrefetchHooks Function()
    >;
typedef $$PipelinesTableCreateCompanionBuilder =
    PipelinesCompanion Function({
      required String id,
      required String profileId,
      required String name,
      Value<String?> description,
      required String stepsJson,
      Value<String?> scheduleJson,
      Value<bool> isEnabled,
      Value<String?> lastRunAt,
      Value<String?> updatedAt,
      Value<int> rowid,
    });
typedef $$PipelinesTableUpdateCompanionBuilder =
    PipelinesCompanion Function({
      Value<String> id,
      Value<String> profileId,
      Value<String> name,
      Value<String?> description,
      Value<String> stepsJson,
      Value<String?> scheduleJson,
      Value<bool> isEnabled,
      Value<String?> lastRunAt,
      Value<String?> updatedAt,
      Value<int> rowid,
    });

class $$PipelinesTableFilterComposer
    extends Composer<_$AppDatabase, $PipelinesTable> {
  $$PipelinesTableFilterComposer({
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

  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scheduleJson => $composableBuilder(
    column: $table.scheduleJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastRunAt => $composableBuilder(
    column: $table.lastRunAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PipelinesTableOrderingComposer
    extends Composer<_$AppDatabase, $PipelinesTable> {
  $$PipelinesTableOrderingComposer({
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

  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scheduleJson => $composableBuilder(
    column: $table.scheduleJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastRunAt => $composableBuilder(
    column: $table.lastRunAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PipelinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PipelinesTable> {
  $$PipelinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stepsJson =>
      $composableBuilder(column: $table.stepsJson, builder: (column) => column);

  GeneratedColumn<String> get scheduleJson => $composableBuilder(
    column: $table.scheduleJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<String> get lastRunAt =>
      $composableBuilder(column: $table.lastRunAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PipelinesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PipelinesTable,
          PipelineRow,
          $$PipelinesTableFilterComposer,
          $$PipelinesTableOrderingComposer,
          $$PipelinesTableAnnotationComposer,
          $$PipelinesTableCreateCompanionBuilder,
          $$PipelinesTableUpdateCompanionBuilder,
          (
            PipelineRow,
            BaseReferences<_$AppDatabase, $PipelinesTable, PipelineRow>,
          ),
          PipelineRow,
          PrefetchHooks Function()
        > {
  $$PipelinesTableTableManager(_$AppDatabase db, $PipelinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PipelinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PipelinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PipelinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String> stepsJson = const Value.absent(),
                Value<String?> scheduleJson = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String?> lastRunAt = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PipelinesCompanion(
                id: id,
                profileId: profileId,
                name: name,
                description: description,
                stepsJson: stepsJson,
                scheduleJson: scheduleJson,
                isEnabled: isEnabled,
                lastRunAt: lastRunAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String profileId,
                required String name,
                Value<String?> description = const Value.absent(),
                required String stepsJson,
                Value<String?> scheduleJson = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String?> lastRunAt = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PipelinesCompanion.insert(
                id: id,
                profileId: profileId,
                name: name,
                description: description,
                stepsJson: stepsJson,
                scheduleJson: scheduleJson,
                isEnabled: isEnabled,
                lastRunAt: lastRunAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PipelinesTable, PipelineRow>(table),
                  BaseReferences<_$AppDatabase, $PipelinesTable, PipelineRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PipelinesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PipelinesTable,
      PipelineRow,
      $$PipelinesTableFilterComposer,
      $$PipelinesTableOrderingComposer,
      $$PipelinesTableAnnotationComposer,
      $$PipelinesTableCreateCompanionBuilder,
      $$PipelinesTableUpdateCompanionBuilder,
      (
        PipelineRow,
        BaseReferences<_$AppDatabase, $PipelinesTable, PipelineRow>,
      ),
      PipelineRow,
      PrefetchHooks Function()
    >;
typedef $$FailedFileEntriesTableCreateCompanionBuilder =
    FailedFileEntriesCompanion Function({
      required String id,
      required String runId,
      required String profileId,
      required String operation,
      required String sourcePath,
      Value<String?> destPath,
      required String reason,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$FailedFileEntriesTableUpdateCompanionBuilder =
    FailedFileEntriesCompanion Function({
      Value<String> id,
      Value<String> runId,
      Value<String> profileId,
      Value<String> operation,
      Value<String> sourcePath,
      Value<String?> destPath,
      Value<String> reason,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$FailedFileEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $FailedFileEntriesTable> {
  $$FailedFileEntriesTableFilterComposer({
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

  ColumnFilters<String> get runId => $composableBuilder(
    column: $table.runId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get destPath => $composableBuilder(
    column: $table.destPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FailedFileEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $FailedFileEntriesTable> {
  $$FailedFileEntriesTableOrderingComposer({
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

  ColumnOrderings<String> get runId => $composableBuilder(
    column: $table.runId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get destPath => $composableBuilder(
    column: $table.destPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FailedFileEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FailedFileEntriesTable> {
  $$FailedFileEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get runId =>
      $composableBuilder(column: $table.runId, builder: (column) => column);

  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get destPath =>
      $composableBuilder(column: $table.destPath, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$FailedFileEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FailedFileEntriesTable,
          FailedFileRow,
          $$FailedFileEntriesTableFilterComposer,
          $$FailedFileEntriesTableOrderingComposer,
          $$FailedFileEntriesTableAnnotationComposer,
          $$FailedFileEntriesTableCreateCompanionBuilder,
          $$FailedFileEntriesTableUpdateCompanionBuilder,
          (
            FailedFileRow,
            BaseReferences<
              _$AppDatabase,
              $FailedFileEntriesTable,
              FailedFileRow
            >,
          ),
          FailedFileRow,
          PrefetchHooks Function()
        > {
  $$FailedFileEntriesTableTableManager(
    _$AppDatabase db,
    $FailedFileEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FailedFileEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FailedFileEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FailedFileEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> runId = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> sourcePath = const Value.absent(),
                Value<String?> destPath = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FailedFileEntriesCompanion(
                id: id,
                runId: runId,
                profileId: profileId,
                operation: operation,
                sourcePath: sourcePath,
                destPath: destPath,
                reason: reason,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String runId,
                required String profileId,
                required String operation,
                required String sourcePath,
                Value<String?> destPath = const Value.absent(),
                required String reason,
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => FailedFileEntriesCompanion.insert(
                id: id,
                runId: runId,
                profileId: profileId,
                operation: operation,
                sourcePath: sourcePath,
                destPath: destPath,
                reason: reason,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FailedFileEntriesTable, FailedFileRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FailedFileEntriesTable,
                    FailedFileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FailedFileEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FailedFileEntriesTable,
      FailedFileRow,
      $$FailedFileEntriesTableFilterComposer,
      $$FailedFileEntriesTableOrderingComposer,
      $$FailedFileEntriesTableAnnotationComposer,
      $$FailedFileEntriesTableCreateCompanionBuilder,
      $$FailedFileEntriesTableUpdateCompanionBuilder,
      (
        FailedFileRow,
        BaseReferences<_$AppDatabase, $FailedFileEntriesTable, FailedFileRow>,
      ),
      FailedFileRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ProfilesTableTableManager get profiles =>
      $$ProfilesTableTableManager(_db, _db.profiles);
  $$ProfileConfigsTableTableManager get profileConfigs =>
      $$ProfileConfigsTableTableManager(_db, _db.profileConfigs);
  $$GlobalSettingsTableTableManager get globalSettings =>
      $$GlobalSettingsTableTableManager(_db, _db.globalSettings);
  $$RunHistoryEntriesTableTableManager get runHistoryEntries =>
      $$RunHistoryEntriesTableTableManager(_db, _db.runHistoryEntries);
  $$PipelinesTableTableManager get pipelines =>
      $$PipelinesTableTableManager(_db, _db.pipelines);
  $$FailedFileEntriesTableTableManager get failedFileEntries =>
      $$FailedFileEntriesTableTableManager(_db, _db.failedFileEntries);
}
