// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class LocalAccount extends Table
    with TableInfo<LocalAccount, LocalLedgerAccount> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  LocalAccount(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _slotMeta = const VerificationMeta('slot');
  late final GeneratedColumn<int> slot = GeneratedColumn<int>(
    'slot',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (slot = 1)',
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL UNIQUE',
  );
  @override
  List<GeneratedColumn> get $columns => [slot, accountId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_account';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalLedgerAccount> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('slot')) {
      context.handle(
        _slotMeta,
        slot.isAcceptableOrUnknown(data['slot']!, _slotMeta),
      );
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {slot};
  @override
  LocalLedgerAccount map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalLedgerAccount(
      slot: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}slot'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
    );
  }

  @override
  LocalAccount createAlias(String alias) {
    return LocalAccount(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class LocalLedgerAccount extends DataClass
    implements Insertable<LocalLedgerAccount> {
  final int slot;
  final String accountId;
  const LocalLedgerAccount({required this.slot, required this.accountId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['slot'] = Variable<int>(slot);
    map['account_id'] = Variable<String>(accountId);
    return map;
  }

  LocalAccountCompanion toCompanion(bool nullToAbsent) {
    return LocalAccountCompanion(
      slot: Value(slot),
      accountId: Value(accountId),
    );
  }

  factory LocalLedgerAccount.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalLedgerAccount(
      slot: serializer.fromJson<int>(json['slot']),
      accountId: serializer.fromJson<String>(json['account_id']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'slot': serializer.toJson<int>(slot),
      'account_id': serializer.toJson<String>(accountId),
    };
  }

  LocalLedgerAccount copyWith({int? slot, String? accountId}) =>
      LocalLedgerAccount(
        slot: slot ?? this.slot,
        accountId: accountId ?? this.accountId,
      );
  LocalLedgerAccount copyWithCompanion(LocalAccountCompanion data) {
    return LocalLedgerAccount(
      slot: data.slot.present ? data.slot.value : this.slot,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalLedgerAccount(')
          ..write('slot: $slot, ')
          ..write('accountId: $accountId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(slot, accountId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalLedgerAccount &&
          other.slot == this.slot &&
          other.accountId == this.accountId);
}

class LocalAccountCompanion extends UpdateCompanion<LocalLedgerAccount> {
  final Value<int> slot;
  final Value<String> accountId;
  const LocalAccountCompanion({
    this.slot = const Value.absent(),
    this.accountId = const Value.absent(),
  });
  LocalAccountCompanion.insert({
    this.slot = const Value.absent(),
    required String accountId,
  }) : accountId = Value(accountId);
  static Insertable<LocalLedgerAccount> custom({
    Expression<int>? slot,
    Expression<String>? accountId,
  }) {
    return RawValuesInsertable({
      if (slot != null) 'slot': slot,
      if (accountId != null) 'account_id': accountId,
    });
  }

  LocalAccountCompanion copyWith({Value<int>? slot, Value<String>? accountId}) {
    return LocalAccountCompanion(
      slot: slot ?? this.slot,
      accountId: accountId ?? this.accountId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (slot.present) {
      map['slot'] = Variable<int>(slot.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalAccountCompanion(')
          ..write('slot: $slot, ')
          ..write('accountId: $accountId')
          ..write(')'))
        .toString();
  }
}

class Wallets extends Table with TableInfo<Wallets, WalletRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Wallets(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES local_account(account_id)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(Wallets.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(Wallets.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (type IN (\'regular\', \'credit\'))',
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _creditLimitMinorMeta = const VerificationMeta(
    'creditLimitMinor',
  );
  late final GeneratedColumn<int> creditLimitMinor = GeneratedColumn<int>(
    'credit_limit_minor',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (credit_limit_minor >= 0)',
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _excludeFromTotalMeta = const VerificationMeta(
    'excludeFromTotal',
  );
  late final GeneratedColumn<bool> excludeFromTotal = GeneratedColumn<bool>(
    'exclude_from_total',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    name,
    type,
    currency,
    creditLimitMinor,
    icon,
    isArchived,
    excludeFromTotal,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'wallets';
  @override
  VerificationContext validateIntegrity(
    Insertable<WalletRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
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
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('credit_limit_minor')) {
      context.handle(
        _creditLimitMinorMeta,
        creditLimitMinor.isAcceptableOrUnknown(
          data['credit_limit_minor']!,
          _creditLimitMinorMeta,
        ),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    } else if (isInserting) {
      context.missing(_isArchivedMeta);
    }
    if (data.containsKey('exclude_from_total')) {
      context.handle(
        _excludeFromTotalMeta,
        excludeFromTotal.isAcceptableOrUnknown(
          data['exclude_from_total']!,
          _excludeFromTotalMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_excludeFromTotalMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WalletRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WalletRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      clientUpdatedAt: Wallets.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: Wallets.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      creditLimitMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}credit_limit_minor'],
      ),
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      excludeFromTotal: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}exclude_from_total'],
      )!,
    );
  }

  @override
  Wallets createAlias(String alias) {
    return Wallets(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  @override
  bool get dontWriteConstraints => true;
}

class WalletRow extends DataClass implements Insertable<WalletRow> {
  final String id;
  final String ownerId;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String name;
  final String type;
  final String currency;
  final int? creditLimitMinor;
  final String? icon;
  final bool isArchived;
  final bool excludeFromTotal;
  const WalletRow({
    required this.id,
    required this.ownerId,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.name,
    required this.type,
    required this.currency,
    this.creditLimitMinor,
    this.icon,
    required this.isArchived,
    required this.excludeFromTotal,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    {
      map['client_updated_at'] = Variable<int>(
        Wallets.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        Wallets.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    map['currency'] = Variable<String>(currency);
    if (!nullToAbsent || creditLimitMinor != null) {
      map['credit_limit_minor'] = Variable<int>(creditLimitMinor);
    }
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    map['is_archived'] = Variable<bool>(isArchived);
    map['exclude_from_total'] = Variable<bool>(excludeFromTotal);
    return map;
  }

  WalletsCompanion toCompanion(bool nullToAbsent) {
    return WalletsCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      name: Value(name),
      type: Value(type),
      currency: Value(currency),
      creditLimitMinor: creditLimitMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(creditLimitMinor),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      isArchived: Value(isArchived),
      excludeFromTotal: Value(excludeFromTotal),
    );
  }

  factory WalletRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WalletRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['owner_id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      currency: serializer.fromJson<String>(json['currency']),
      creditLimitMinor: serializer.fromJson<int?>(json['credit_limit_minor']),
      icon: serializer.fromJson<String?>(json['icon']),
      isArchived: serializer.fromJson<bool>(json['is_archived']),
      excludeFromTotal: serializer.fromJson<bool>(json['exclude_from_total']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'owner_id': serializer.toJson<String>(ownerId),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'currency': serializer.toJson<String>(currency),
      'credit_limit_minor': serializer.toJson<int?>(creditLimitMinor),
      'icon': serializer.toJson<String?>(icon),
      'is_archived': serializer.toJson<bool>(isArchived),
      'exclude_from_total': serializer.toJson<bool>(excludeFromTotal),
    };
  }

  WalletRow copyWith({
    String? id,
    String? ownerId,
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? name,
    String? type,
    String? currency,
    Value<int?> creditLimitMinor = const Value.absent(),
    Value<String?> icon = const Value.absent(),
    bool? isArchived,
    bool? excludeFromTotal,
  }) => WalletRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    name: name ?? this.name,
    type: type ?? this.type,
    currency: currency ?? this.currency,
    creditLimitMinor: creditLimitMinor.present
        ? creditLimitMinor.value
        : this.creditLimitMinor,
    icon: icon.present ? icon.value : this.icon,
    isArchived: isArchived ?? this.isArchived,
    excludeFromTotal: excludeFromTotal ?? this.excludeFromTotal,
  );
  WalletRow copyWithCompanion(WalletsCompanion data) {
    return WalletRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      clientUpdatedAt: data.clientUpdatedAt.present
          ? data.clientUpdatedAt.value
          : this.clientUpdatedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      currency: data.currency.present ? data.currency.value : this.currency,
      creditLimitMinor: data.creditLimitMinor.present
          ? data.creditLimitMinor.value
          : this.creditLimitMinor,
      icon: data.icon.present ? data.icon.value : this.icon,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      excludeFromTotal: data.excludeFromTotal.present
          ? data.excludeFromTotal.value
          : this.excludeFromTotal,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WalletRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('currency: $currency, ')
          ..write('creditLimitMinor: $creditLimitMinor, ')
          ..write('icon: $icon, ')
          ..write('isArchived: $isArchived, ')
          ..write('excludeFromTotal: $excludeFromTotal')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    name,
    type,
    currency,
    creditLimitMinor,
    icon,
    isArchived,
    excludeFromTotal,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WalletRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.name == this.name &&
          other.type == this.type &&
          other.currency == this.currency &&
          other.creditLimitMinor == this.creditLimitMinor &&
          other.icon == this.icon &&
          other.isArchived == this.isArchived &&
          other.excludeFromTotal == this.excludeFromTotal);
}

class WalletsCompanion extends UpdateCompanion<WalletRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> name;
  final Value<String> type;
  final Value<String> currency;
  final Value<int?> creditLimitMinor;
  final Value<String?> icon;
  final Value<bool> isArchived;
  final Value<bool> excludeFromTotal;
  final Value<int> rowid;
  const WalletsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.currency = const Value.absent(),
    this.creditLimitMinor = const Value.absent(),
    this.icon = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.excludeFromTotal = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WalletsCompanion.insert({
    required String id,
    required String ownerId,
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String name,
    required String type,
    required String currency,
    this.creditLimitMinor = const Value.absent(),
    this.icon = const Value.absent(),
    required bool isArchived,
    required bool excludeFromTotal,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       clientUpdatedAt = Value(clientUpdatedAt),
       name = Value(name),
       type = Value(type),
       currency = Value(currency),
       isArchived = Value(isArchived),
       excludeFromTotal = Value(excludeFromTotal);
  static Insertable<WalletRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? currency,
    Expression<int>? creditLimitMinor,
    Expression<String>? icon,
    Expression<bool>? isArchived,
    Expression<bool>? excludeFromTotal,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (currency != null) 'currency': currency,
      if (creditLimitMinor != null) 'credit_limit_minor': creditLimitMinor,
      if (icon != null) 'icon': icon,
      if (isArchived != null) 'is_archived': isArchived,
      if (excludeFromTotal != null) 'exclude_from_total': excludeFromTotal,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WalletsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? name,
    Value<String>? type,
    Value<String>? currency,
    Value<int?>? creditLimitMinor,
    Value<String?>? icon,
    Value<bool>? isArchived,
    Value<bool>? excludeFromTotal,
    Value<int>? rowid,
  }) {
    return WalletsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      name: name ?? this.name,
      type: type ?? this.type,
      currency: currency ?? this.currency,
      creditLimitMinor: creditLimitMinor ?? this.creditLimitMinor,
      icon: icon ?? this.icon,
      isArchived: isArchived ?? this.isArchived,
      excludeFromTotal: excludeFromTotal ?? this.excludeFromTotal,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        Wallets.$converterclientUpdatedAt.toSql(clientUpdatedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        Wallets.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (creditLimitMinor.present) {
      map['credit_limit_minor'] = Variable<int>(creditLimitMinor.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (excludeFromTotal.present) {
      map['exclude_from_total'] = Variable<bool>(excludeFromTotal.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WalletsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('currency: $currency, ')
          ..write('creditLimitMinor: $creditLimitMinor, ')
          ..write('icon: $icon, ')
          ..write('isArchived: $isArchived, ')
          ..write('excludeFromTotal: $excludeFromTotal, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class Categories extends Table with TableInfo<Categories, CategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Categories(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'REFERENCES local_account(account_id)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(Categories.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(Categories.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (type IN (\'income\', \'expense\', \'debt\'))',
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'REFERENCES categories(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _appliesToAllWalletsMeta =
      const VerificationMeta('appliesToAllWallets');
  late final GeneratedColumn<bool> appliesToAllWallets = GeneratedColumn<bool>(
    'applies_to_all_wallets',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _systemKeyMeta = const VerificationMeta(
    'systemKey',
  );
  late final GeneratedColumn<String> systemKey = GeneratedColumn<String>(
    'system_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'UNIQUE',
  );
  static const VerificationMeta _debtDirectionMeta = const VerificationMeta(
    'debtDirection',
  );
  late final GeneratedColumn<String> debtDirection = GeneratedColumn<String>(
    'debt_direction',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (debt_direction IN (\'inflow\', \'outflow\'))',
  );
  static const VerificationMeta _sharedScopeMeta = const VerificationMeta(
    'sharedScope',
  );
  late final GeneratedColumn<bool> sharedScope = GeneratedColumn<bool>(
    'shared_scope',
    aliasedName,
    true,
    generatedAs: GeneratedAs(
      const CustomExpression('CASE WHEN owner_id IS NULL THEN TRUE END'),
      false,
    ),
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'GENERATED ALWAYS AS (CASE WHEN owner_id IS NULL THEN TRUE END) VIRTUAL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    type,
    name,
    icon,
    parentId,
    appliesToAllWallets,
    systemKey,
    debtDirection,
    sharedScope,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('applies_to_all_wallets')) {
      context.handle(
        _appliesToAllWalletsMeta,
        appliesToAllWallets.isAcceptableOrUnknown(
          data['applies_to_all_wallets']!,
          _appliesToAllWalletsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_appliesToAllWalletsMeta);
    }
    if (data.containsKey('system_key')) {
      context.handle(
        _systemKeyMeta,
        systemKey.isAcceptableOrUnknown(data['system_key']!, _systemKeyMeta),
      );
    }
    if (data.containsKey('debt_direction')) {
      context.handle(
        _debtDirectionMeta,
        debtDirection.isAcceptableOrUnknown(
          data['debt_direction']!,
          _debtDirectionMeta,
        ),
      );
    }
    if (data.containsKey('shared_scope')) {
      context.handle(
        _sharedScopeMeta,
        sharedScope.isAcceptableOrUnknown(
          data['shared_scope']!,
          _sharedScopeMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {id, sharedScope},
    {id, isDeleted},
  ];
  @override
  CategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
      clientUpdatedAt: Categories.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: Categories.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      appliesToAllWallets: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}applies_to_all_wallets'],
      )!,
      systemKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}system_key'],
      ),
      debtDirection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}debt_direction'],
      ),
      sharedScope: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}shared_scope'],
      ),
    );
  }

  @override
  Categories createAlias(String alias) {
    return Categories(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  @override
  List<String> get customConstraints => const [
    'UNIQUE (id, shared_scope)',
    'UNIQUE (id, is_deleted)',
    'FOREIGN KEY (parent_id, shared_scope) REFERENCES categories(id, shared_scope) DEFERRABLE INITIALLY DEFERRED',
    'CHECK ((owner_id IS NULL AND system_key IS NOT NULL AND NOT is_deleted) OR (owner_id IS NOT NULL AND system_key IS NULL AND name IS NOT NULL))',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class CategoryRow extends DataClass implements Insertable<CategoryRow> {
  final String id;
  final String? ownerId;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String type;
  final String? name;
  final String? icon;
  final String? parentId;
  final bool appliesToAllWallets;
  final String? systemKey;
  final String? debtDirection;

  /// Private children skip the shared-parent check and still need a parent by ID.
  final bool? sharedScope;
  const CategoryRow({
    required this.id,
    this.ownerId,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.type,
    this.name,
    this.icon,
    this.parentId,
    required this.appliesToAllWallets,
    this.systemKey,
    this.debtDirection,
    this.sharedScope,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    {
      map['client_updated_at'] = Variable<int>(
        Categories.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        Categories.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['applies_to_all_wallets'] = Variable<bool>(appliesToAllWallets);
    if (!nullToAbsent || systemKey != null) {
      map['system_key'] = Variable<String>(systemKey);
    }
    if (!nullToAbsent || debtDirection != null) {
      map['debt_direction'] = Variable<String>(debtDirection);
    }
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      id: Value(id),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      type: Value(type),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      appliesToAllWallets: Value(appliesToAllWallets),
      systemKey: systemKey == null && nullToAbsent
          ? const Value.absent()
          : Value(systemKey),
      debtDirection: debtDirection == null && nullToAbsent
          ? const Value.absent()
          : Value(debtDirection),
    );
  }

  factory CategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String?>(json['owner_id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      type: serializer.fromJson<String>(json['type']),
      name: serializer.fromJson<String?>(json['name']),
      icon: serializer.fromJson<String?>(json['icon']),
      parentId: serializer.fromJson<String?>(json['parent_id']),
      appliesToAllWallets: serializer.fromJson<bool>(
        json['applies_to_all_wallets'],
      ),
      systemKey: serializer.fromJson<String?>(json['system_key']),
      debtDirection: serializer.fromJson<String?>(json['debt_direction']),
      sharedScope: serializer.fromJson<bool?>(json['shared_scope']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'owner_id': serializer.toJson<String?>(ownerId),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'type': serializer.toJson<String>(type),
      'name': serializer.toJson<String?>(name),
      'icon': serializer.toJson<String?>(icon),
      'parent_id': serializer.toJson<String?>(parentId),
      'applies_to_all_wallets': serializer.toJson<bool>(appliesToAllWallets),
      'system_key': serializer.toJson<String?>(systemKey),
      'debt_direction': serializer.toJson<String?>(debtDirection),
      'shared_scope': serializer.toJson<bool?>(sharedScope),
    };
  }

  CategoryRow copyWith({
    String? id,
    Value<String?> ownerId = const Value.absent(),
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? type,
    Value<String?> name = const Value.absent(),
    Value<String?> icon = const Value.absent(),
    Value<String?> parentId = const Value.absent(),
    bool? appliesToAllWallets,
    Value<String?> systemKey = const Value.absent(),
    Value<String?> debtDirection = const Value.absent(),
    Value<bool?> sharedScope = const Value.absent(),
  }) => CategoryRow(
    id: id ?? this.id,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    type: type ?? this.type,
    name: name.present ? name.value : this.name,
    icon: icon.present ? icon.value : this.icon,
    parentId: parentId.present ? parentId.value : this.parentId,
    appliesToAllWallets: appliesToAllWallets ?? this.appliesToAllWallets,
    systemKey: systemKey.present ? systemKey.value : this.systemKey,
    debtDirection: debtDirection.present
        ? debtDirection.value
        : this.debtDirection,
    sharedScope: sharedScope.present ? sharedScope.value : this.sharedScope,
  );
  @override
  String toString() {
    return (StringBuffer('CategoryRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('parentId: $parentId, ')
          ..write('appliesToAllWallets: $appliesToAllWallets, ')
          ..write('systemKey: $systemKey, ')
          ..write('debtDirection: $debtDirection, ')
          ..write('sharedScope: $sharedScope')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    type,
    name,
    icon,
    parentId,
    appliesToAllWallets,
    systemKey,
    debtDirection,
    sharedScope,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.type == this.type &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.parentId == this.parentId &&
          other.appliesToAllWallets == this.appliesToAllWallets &&
          other.systemKey == this.systemKey &&
          other.debtDirection == this.debtDirection &&
          other.sharedScope == this.sharedScope);
}

class CategoriesCompanion extends UpdateCompanion<CategoryRow> {
  final Value<String> id;
  final Value<String?> ownerId;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> type;
  final Value<String?> name;
  final Value<String?> icon;
  final Value<String?> parentId;
  final Value<bool> appliesToAllWallets;
  final Value<String?> systemKey;
  final Value<String?> debtDirection;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.type = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.parentId = const Value.absent(),
    this.appliesToAllWallets = const Value.absent(),
    this.systemKey = const Value.absent(),
    this.debtDirection = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    required String id,
    this.ownerId = const Value.absent(),
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String type,
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.parentId = const Value.absent(),
    required bool appliesToAllWallets,
    this.systemKey = const Value.absent(),
    this.debtDirection = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       clientUpdatedAt = Value(clientUpdatedAt),
       type = Value(type),
       appliesToAllWallets = Value(appliesToAllWallets);
  static Insertable<CategoryRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? type,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? parentId,
    Expression<bool>? appliesToAllWallets,
    Expression<String>? systemKey,
    Expression<String>? debtDirection,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (type != null) 'type': type,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (parentId != null) 'parent_id': parentId,
      if (appliesToAllWallets != null)
        'applies_to_all_wallets': appliesToAllWallets,
      if (systemKey != null) 'system_key': systemKey,
      if (debtDirection != null) 'debt_direction': debtDirection,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith({
    Value<String>? id,
    Value<String?>? ownerId,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? type,
    Value<String?>? name,
    Value<String?>? icon,
    Value<String?>? parentId,
    Value<bool>? appliesToAllWallets,
    Value<String?>? systemKey,
    Value<String?>? debtDirection,
    Value<int>? rowid,
  }) {
    return CategoriesCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      type: type ?? this.type,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      parentId: parentId ?? this.parentId,
      appliesToAllWallets: appliesToAllWallets ?? this.appliesToAllWallets,
      systemKey: systemKey ?? this.systemKey,
      debtDirection: debtDirection ?? this.debtDirection,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        Categories.$converterclientUpdatedAt.toSql(clientUpdatedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        Categories.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (appliesToAllWallets.present) {
      map['applies_to_all_wallets'] = Variable<bool>(appliesToAllWallets.value);
    }
    if (systemKey.present) {
      map['system_key'] = Variable<String>(systemKey.value);
    }
    if (debtDirection.present) {
      map['debt_direction'] = Variable<String>(debtDirection.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('parentId: $parentId, ')
          ..write('appliesToAllWallets: $appliesToAllWallets, ')
          ..write('systemKey: $systemKey, ')
          ..write('debtDirection: $debtDirection, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class UserCategorySettings extends Table
    with TableInfo<UserCategorySettings, CategorySettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  UserCategorySettings(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES local_account(account_id)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(UserCategorySettings.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(UserCategorySettings.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL REFERENCES categories(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _hiddenFromCreationMeta =
      const VerificationMeta('hiddenFromCreation');
  late final GeneratedColumn<bool> hiddenFromCreation = GeneratedColumn<bool>(
    'hidden_from_creation',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _restrictSystemWalletsMeta =
      const VerificationMeta('restrictSystemWallets');
  late final GeneratedColumn<bool> restrictSystemWallets =
      GeneratedColumn<bool>(
        'restrict_system_wallets',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    categoryId,
    hiddenFromCreation,
    restrictSystemWallets,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_category_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategorySettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('hidden_from_creation')) {
      context.handle(
        _hiddenFromCreationMeta,
        hiddenFromCreation.isAcceptableOrUnknown(
          data['hidden_from_creation']!,
          _hiddenFromCreationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hiddenFromCreationMeta);
    }
    if (data.containsKey('restrict_system_wallets')) {
      context.handle(
        _restrictSystemWalletsMeta,
        restrictSystemWallets.isAcceptableOrUnknown(
          data['restrict_system_wallets']!,
          _restrictSystemWalletsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_restrictSystemWalletsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategorySettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategorySettingRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      clientUpdatedAt: UserCategorySettings.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: UserCategorySettings.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      hiddenFromCreation: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}hidden_from_creation'],
      )!,
      restrictSystemWallets: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}restrict_system_wallets'],
      )!,
    );
  }

  @override
  UserCategorySettings createAlias(String alias) {
    return UserCategorySettings(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  @override
  bool get dontWriteConstraints => true;
}

class CategorySettingRow extends DataClass
    implements Insertable<CategorySettingRow> {
  final String id;
  final String ownerId;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String categoryId;
  final bool hiddenFromCreation;
  final bool restrictSystemWallets;
  const CategorySettingRow({
    required this.id,
    required this.ownerId,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.categoryId,
    required this.hiddenFromCreation,
    required this.restrictSystemWallets,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    {
      map['client_updated_at'] = Variable<int>(
        UserCategorySettings.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        UserCategorySettings.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['category_id'] = Variable<String>(categoryId);
    map['hidden_from_creation'] = Variable<bool>(hiddenFromCreation);
    map['restrict_system_wallets'] = Variable<bool>(restrictSystemWallets);
    return map;
  }

  UserCategorySettingsCompanion toCompanion(bool nullToAbsent) {
    return UserCategorySettingsCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      categoryId: Value(categoryId),
      hiddenFromCreation: Value(hiddenFromCreation),
      restrictSystemWallets: Value(restrictSystemWallets),
    );
  }

  factory CategorySettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategorySettingRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['owner_id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      categoryId: serializer.fromJson<String>(json['category_id']),
      hiddenFromCreation: serializer.fromJson<bool>(
        json['hidden_from_creation'],
      ),
      restrictSystemWallets: serializer.fromJson<bool>(
        json['restrict_system_wallets'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'owner_id': serializer.toJson<String>(ownerId),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'category_id': serializer.toJson<String>(categoryId),
      'hidden_from_creation': serializer.toJson<bool>(hiddenFromCreation),
      'restrict_system_wallets': serializer.toJson<bool>(restrictSystemWallets),
    };
  }

  CategorySettingRow copyWith({
    String? id,
    String? ownerId,
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? categoryId,
    bool? hiddenFromCreation,
    bool? restrictSystemWallets,
  }) => CategorySettingRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    categoryId: categoryId ?? this.categoryId,
    hiddenFromCreation: hiddenFromCreation ?? this.hiddenFromCreation,
    restrictSystemWallets: restrictSystemWallets ?? this.restrictSystemWallets,
  );
  CategorySettingRow copyWithCompanion(UserCategorySettingsCompanion data) {
    return CategorySettingRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      clientUpdatedAt: data.clientUpdatedAt.present
          ? data.clientUpdatedAt.value
          : this.clientUpdatedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      hiddenFromCreation: data.hiddenFromCreation.present
          ? data.hiddenFromCreation.value
          : this.hiddenFromCreation,
      restrictSystemWallets: data.restrictSystemWallets.present
          ? data.restrictSystemWallets.value
          : this.restrictSystemWallets,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategorySettingRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('categoryId: $categoryId, ')
          ..write('hiddenFromCreation: $hiddenFromCreation, ')
          ..write('restrictSystemWallets: $restrictSystemWallets')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    categoryId,
    hiddenFromCreation,
    restrictSystemWallets,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategorySettingRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.categoryId == this.categoryId &&
          other.hiddenFromCreation == this.hiddenFromCreation &&
          other.restrictSystemWallets == this.restrictSystemWallets);
}

class UserCategorySettingsCompanion
    extends UpdateCompanion<CategorySettingRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> categoryId;
  final Value<bool> hiddenFromCreation;
  final Value<bool> restrictSystemWallets;
  final Value<int> rowid;
  const UserCategorySettingsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.hiddenFromCreation = const Value.absent(),
    this.restrictSystemWallets = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserCategorySettingsCompanion.insert({
    required String id,
    required String ownerId,
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String categoryId,
    required bool hiddenFromCreation,
    required bool restrictSystemWallets,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       clientUpdatedAt = Value(clientUpdatedAt),
       categoryId = Value(categoryId),
       hiddenFromCreation = Value(hiddenFromCreation),
       restrictSystemWallets = Value(restrictSystemWallets);
  static Insertable<CategorySettingRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? categoryId,
    Expression<bool>? hiddenFromCreation,
    Expression<bool>? restrictSystemWallets,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (categoryId != null) 'category_id': categoryId,
      if (hiddenFromCreation != null)
        'hidden_from_creation': hiddenFromCreation,
      if (restrictSystemWallets != null)
        'restrict_system_wallets': restrictSystemWallets,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserCategorySettingsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? categoryId,
    Value<bool>? hiddenFromCreation,
    Value<bool>? restrictSystemWallets,
    Value<int>? rowid,
  }) {
    return UserCategorySettingsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      categoryId: categoryId ?? this.categoryId,
      hiddenFromCreation: hiddenFromCreation ?? this.hiddenFromCreation,
      restrictSystemWallets:
          restrictSystemWallets ?? this.restrictSystemWallets,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        UserCategorySettings.$converterclientUpdatedAt.toSql(
          clientUpdatedAt.value,
        ),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        UserCategorySettings.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (hiddenFromCreation.present) {
      map['hidden_from_creation'] = Variable<bool>(hiddenFromCreation.value);
    }
    if (restrictSystemWallets.present) {
      map['restrict_system_wallets'] = Variable<bool>(
        restrictSystemWallets.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserCategorySettingsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('categoryId: $categoryId, ')
          ..write('hiddenFromCreation: $hiddenFromCreation, ')
          ..write('restrictSystemWallets: $restrictSystemWallets, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class CategoryWallets extends Table
    with TableInfo<CategoryWallets, CategoryWalletRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  CategoryWallets(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES local_account(account_id)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(CategoryWallets.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(CategoryWallets.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL REFERENCES categories(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _walletIdMeta = const VerificationMeta(
    'walletId',
  );
  late final GeneratedColumn<String> walletId = GeneratedColumn<String>(
    'wallet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL REFERENCES wallets(id) DEFERRABLE INITIALLY DEFERRED',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    categoryId,
    walletId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category_wallets';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryWalletRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('wallet_id')) {
      context.handle(
        _walletIdMeta,
        walletId.isAcceptableOrUnknown(data['wallet_id']!, _walletIdMeta),
      );
    } else if (isInserting) {
      context.missing(_walletIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryWalletRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryWalletRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      clientUpdatedAt: CategoryWallets.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: CategoryWallets.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      walletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet_id'],
      )!,
    );
  }

  @override
  CategoryWallets createAlias(String alias) {
    return CategoryWallets(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  @override
  bool get dontWriteConstraints => true;
}

class CategoryWalletRow extends DataClass
    implements Insertable<CategoryWalletRow> {
  final String id;
  final String ownerId;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String categoryId;
  final String walletId;
  const CategoryWalletRow({
    required this.id,
    required this.ownerId,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.categoryId,
    required this.walletId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    {
      map['client_updated_at'] = Variable<int>(
        CategoryWallets.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        CategoryWallets.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['category_id'] = Variable<String>(categoryId);
    map['wallet_id'] = Variable<String>(walletId);
    return map;
  }

  CategoryWalletsCompanion toCompanion(bool nullToAbsent) {
    return CategoryWalletsCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      categoryId: Value(categoryId),
      walletId: Value(walletId),
    );
  }

  factory CategoryWalletRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryWalletRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['owner_id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      categoryId: serializer.fromJson<String>(json['category_id']),
      walletId: serializer.fromJson<String>(json['wallet_id']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'owner_id': serializer.toJson<String>(ownerId),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'category_id': serializer.toJson<String>(categoryId),
      'wallet_id': serializer.toJson<String>(walletId),
    };
  }

  CategoryWalletRow copyWith({
    String? id,
    String? ownerId,
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? categoryId,
    String? walletId,
  }) => CategoryWalletRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    categoryId: categoryId ?? this.categoryId,
    walletId: walletId ?? this.walletId,
  );
  CategoryWalletRow copyWithCompanion(CategoryWalletsCompanion data) {
    return CategoryWalletRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      clientUpdatedAt: data.clientUpdatedAt.present
          ? data.clientUpdatedAt.value
          : this.clientUpdatedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      walletId: data.walletId.present ? data.walletId.value : this.walletId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryWalletRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('categoryId: $categoryId, ')
          ..write('walletId: $walletId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    categoryId,
    walletId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryWalletRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.categoryId == this.categoryId &&
          other.walletId == this.walletId);
}

class CategoryWalletsCompanion extends UpdateCompanion<CategoryWalletRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> categoryId;
  final Value<String> walletId;
  final Value<int> rowid;
  const CategoryWalletsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.walletId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryWalletsCompanion.insert({
    required String id,
    required String ownerId,
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String categoryId,
    required String walletId,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       clientUpdatedAt = Value(clientUpdatedAt),
       categoryId = Value(categoryId),
       walletId = Value(walletId);
  static Insertable<CategoryWalletRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? categoryId,
    Expression<String>? walletId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (categoryId != null) 'category_id': categoryId,
      if (walletId != null) 'wallet_id': walletId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryWalletsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? categoryId,
    Value<String>? walletId,
    Value<int>? rowid,
  }) {
    return CategoryWalletsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      categoryId: categoryId ?? this.categoryId,
      walletId: walletId ?? this.walletId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        CategoryWallets.$converterclientUpdatedAt.toSql(clientUpdatedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        CategoryWallets.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (walletId.present) {
      map['wallet_id'] = Variable<String>(walletId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryWalletsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('categoryId: $categoryId, ')
          ..write('walletId: $walletId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class Events extends Table with TableInfo<Events, EventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Events(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES local_account(account_id)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(Events.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(Events.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _startDateMeta = const VerificationMeta(
    'startDate',
  );
  late final GeneratedColumn<String> startDate = GeneratedColumn<String>(
    'start_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _endDateMeta = const VerificationMeta(
    'endDate',
  );
  late final GeneratedColumn<String> endDate = GeneratedColumn<String>(
    'end_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    name,
    icon,
    startDate,
    endDate,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'events';
  @override
  VerificationContext validateIntegrity(
    Insertable<EventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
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
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    } else if (isInserting) {
      context.missing(_iconMeta);
    }
    if (data.containsKey('start_date')) {
      context.handle(
        _startDateMeta,
        startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta),
      );
    }
    if (data.containsKey('end_date')) {
      context.handle(
        _endDateMeta,
        endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      clientUpdatedAt: Events.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: Events.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_date'],
      ),
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_date'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  Events createAlias(String alias) {
    return Events(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  @override
  bool get dontWriteConstraints => true;
}

class EventRow extends DataClass implements Insertable<EventRow> {
  final String id;
  final String ownerId;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String name;
  final String icon;
  final String? startDate;
  final String? endDate;
  final String? note;
  const EventRow({
    required this.id,
    required this.ownerId,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.name,
    required this.icon,
    this.startDate,
    this.endDate,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    {
      map['client_updated_at'] = Variable<int>(
        Events.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        Events.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['name'] = Variable<String>(name);
    map['icon'] = Variable<String>(icon);
    if (!nullToAbsent || startDate != null) {
      map['start_date'] = Variable<String>(startDate);
    }
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<String>(endDate);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  EventsCompanion toCompanion(bool nullToAbsent) {
    return EventsCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      name: Value(name),
      icon: Value(icon),
      startDate: startDate == null && nullToAbsent
          ? const Value.absent()
          : Value(startDate),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory EventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['owner_id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String>(json['icon']),
      startDate: serializer.fromJson<String?>(json['start_date']),
      endDate: serializer.fromJson<String?>(json['end_date']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'owner_id': serializer.toJson<String>(ownerId),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String>(icon),
      'start_date': serializer.toJson<String?>(startDate),
      'end_date': serializer.toJson<String?>(endDate),
      'note': serializer.toJson<String?>(note),
    };
  }

  EventRow copyWith({
    String? id,
    String? ownerId,
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? name,
    String? icon,
    Value<String?> startDate = const Value.absent(),
    Value<String?> endDate = const Value.absent(),
    Value<String?> note = const Value.absent(),
  }) => EventRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    startDate: startDate.present ? startDate.value : this.startDate,
    endDate: endDate.present ? endDate.value : this.endDate,
    note: note.present ? note.value : this.note,
  );
  EventRow copyWithCompanion(EventsCompanion data) {
    return EventRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      clientUpdatedAt: data.clientUpdatedAt.present
          ? data.clientUpdatedAt.value
          : this.clientUpdatedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    name,
    icon,
    startDate,
    endDate,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate &&
          other.note == this.note);
}

class EventsCompanion extends UpdateCompanion<EventRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> name;
  final Value<String> icon;
  final Value<String?> startDate;
  final Value<String?> endDate;
  final Value<String?> note;
  final Value<int> rowid;
  const EventsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventsCompanion.insert({
    required String id,
    required String ownerId,
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String name,
    required String icon,
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       clientUpdatedAt = Value(clientUpdatedAt),
       name = Value(name),
       icon = Value(icon);
  static Insertable<EventRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? startDate,
    Expression<String>? endDate,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? name,
    Value<String>? icon,
    Value<String?>? startDate,
    Value<String?>? endDate,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return EventsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        Events.$converterclientUpdatedAt.toSql(clientUpdatedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        Events.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<String>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<String>(endDate.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class Participants extends Table with TableInfo<Participants, ParticipantRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Participants(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES local_account(account_id)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(Participants.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(Participants.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _avatarMeta = const VerificationMeta('avatar');
  late final GeneratedColumn<String> avatar = GeneratedColumn<String>(
    'avatar',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    name,
    avatar,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'participants';
  @override
  VerificationContext validateIntegrity(
    Insertable<ParticipantRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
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
    if (data.containsKey('avatar')) {
      context.handle(
        _avatarMeta,
        avatar.isAcceptableOrUnknown(data['avatar']!, _avatarMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ParticipantRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ParticipantRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      clientUpdatedAt: Participants.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: Participants.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      avatar: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar'],
      ),
    );
  }

  @override
  Participants createAlias(String alias) {
    return Participants(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  @override
  bool get dontWriteConstraints => true;
}

class ParticipantRow extends DataClass implements Insertable<ParticipantRow> {
  final String id;
  final String ownerId;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String name;
  final String? avatar;
  const ParticipantRow({
    required this.id,
    required this.ownerId,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.name,
    this.avatar,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    {
      map['client_updated_at'] = Variable<int>(
        Participants.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        Participants.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || avatar != null) {
      map['avatar'] = Variable<String>(avatar);
    }
    return map;
  }

  ParticipantsCompanion toCompanion(bool nullToAbsent) {
    return ParticipantsCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      name: Value(name),
      avatar: avatar == null && nullToAbsent
          ? const Value.absent()
          : Value(avatar),
    );
  }

  factory ParticipantRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ParticipantRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['owner_id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      name: serializer.fromJson<String>(json['name']),
      avatar: serializer.fromJson<String?>(json['avatar']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'owner_id': serializer.toJson<String>(ownerId),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'name': serializer.toJson<String>(name),
      'avatar': serializer.toJson<String?>(avatar),
    };
  }

  ParticipantRow copyWith({
    String? id,
    String? ownerId,
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? name,
    Value<String?> avatar = const Value.absent(),
  }) => ParticipantRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    name: name ?? this.name,
    avatar: avatar.present ? avatar.value : this.avatar,
  );
  ParticipantRow copyWithCompanion(ParticipantsCompanion data) {
    return ParticipantRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      clientUpdatedAt: data.clientUpdatedAt.present
          ? data.clientUpdatedAt.value
          : this.clientUpdatedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      name: data.name.present ? data.name.value : this.name,
      avatar: data.avatar.present ? data.avatar.value : this.avatar,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ParticipantRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('name: $name, ')
          ..write('avatar: $avatar')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    name,
    avatar,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ParticipantRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.name == this.name &&
          other.avatar == this.avatar);
}

class ParticipantsCompanion extends UpdateCompanion<ParticipantRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> name;
  final Value<String?> avatar;
  final Value<int> rowid;
  const ParticipantsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.name = const Value.absent(),
    this.avatar = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ParticipantsCompanion.insert({
    required String id,
    required String ownerId,
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String name,
    this.avatar = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       clientUpdatedAt = Value(clientUpdatedAt),
       name = Value(name);
  static Insertable<ParticipantRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? name,
    Expression<String>? avatar,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (name != null) 'name': name,
      if (avatar != null) 'avatar': avatar,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ParticipantsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? name,
    Value<String?>? avatar,
    Value<int>? rowid,
  }) {
    return ParticipantsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      name: name ?? this.name,
      avatar: avatar ?? this.avatar,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        Participants.$converterclientUpdatedAt.toSql(clientUpdatedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        Participants.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (avatar.present) {
      map['avatar'] = Variable<String>(avatar.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ParticipantsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('name: $name, ')
          ..write('avatar: $avatar, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class Transactions extends Table with TableInfo<Transactions, TransactionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Transactions(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES local_account(account_id)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(Transactions.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(Transactions.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _walletIdMeta = const VerificationMeta(
    'walletId',
  );
  late final GeneratedColumn<String> walletId = GeneratedColumn<String>(
    'wallet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL REFERENCES wallets(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL REFERENCES categories(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (amount_minor > 0)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> occurredAt =
      GeneratedColumn<int>(
        'occurred_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(Transactions.$converteroccurredAt);
  static const VerificationMeta _localDateMeta = const VerificationMeta(
    'localDate',
  );
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
    'local_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _generatedNoteMeta = const VerificationMeta(
    'generatedNote',
  );
  late final GeneratedColumn<String> generatedNote = GeneratedColumn<String>(
    'generated_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _includeInReportsMeta = const VerificationMeta(
    'includeInReports',
  );
  late final GeneratedColumn<bool> includeInReports = GeneratedColumn<bool>(
    'include_in_reports',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _reportFlagOverriddenMeta =
      const VerificationMeta('reportFlagOverridden');
  late final GeneratedColumn<bool> reportFlagOverridden = GeneratedColumn<bool>(
    'report_flag_overridden',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'REFERENCES events(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _participantIdMeta = const VerificationMeta(
    'participantId',
  );
  late final GeneratedColumn<String> participantId = GeneratedColumn<String>(
    'participant_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'REFERENCES participants(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _transferDestinationIdMeta =
      const VerificationMeta('transferDestinationId');
  late final GeneratedColumn<String> transferDestinationId =
      GeneratedColumn<String>(
        'transfer_destination_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        $customConstraints:
            'UNIQUE REFERENCES transactions(id) DEFERRABLE INITIALLY DEFERRED',
      );
  static const VerificationMeta _transferFeeIdMeta = const VerificationMeta(
    'transferFeeId',
  );
  late final GeneratedColumn<String> transferFeeId = GeneratedColumn<String>(
    'transfer_fee_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'UNIQUE REFERENCES transactions(id) DEFERRABLE INITIALLY DEFERRED',
  );
  static const VerificationMeta _transferRateMeta = const VerificationMeta(
    'transferRate',
  );
  late final GeneratedColumn<String> transferRate = GeneratedColumn<String>(
    'transfer_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _lastEditedByMeta = const VerificationMeta(
    'lastEditedBy',
  );
  late final GeneratedColumn<String> lastEditedBy = GeneratedColumn<String>(
    'last_edited_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _requiredCategoryIsDeletedMeta =
      const VerificationMeta('requiredCategoryIsDeleted');
  late final GeneratedColumn<bool>
  requiredCategoryIsDeleted = GeneratedColumn<bool>(
    'required_category_is_deleted',
    aliasedName,
    true,
    generatedAs: GeneratedAs(
      const CustomExpression('CASE WHEN NOT is_deleted THEN FALSE END'),
      false,
    ),
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints:
        'GENERATED ALWAYS AS (CASE WHEN NOT is_deleted THEN FALSE END) VIRTUAL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    walletId,
    categoryId,
    amountMinor,
    occurredAt,
    localDate,
    note,
    generatedNote,
    includeInReports,
    reportFlagOverridden,
    eventId,
    participantId,
    transferDestinationId,
    transferFeeId,
    transferRate,
    createdBy,
    lastEditedBy,
    requiredCategoryIsDeleted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransactionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('wallet_id')) {
      context.handle(
        _walletIdMeta,
        walletId.isAcceptableOrUnknown(data['wallet_id']!, _walletIdMeta),
      );
    } else if (isInserting) {
      context.missing(_walletIdMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('local_date')) {
      context.handle(
        _localDateMeta,
        localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta),
      );
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('generated_note')) {
      context.handle(
        _generatedNoteMeta,
        generatedNote.isAcceptableOrUnknown(
          data['generated_note']!,
          _generatedNoteMeta,
        ),
      );
    }
    if (data.containsKey('include_in_reports')) {
      context.handle(
        _includeInReportsMeta,
        includeInReports.isAcceptableOrUnknown(
          data['include_in_reports']!,
          _includeInReportsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_includeInReportsMeta);
    }
    if (data.containsKey('report_flag_overridden')) {
      context.handle(
        _reportFlagOverriddenMeta,
        reportFlagOverridden.isAcceptableOrUnknown(
          data['report_flag_overridden']!,
          _reportFlagOverriddenMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_reportFlagOverriddenMeta);
    }
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    }
    if (data.containsKey('participant_id')) {
      context.handle(
        _participantIdMeta,
        participantId.isAcceptableOrUnknown(
          data['participant_id']!,
          _participantIdMeta,
        ),
      );
    }
    if (data.containsKey('transfer_destination_id')) {
      context.handle(
        _transferDestinationIdMeta,
        transferDestinationId.isAcceptableOrUnknown(
          data['transfer_destination_id']!,
          _transferDestinationIdMeta,
        ),
      );
    }
    if (data.containsKey('transfer_fee_id')) {
      context.handle(
        _transferFeeIdMeta,
        transferFeeId.isAcceptableOrUnknown(
          data['transfer_fee_id']!,
          _transferFeeIdMeta,
        ),
      );
    }
    if (data.containsKey('transfer_rate')) {
      context.handle(
        _transferRateMeta,
        transferRate.isAcceptableOrUnknown(
          data['transfer_rate']!,
          _transferRateMeta,
        ),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    }
    if (data.containsKey('last_edited_by')) {
      context.handle(
        _lastEditedByMeta,
        lastEditedBy.isAcceptableOrUnknown(
          data['last_edited_by']!,
          _lastEditedByMeta,
        ),
      );
    }
    if (data.containsKey('required_category_is_deleted')) {
      context.handle(
        _requiredCategoryIsDeletedMeta,
        requiredCategoryIsDeleted.isAcceptableOrUnknown(
          data['required_category_is_deleted']!,
          _requiredCategoryIsDeletedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TransactionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      clientUpdatedAt: Transactions.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: Transactions.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      walletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet_id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      occurredAt: Transactions.$converteroccurredAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}occurred_at'],
        )!,
      ),
      localDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_date'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      generatedNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}generated_note'],
      ),
      includeInReports: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}include_in_reports'],
      )!,
      reportFlagOverridden: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}report_flag_overridden'],
      )!,
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      ),
      participantId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}participant_id'],
      ),
      transferDestinationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transfer_destination_id'],
      ),
      transferFeeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transfer_fee_id'],
      ),
      transferRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transfer_rate'],
      ),
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      ),
      lastEditedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_edited_by'],
      ),
      requiredCategoryIsDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}required_category_is_deleted'],
      ),
    );
  }

  @override
  Transactions createAlias(String alias) {
    return Transactions(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  static TypeConverter<DateTime, int> $converteroccurredAt =
      const UtcMicroseconds();
  @override
  List<String> get customConstraints => const [
    'FOREIGN KEY (category_id, required_category_is_deleted) REFERENCES categories(id, is_deleted) DEFERRABLE INITIALLY DEFERRED',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class TransactionRow extends DataClass implements Insertable<TransactionRow> {
  final String id;
  final String ownerId;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String walletId;
  final String categoryId;
  final int amountMinor;
  final DateTime occurredAt;
  final String localDate;
  final String? note;
  final String? generatedNote;
  final bool includeInReports;
  final bool reportFlagOverridden;
  final String? eventId;
  final String? participantId;
  final String? transferDestinationId;
  final String? transferFeeId;
  final String? transferRate;
  final String? createdBy;
  final String? lastEditedBy;

  /// Deleted transactions keep the ordinary category reference for history.
  final bool? requiredCategoryIsDeleted;
  const TransactionRow({
    required this.id,
    required this.ownerId,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.walletId,
    required this.categoryId,
    required this.amountMinor,
    required this.occurredAt,
    required this.localDate,
    this.note,
    this.generatedNote,
    required this.includeInReports,
    required this.reportFlagOverridden,
    this.eventId,
    this.participantId,
    this.transferDestinationId,
    this.transferFeeId,
    this.transferRate,
    this.createdBy,
    this.lastEditedBy,
    this.requiredCategoryIsDeleted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    {
      map['client_updated_at'] = Variable<int>(
        Transactions.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        Transactions.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['wallet_id'] = Variable<String>(walletId);
    map['category_id'] = Variable<String>(categoryId);
    map['amount_minor'] = Variable<int>(amountMinor);
    {
      map['occurred_at'] = Variable<int>(
        Transactions.$converteroccurredAt.toSql(occurredAt),
      );
    }
    map['local_date'] = Variable<String>(localDate);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || generatedNote != null) {
      map['generated_note'] = Variable<String>(generatedNote);
    }
    map['include_in_reports'] = Variable<bool>(includeInReports);
    map['report_flag_overridden'] = Variable<bool>(reportFlagOverridden);
    if (!nullToAbsent || eventId != null) {
      map['event_id'] = Variable<String>(eventId);
    }
    if (!nullToAbsent || participantId != null) {
      map['participant_id'] = Variable<String>(participantId);
    }
    if (!nullToAbsent || transferDestinationId != null) {
      map['transfer_destination_id'] = Variable<String>(transferDestinationId);
    }
    if (!nullToAbsent || transferFeeId != null) {
      map['transfer_fee_id'] = Variable<String>(transferFeeId);
    }
    if (!nullToAbsent || transferRate != null) {
      map['transfer_rate'] = Variable<String>(transferRate);
    }
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    if (!nullToAbsent || lastEditedBy != null) {
      map['last_edited_by'] = Variable<String>(lastEditedBy);
    }
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      walletId: Value(walletId),
      categoryId: Value(categoryId),
      amountMinor: Value(amountMinor),
      occurredAt: Value(occurredAt),
      localDate: Value(localDate),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      generatedNote: generatedNote == null && nullToAbsent
          ? const Value.absent()
          : Value(generatedNote),
      includeInReports: Value(includeInReports),
      reportFlagOverridden: Value(reportFlagOverridden),
      eventId: eventId == null && nullToAbsent
          ? const Value.absent()
          : Value(eventId),
      participantId: participantId == null && nullToAbsent
          ? const Value.absent()
          : Value(participantId),
      transferDestinationId: transferDestinationId == null && nullToAbsent
          ? const Value.absent()
          : Value(transferDestinationId),
      transferFeeId: transferFeeId == null && nullToAbsent
          ? const Value.absent()
          : Value(transferFeeId),
      transferRate: transferRate == null && nullToAbsent
          ? const Value.absent()
          : Value(transferRate),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      lastEditedBy: lastEditedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(lastEditedBy),
    );
  }

  factory TransactionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['owner_id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      walletId: serializer.fromJson<String>(json['wallet_id']),
      categoryId: serializer.fromJson<String>(json['category_id']),
      amountMinor: serializer.fromJson<int>(json['amount_minor']),
      occurredAt: serializer.fromJson<DateTime>(json['occurred_at']),
      localDate: serializer.fromJson<String>(json['local_date']),
      note: serializer.fromJson<String?>(json['note']),
      generatedNote: serializer.fromJson<String?>(json['generated_note']),
      includeInReports: serializer.fromJson<bool>(json['include_in_reports']),
      reportFlagOverridden: serializer.fromJson<bool>(
        json['report_flag_overridden'],
      ),
      eventId: serializer.fromJson<String?>(json['event_id']),
      participantId: serializer.fromJson<String?>(json['participant_id']),
      transferDestinationId: serializer.fromJson<String?>(
        json['transfer_destination_id'],
      ),
      transferFeeId: serializer.fromJson<String?>(json['transfer_fee_id']),
      transferRate: serializer.fromJson<String?>(json['transfer_rate']),
      createdBy: serializer.fromJson<String?>(json['created_by']),
      lastEditedBy: serializer.fromJson<String?>(json['last_edited_by']),
      requiredCategoryIsDeleted: serializer.fromJson<bool?>(
        json['required_category_is_deleted'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'owner_id': serializer.toJson<String>(ownerId),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'wallet_id': serializer.toJson<String>(walletId),
      'category_id': serializer.toJson<String>(categoryId),
      'amount_minor': serializer.toJson<int>(amountMinor),
      'occurred_at': serializer.toJson<DateTime>(occurredAt),
      'local_date': serializer.toJson<String>(localDate),
      'note': serializer.toJson<String?>(note),
      'generated_note': serializer.toJson<String?>(generatedNote),
      'include_in_reports': serializer.toJson<bool>(includeInReports),
      'report_flag_overridden': serializer.toJson<bool>(reportFlagOverridden),
      'event_id': serializer.toJson<String?>(eventId),
      'participant_id': serializer.toJson<String?>(participantId),
      'transfer_destination_id': serializer.toJson<String?>(
        transferDestinationId,
      ),
      'transfer_fee_id': serializer.toJson<String?>(transferFeeId),
      'transfer_rate': serializer.toJson<String?>(transferRate),
      'created_by': serializer.toJson<String?>(createdBy),
      'last_edited_by': serializer.toJson<String?>(lastEditedBy),
      'required_category_is_deleted': serializer.toJson<bool?>(
        requiredCategoryIsDeleted,
      ),
    };
  }

  TransactionRow copyWith({
    String? id,
    String? ownerId,
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? walletId,
    String? categoryId,
    int? amountMinor,
    DateTime? occurredAt,
    String? localDate,
    Value<String?> note = const Value.absent(),
    Value<String?> generatedNote = const Value.absent(),
    bool? includeInReports,
    bool? reportFlagOverridden,
    Value<String?> eventId = const Value.absent(),
    Value<String?> participantId = const Value.absent(),
    Value<String?> transferDestinationId = const Value.absent(),
    Value<String?> transferFeeId = const Value.absent(),
    Value<String?> transferRate = const Value.absent(),
    Value<String?> createdBy = const Value.absent(),
    Value<String?> lastEditedBy = const Value.absent(),
    Value<bool?> requiredCategoryIsDeleted = const Value.absent(),
  }) => TransactionRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    walletId: walletId ?? this.walletId,
    categoryId: categoryId ?? this.categoryId,
    amountMinor: amountMinor ?? this.amountMinor,
    occurredAt: occurredAt ?? this.occurredAt,
    localDate: localDate ?? this.localDate,
    note: note.present ? note.value : this.note,
    generatedNote: generatedNote.present
        ? generatedNote.value
        : this.generatedNote,
    includeInReports: includeInReports ?? this.includeInReports,
    reportFlagOverridden: reportFlagOverridden ?? this.reportFlagOverridden,
    eventId: eventId.present ? eventId.value : this.eventId,
    participantId: participantId.present
        ? participantId.value
        : this.participantId,
    transferDestinationId: transferDestinationId.present
        ? transferDestinationId.value
        : this.transferDestinationId,
    transferFeeId: transferFeeId.present
        ? transferFeeId.value
        : this.transferFeeId,
    transferRate: transferRate.present ? transferRate.value : this.transferRate,
    createdBy: createdBy.present ? createdBy.value : this.createdBy,
    lastEditedBy: lastEditedBy.present ? lastEditedBy.value : this.lastEditedBy,
    requiredCategoryIsDeleted: requiredCategoryIsDeleted.present
        ? requiredCategoryIsDeleted.value
        : this.requiredCategoryIsDeleted,
  );
  @override
  String toString() {
    return (StringBuffer('TransactionRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('walletId: $walletId, ')
          ..write('categoryId: $categoryId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('localDate: $localDate, ')
          ..write('note: $note, ')
          ..write('generatedNote: $generatedNote, ')
          ..write('includeInReports: $includeInReports, ')
          ..write('reportFlagOverridden: $reportFlagOverridden, ')
          ..write('eventId: $eventId, ')
          ..write('participantId: $participantId, ')
          ..write('transferDestinationId: $transferDestinationId, ')
          ..write('transferFeeId: $transferFeeId, ')
          ..write('transferRate: $transferRate, ')
          ..write('createdBy: $createdBy, ')
          ..write('lastEditedBy: $lastEditedBy, ')
          ..write('requiredCategoryIsDeleted: $requiredCategoryIsDeleted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    ownerId,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    walletId,
    categoryId,
    amountMinor,
    occurredAt,
    localDate,
    note,
    generatedNote,
    includeInReports,
    reportFlagOverridden,
    eventId,
    participantId,
    transferDestinationId,
    transferFeeId,
    transferRate,
    createdBy,
    lastEditedBy,
    requiredCategoryIsDeleted,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.walletId == this.walletId &&
          other.categoryId == this.categoryId &&
          other.amountMinor == this.amountMinor &&
          other.occurredAt == this.occurredAt &&
          other.localDate == this.localDate &&
          other.note == this.note &&
          other.generatedNote == this.generatedNote &&
          other.includeInReports == this.includeInReports &&
          other.reportFlagOverridden == this.reportFlagOverridden &&
          other.eventId == this.eventId &&
          other.participantId == this.participantId &&
          other.transferDestinationId == this.transferDestinationId &&
          other.transferFeeId == this.transferFeeId &&
          other.transferRate == this.transferRate &&
          other.createdBy == this.createdBy &&
          other.lastEditedBy == this.lastEditedBy &&
          other.requiredCategoryIsDeleted == this.requiredCategoryIsDeleted);
}

class TransactionsCompanion extends UpdateCompanion<TransactionRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> walletId;
  final Value<String> categoryId;
  final Value<int> amountMinor;
  final Value<DateTime> occurredAt;
  final Value<String> localDate;
  final Value<String?> note;
  final Value<String?> generatedNote;
  final Value<bool> includeInReports;
  final Value<bool> reportFlagOverridden;
  final Value<String?> eventId;
  final Value<String?> participantId;
  final Value<String?> transferDestinationId;
  final Value<String?> transferFeeId;
  final Value<String?> transferRate;
  final Value<String?> createdBy;
  final Value<String?> lastEditedBy;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.walletId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.localDate = const Value.absent(),
    this.note = const Value.absent(),
    this.generatedNote = const Value.absent(),
    this.includeInReports = const Value.absent(),
    this.reportFlagOverridden = const Value.absent(),
    this.eventId = const Value.absent(),
    this.participantId = const Value.absent(),
    this.transferDestinationId = const Value.absent(),
    this.transferFeeId = const Value.absent(),
    this.transferRate = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.lastEditedBy = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    required String id,
    required String ownerId,
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String walletId,
    required String categoryId,
    required int amountMinor,
    required DateTime occurredAt,
    required String localDate,
    this.note = const Value.absent(),
    this.generatedNote = const Value.absent(),
    required bool includeInReports,
    required bool reportFlagOverridden,
    this.eventId = const Value.absent(),
    this.participantId = const Value.absent(),
    this.transferDestinationId = const Value.absent(),
    this.transferFeeId = const Value.absent(),
    this.transferRate = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.lastEditedBy = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       clientUpdatedAt = Value(clientUpdatedAt),
       walletId = Value(walletId),
       categoryId = Value(categoryId),
       amountMinor = Value(amountMinor),
       occurredAt = Value(occurredAt),
       localDate = Value(localDate),
       includeInReports = Value(includeInReports),
       reportFlagOverridden = Value(reportFlagOverridden);
  static Insertable<TransactionRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? walletId,
    Expression<String>? categoryId,
    Expression<int>? amountMinor,
    Expression<int>? occurredAt,
    Expression<String>? localDate,
    Expression<String>? note,
    Expression<String>? generatedNote,
    Expression<bool>? includeInReports,
    Expression<bool>? reportFlagOverridden,
    Expression<String>? eventId,
    Expression<String>? participantId,
    Expression<String>? transferDestinationId,
    Expression<String>? transferFeeId,
    Expression<String>? transferRate,
    Expression<String>? createdBy,
    Expression<String>? lastEditedBy,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (walletId != null) 'wallet_id': walletId,
      if (categoryId != null) 'category_id': categoryId,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (localDate != null) 'local_date': localDate,
      if (note != null) 'note': note,
      if (generatedNote != null) 'generated_note': generatedNote,
      if (includeInReports != null) 'include_in_reports': includeInReports,
      if (reportFlagOverridden != null)
        'report_flag_overridden': reportFlagOverridden,
      if (eventId != null) 'event_id': eventId,
      if (participantId != null) 'participant_id': participantId,
      if (transferDestinationId != null)
        'transfer_destination_id': transferDestinationId,
      if (transferFeeId != null) 'transfer_fee_id': transferFeeId,
      if (transferRate != null) 'transfer_rate': transferRate,
      if (createdBy != null) 'created_by': createdBy,
      if (lastEditedBy != null) 'last_edited_by': lastEditedBy,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? walletId,
    Value<String>? categoryId,
    Value<int>? amountMinor,
    Value<DateTime>? occurredAt,
    Value<String>? localDate,
    Value<String?>? note,
    Value<String?>? generatedNote,
    Value<bool>? includeInReports,
    Value<bool>? reportFlagOverridden,
    Value<String?>? eventId,
    Value<String?>? participantId,
    Value<String?>? transferDestinationId,
    Value<String?>? transferFeeId,
    Value<String?>? transferRate,
    Value<String?>? createdBy,
    Value<String?>? lastEditedBy,
    Value<int>? rowid,
  }) {
    return TransactionsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      walletId: walletId ?? this.walletId,
      categoryId: categoryId ?? this.categoryId,
      amountMinor: amountMinor ?? this.amountMinor,
      occurredAt: occurredAt ?? this.occurredAt,
      localDate: localDate ?? this.localDate,
      note: note ?? this.note,
      generatedNote: generatedNote ?? this.generatedNote,
      includeInReports: includeInReports ?? this.includeInReports,
      reportFlagOverridden: reportFlagOverridden ?? this.reportFlagOverridden,
      eventId: eventId ?? this.eventId,
      participantId: participantId ?? this.participantId,
      transferDestinationId:
          transferDestinationId ?? this.transferDestinationId,
      transferFeeId: transferFeeId ?? this.transferFeeId,
      transferRate: transferRate ?? this.transferRate,
      createdBy: createdBy ?? this.createdBy,
      lastEditedBy: lastEditedBy ?? this.lastEditedBy,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        Transactions.$converterclientUpdatedAt.toSql(clientUpdatedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        Transactions.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (walletId.present) {
      map['wallet_id'] = Variable<String>(walletId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(
        Transactions.$converteroccurredAt.toSql(occurredAt.value),
      );
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (generatedNote.present) {
      map['generated_note'] = Variable<String>(generatedNote.value);
    }
    if (includeInReports.present) {
      map['include_in_reports'] = Variable<bool>(includeInReports.value);
    }
    if (reportFlagOverridden.present) {
      map['report_flag_overridden'] = Variable<bool>(
        reportFlagOverridden.value,
      );
    }
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (participantId.present) {
      map['participant_id'] = Variable<String>(participantId.value);
    }
    if (transferDestinationId.present) {
      map['transfer_destination_id'] = Variable<String>(
        transferDestinationId.value,
      );
    }
    if (transferFeeId.present) {
      map['transfer_fee_id'] = Variable<String>(transferFeeId.value);
    }
    if (transferRate.present) {
      map['transfer_rate'] = Variable<String>(transferRate.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (lastEditedBy.present) {
      map['last_edited_by'] = Variable<String>(lastEditedBy.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('walletId: $walletId, ')
          ..write('categoryId: $categoryId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('localDate: $localDate, ')
          ..write('note: $note, ')
          ..write('generatedNote: $generatedNote, ')
          ..write('includeInReports: $includeInReports, ')
          ..write('reportFlagOverridden: $reportFlagOverridden, ')
          ..write('eventId: $eventId, ')
          ..write('participantId: $participantId, ')
          ..write('transferDestinationId: $transferDestinationId, ')
          ..write('transferFeeId: $transferFeeId, ')
          ..write('transferRate: $transferRate, ')
          ..write('createdBy: $createdBy, ')
          ..write('lastEditedBy: $lastEditedBy, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class AccountPreferences extends Table
    with TableInfo<AccountPreferences, AccountPreferencesRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  AccountPreferences(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY REFERENCES local_account(account_id) CHECK (length(CAST(id AS BLOB)) = 36 AND id GLOB \'????????-????-7???-[89ab]???-????????????\' AND length("replace"(id, \'-\', \'\')) = 32 AND "replace"(id, \'-\', \'\') NOT GLOB \'*[^0-9a-f]*\')',
  );
  late final GeneratedColumnWithTypeConverter<DateTime, int> clientUpdatedAt =
      GeneratedColumn<int>(
        'client_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
        $customConstraints: 'NOT NULL',
      ).withConverter<DateTime>(AccountPreferences.$converterclientUpdatedAt);
  late final GeneratedColumnWithTypeConverter<DateTime?, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(AccountPreferences.$converterupdatedAtn);
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  static const VerificationMeta _baseCurrencyMeta = const VerificationMeta(
    'baseCurrency',
  );
  late final GeneratedColumn<String> baseCurrency = GeneratedColumn<String>(
    'base_currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _weekStartsOnMeta = const VerificationMeta(
    'weekStartsOn',
  );
  late final GeneratedColumn<int> weekStartsOn = GeneratedColumn<int>(
    'week_starts_on',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (week_starts_on BETWEEN 0 AND 6)',
  );
  static const VerificationMeta _languageMeta = const VerificationMeta(
    'language',
  );
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
    'language',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (language IN (\'en\', \'vi\'))',
  );
  static const VerificationMeta _categoryOrderJsonMeta = const VerificationMeta(
    'categoryOrderJson',
  );
  late final GeneratedColumn<String> categoryOrderJson =
      GeneratedColumn<String>(
        'category_order_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        $customConstraints: '',
      );
  static const VerificationMeta _categoryArrangementJsonMeta =
      const VerificationMeta('categoryArrangementJson');
  late final GeneratedColumn<String> categoryArrangementJson =
      GeneratedColumn<String>(
        'category_arrangement_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        $customConstraints: '',
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    baseCurrency,
    weekStartsOn,
    language,
    categoryOrderJson,
    categoryArrangementJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'account_preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<AccountPreferencesRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('base_currency')) {
      context.handle(
        _baseCurrencyMeta,
        baseCurrency.isAcceptableOrUnknown(
          data['base_currency']!,
          _baseCurrencyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_baseCurrencyMeta);
    }
    if (data.containsKey('week_starts_on')) {
      context.handle(
        _weekStartsOnMeta,
        weekStartsOn.isAcceptableOrUnknown(
          data['week_starts_on']!,
          _weekStartsOnMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weekStartsOnMeta);
    }
    if (data.containsKey('language')) {
      context.handle(
        _languageMeta,
        language.isAcceptableOrUnknown(data['language']!, _languageMeta),
      );
    } else if (isInserting) {
      context.missing(_languageMeta);
    }
    if (data.containsKey('category_order_json')) {
      context.handle(
        _categoryOrderJsonMeta,
        categoryOrderJson.isAcceptableOrUnknown(
          data['category_order_json']!,
          _categoryOrderJsonMeta,
        ),
      );
    }
    if (data.containsKey('category_arrangement_json')) {
      context.handle(
        _categoryArrangementJsonMeta,
        categoryArrangementJson.isAcceptableOrUnknown(
          data['category_arrangement_json']!,
          _categoryArrangementJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AccountPreferencesRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountPreferencesRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      clientUpdatedAt: AccountPreferences.$converterclientUpdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}client_updated_at'],
        )!,
      ),
      updatedAt: AccountPreferences.$converterupdatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        ),
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      baseCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_currency'],
      )!,
      weekStartsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}week_starts_on'],
      )!,
      language: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}language'],
      )!,
      categoryOrderJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_order_json'],
      ),
      categoryArrangementJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_arrangement_json'],
      ),
    );
  }

  @override
  AccountPreferences createAlias(String alias) {
    return AccountPreferences(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterclientUpdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $converterupdatedAtn =
      NullAwareTypeConverter.wrap($converterupdatedAt);
  @override
  bool get dontWriteConstraints => true;
}

class AccountPreferencesRow extends DataClass
    implements Insertable<AccountPreferencesRow> {
  final String id;
  final DateTime clientUpdatedAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final String baseCurrency;
  final int weekStartsOn;
  final String language;
  final String? categoryOrderJson;
  final String? categoryArrangementJson;
  const AccountPreferencesRow({
    required this.id,
    required this.clientUpdatedAt,
    this.updatedAt,
    required this.isDeleted,
    required this.baseCurrency,
    required this.weekStartsOn,
    required this.language,
    this.categoryOrderJson,
    this.categoryArrangementJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['client_updated_at'] = Variable<int>(
        AccountPreferences.$converterclientUpdatedAt.toSql(clientUpdatedAt),
      );
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(
        AccountPreferences.$converterupdatedAtn.toSql(updatedAt),
      );
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['base_currency'] = Variable<String>(baseCurrency);
    map['week_starts_on'] = Variable<int>(weekStartsOn);
    map['language'] = Variable<String>(language);
    if (!nullToAbsent || categoryOrderJson != null) {
      map['category_order_json'] = Variable<String>(categoryOrderJson);
    }
    if (!nullToAbsent || categoryArrangementJson != null) {
      map['category_arrangement_json'] = Variable<String>(
        categoryArrangementJson,
      );
    }
    return map;
  }

  AccountPreferencesCompanion toCompanion(bool nullToAbsent) {
    return AccountPreferencesCompanion(
      id: Value(id),
      clientUpdatedAt: Value(clientUpdatedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      isDeleted: Value(isDeleted),
      baseCurrency: Value(baseCurrency),
      weekStartsOn: Value(weekStartsOn),
      language: Value(language),
      categoryOrderJson: categoryOrderJson == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryOrderJson),
      categoryArrangementJson: categoryArrangementJson == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryArrangementJson),
    );
  }

  factory AccountPreferencesRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountPreferencesRow(
      id: serializer.fromJson<String>(json['id']),
      clientUpdatedAt: serializer.fromJson<DateTime>(json['client_updated_at']),
      updatedAt: serializer.fromJson<DateTime?>(json['updated_at']),
      isDeleted: serializer.fromJson<bool>(json['is_deleted']),
      baseCurrency: serializer.fromJson<String>(json['base_currency']),
      weekStartsOn: serializer.fromJson<int>(json['week_starts_on']),
      language: serializer.fromJson<String>(json['language']),
      categoryOrderJson: serializer.fromJson<String?>(
        json['category_order_json'],
      ),
      categoryArrangementJson: serializer.fromJson<String?>(
        json['category_arrangement_json'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'client_updated_at': serializer.toJson<DateTime>(clientUpdatedAt),
      'updated_at': serializer.toJson<DateTime?>(updatedAt),
      'is_deleted': serializer.toJson<bool>(isDeleted),
      'base_currency': serializer.toJson<String>(baseCurrency),
      'week_starts_on': serializer.toJson<int>(weekStartsOn),
      'language': serializer.toJson<String>(language),
      'category_order_json': serializer.toJson<String?>(categoryOrderJson),
      'category_arrangement_json': serializer.toJson<String?>(
        categoryArrangementJson,
      ),
    };
  }

  AccountPreferencesRow copyWith({
    String? id,
    DateTime? clientUpdatedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    bool? isDeleted,
    String? baseCurrency,
    int? weekStartsOn,
    String? language,
    Value<String?> categoryOrderJson = const Value.absent(),
    Value<String?> categoryArrangementJson = const Value.absent(),
  }) => AccountPreferencesRow(
    id: id ?? this.id,
    clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    baseCurrency: baseCurrency ?? this.baseCurrency,
    weekStartsOn: weekStartsOn ?? this.weekStartsOn,
    language: language ?? this.language,
    categoryOrderJson: categoryOrderJson.present
        ? categoryOrderJson.value
        : this.categoryOrderJson,
    categoryArrangementJson: categoryArrangementJson.present
        ? categoryArrangementJson.value
        : this.categoryArrangementJson,
  );
  AccountPreferencesRow copyWithCompanion(AccountPreferencesCompanion data) {
    return AccountPreferencesRow(
      id: data.id.present ? data.id.value : this.id,
      clientUpdatedAt: data.clientUpdatedAt.present
          ? data.clientUpdatedAt.value
          : this.clientUpdatedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      baseCurrency: data.baseCurrency.present
          ? data.baseCurrency.value
          : this.baseCurrency,
      weekStartsOn: data.weekStartsOn.present
          ? data.weekStartsOn.value
          : this.weekStartsOn,
      language: data.language.present ? data.language.value : this.language,
      categoryOrderJson: data.categoryOrderJson.present
          ? data.categoryOrderJson.value
          : this.categoryOrderJson,
      categoryArrangementJson: data.categoryArrangementJson.present
          ? data.categoryArrangementJson.value
          : this.categoryArrangementJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountPreferencesRow(')
          ..write('id: $id, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('weekStartsOn: $weekStartsOn, ')
          ..write('language: $language, ')
          ..write('categoryOrderJson: $categoryOrderJson, ')
          ..write('categoryArrangementJson: $categoryArrangementJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    clientUpdatedAt,
    updatedAt,
    isDeleted,
    baseCurrency,
    weekStartsOn,
    language,
    categoryOrderJson,
    categoryArrangementJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountPreferencesRow &&
          other.id == this.id &&
          other.clientUpdatedAt == this.clientUpdatedAt &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.baseCurrency == this.baseCurrency &&
          other.weekStartsOn == this.weekStartsOn &&
          other.language == this.language &&
          other.categoryOrderJson == this.categoryOrderJson &&
          other.categoryArrangementJson == this.categoryArrangementJson);
}

class AccountPreferencesCompanion
    extends UpdateCompanion<AccountPreferencesRow> {
  final Value<String> id;
  final Value<DateTime> clientUpdatedAt;
  final Value<DateTime?> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> baseCurrency;
  final Value<int> weekStartsOn;
  final Value<String> language;
  final Value<String?> categoryOrderJson;
  final Value<String?> categoryArrangementJson;
  final Value<int> rowid;
  const AccountPreferencesCompanion({
    this.id = const Value.absent(),
    this.clientUpdatedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.baseCurrency = const Value.absent(),
    this.weekStartsOn = const Value.absent(),
    this.language = const Value.absent(),
    this.categoryOrderJson = const Value.absent(),
    this.categoryArrangementJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountPreferencesCompanion.insert({
    required String id,
    required DateTime clientUpdatedAt,
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String baseCurrency,
    required int weekStartsOn,
    required String language,
    this.categoryOrderJson = const Value.absent(),
    this.categoryArrangementJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       clientUpdatedAt = Value(clientUpdatedAt),
       baseCurrency = Value(baseCurrency),
       weekStartsOn = Value(weekStartsOn),
       language = Value(language);
  static Insertable<AccountPreferencesRow> custom({
    Expression<String>? id,
    Expression<int>? clientUpdatedAt,
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? baseCurrency,
    Expression<int>? weekStartsOn,
    Expression<String>? language,
    Expression<String>? categoryOrderJson,
    Expression<String>? categoryArrangementJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientUpdatedAt != null) 'client_updated_at': clientUpdatedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (baseCurrency != null) 'base_currency': baseCurrency,
      if (weekStartsOn != null) 'week_starts_on': weekStartsOn,
      if (language != null) 'language': language,
      if (categoryOrderJson != null) 'category_order_json': categoryOrderJson,
      if (categoryArrangementJson != null)
        'category_arrangement_json': categoryArrangementJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountPreferencesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? clientUpdatedAt,
    Value<DateTime?>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? baseCurrency,
    Value<int>? weekStartsOn,
    Value<String>? language,
    Value<String?>? categoryOrderJson,
    Value<String?>? categoryArrangementJson,
    Value<int>? rowid,
  }) {
    return AccountPreferencesCompanion(
      id: id ?? this.id,
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      weekStartsOn: weekStartsOn ?? this.weekStartsOn,
      language: language ?? this.language,
      categoryOrderJson: categoryOrderJson ?? this.categoryOrderJson,
      categoryArrangementJson:
          categoryArrangementJson ?? this.categoryArrangementJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (clientUpdatedAt.present) {
      map['client_updated_at'] = Variable<int>(
        AccountPreferences.$converterclientUpdatedAt.toSql(
          clientUpdatedAt.value,
        ),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        AccountPreferences.$converterupdatedAtn.toSql(updatedAt.value),
      );
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (baseCurrency.present) {
      map['base_currency'] = Variable<String>(baseCurrency.value);
    }
    if (weekStartsOn.present) {
      map['week_starts_on'] = Variable<int>(weekStartsOn.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (categoryOrderJson.present) {
      map['category_order_json'] = Variable<String>(categoryOrderJson.value);
    }
    if (categoryArrangementJson.present) {
      map['category_arrangement_json'] = Variable<String>(
        categoryArrangementJson.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountPreferencesCompanion(')
          ..write('id: $id, ')
          ..write('clientUpdatedAt: $clientUpdatedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('weekStartsOn: $weekStartsOn, ')
          ..write('language: $language, ')
          ..write('categoryOrderJson: $categoryOrderJson, ')
          ..write('categoryArrangementJson: $categoryArrangementJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class SyncState extends Table with TableInfo<SyncState, SyncStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  SyncState(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _slotMeta = const VerificationMeta('slot');
  late final GeneratedColumn<int> slot = GeneratedColumn<int>(
    'slot',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (slot = 1)',
  );
  late final GeneratedColumnWithTypeConverter<DateTime?, int> cursor =
      GeneratedColumn<int>(
        'cursor',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        $customConstraints: '',
      ).withConverter<DateTime?>(SyncState.$convertercursorn);
  static const VerificationMeta _batchKeyMeta = const VerificationMeta(
    'batchKey',
  );
  late final GeneratedColumn<String> batchKey = GeneratedColumn<String>(
    'batch_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _batchBodyMeta = const VerificationMeta(
    'batchBody',
  );
  late final GeneratedColumn<String> batchBody = GeneratedColumn<String>(
    'batch_body',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _generationMeta = const VerificationMeta(
    'generation',
  );
  late final GeneratedColumn<int> generation = GeneratedColumn<int>(
    'generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0',
    defaultValue: const CustomExpression('0'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    slot,
    cursor,
    batchKey,
    batchBody,
    generation,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('slot')) {
      context.handle(
        _slotMeta,
        slot.isAcceptableOrUnknown(data['slot']!, _slotMeta),
      );
    }
    if (data.containsKey('batch_key')) {
      context.handle(
        _batchKeyMeta,
        batchKey.isAcceptableOrUnknown(data['batch_key']!, _batchKeyMeta),
      );
    }
    if (data.containsKey('batch_body')) {
      context.handle(
        _batchBodyMeta,
        batchBody.isAcceptableOrUnknown(data['batch_body']!, _batchBodyMeta),
      );
    }
    if (data.containsKey('generation')) {
      context.handle(
        _generationMeta,
        generation.isAcceptableOrUnknown(data['generation']!, _generationMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {slot};
  @override
  SyncStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncStateRow(
      slot: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}slot'],
      )!,
      cursor: SyncState.$convertercursorn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}cursor'],
        ),
      ),
      batchKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_key'],
      ),
      batchBody: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_body'],
      ),
      generation: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generation'],
      )!,
    );
  }

  @override
  SyncState createAlias(String alias) {
    return SyncState(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercursor =
      const UtcMicroseconds();
  static TypeConverter<DateTime?, int?> $convertercursorn =
      NullAwareTypeConverter.wrap($convertercursor);
  @override
  List<String> get customConstraints => const [
    'CHECK ((batch_key IS NULL) = (batch_body IS NULL))',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class SyncStateRow extends DataClass implements Insertable<SyncStateRow> {
  final int slot;
  final DateTime? cursor;
  final String? batchKey;
  final String? batchBody;
  final int generation;
  const SyncStateRow({
    required this.slot,
    this.cursor,
    this.batchKey,
    this.batchBody,
    required this.generation,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['slot'] = Variable<int>(slot);
    if (!nullToAbsent || cursor != null) {
      map['cursor'] = Variable<int>(SyncState.$convertercursorn.toSql(cursor));
    }
    if (!nullToAbsent || batchKey != null) {
      map['batch_key'] = Variable<String>(batchKey);
    }
    if (!nullToAbsent || batchBody != null) {
      map['batch_body'] = Variable<String>(batchBody);
    }
    map['generation'] = Variable<int>(generation);
    return map;
  }

  SyncStateCompanion toCompanion(bool nullToAbsent) {
    return SyncStateCompanion(
      slot: Value(slot),
      cursor: cursor == null && nullToAbsent
          ? const Value.absent()
          : Value(cursor),
      batchKey: batchKey == null && nullToAbsent
          ? const Value.absent()
          : Value(batchKey),
      batchBody: batchBody == null && nullToAbsent
          ? const Value.absent()
          : Value(batchBody),
      generation: Value(generation),
    );
  }

  factory SyncStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncStateRow(
      slot: serializer.fromJson<int>(json['slot']),
      cursor: serializer.fromJson<DateTime?>(json['cursor']),
      batchKey: serializer.fromJson<String?>(json['batch_key']),
      batchBody: serializer.fromJson<String?>(json['batch_body']),
      generation: serializer.fromJson<int>(json['generation']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'slot': serializer.toJson<int>(slot),
      'cursor': serializer.toJson<DateTime?>(cursor),
      'batch_key': serializer.toJson<String?>(batchKey),
      'batch_body': serializer.toJson<String?>(batchBody),
      'generation': serializer.toJson<int>(generation),
    };
  }

  SyncStateRow copyWith({
    int? slot,
    Value<DateTime?> cursor = const Value.absent(),
    Value<String?> batchKey = const Value.absent(),
    Value<String?> batchBody = const Value.absent(),
    int? generation,
  }) => SyncStateRow(
    slot: slot ?? this.slot,
    cursor: cursor.present ? cursor.value : this.cursor,
    batchKey: batchKey.present ? batchKey.value : this.batchKey,
    batchBody: batchBody.present ? batchBody.value : this.batchBody,
    generation: generation ?? this.generation,
  );
  SyncStateRow copyWithCompanion(SyncStateCompanion data) {
    return SyncStateRow(
      slot: data.slot.present ? data.slot.value : this.slot,
      cursor: data.cursor.present ? data.cursor.value : this.cursor,
      batchKey: data.batchKey.present ? data.batchKey.value : this.batchKey,
      batchBody: data.batchBody.present ? data.batchBody.value : this.batchBody,
      generation: data.generation.present
          ? data.generation.value
          : this.generation,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateRow(')
          ..write('slot: $slot, ')
          ..write('cursor: $cursor, ')
          ..write('batchKey: $batchKey, ')
          ..write('batchBody: $batchBody, ')
          ..write('generation: $generation')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(slot, cursor, batchKey, batchBody, generation);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncStateRow &&
          other.slot == this.slot &&
          other.cursor == this.cursor &&
          other.batchKey == this.batchKey &&
          other.batchBody == this.batchBody &&
          other.generation == this.generation);
}

class SyncStateCompanion extends UpdateCompanion<SyncStateRow> {
  final Value<int> slot;
  final Value<DateTime?> cursor;
  final Value<String?> batchKey;
  final Value<String?> batchBody;
  final Value<int> generation;
  const SyncStateCompanion({
    this.slot = const Value.absent(),
    this.cursor = const Value.absent(),
    this.batchKey = const Value.absent(),
    this.batchBody = const Value.absent(),
    this.generation = const Value.absent(),
  });
  SyncStateCompanion.insert({
    this.slot = const Value.absent(),
    this.cursor = const Value.absent(),
    this.batchKey = const Value.absent(),
    this.batchBody = const Value.absent(),
    this.generation = const Value.absent(),
  });
  static Insertable<SyncStateRow> custom({
    Expression<int>? slot,
    Expression<int>? cursor,
    Expression<String>? batchKey,
    Expression<String>? batchBody,
    Expression<int>? generation,
  }) {
    return RawValuesInsertable({
      if (slot != null) 'slot': slot,
      if (cursor != null) 'cursor': cursor,
      if (batchKey != null) 'batch_key': batchKey,
      if (batchBody != null) 'batch_body': batchBody,
      if (generation != null) 'generation': generation,
    });
  }

  SyncStateCompanion copyWith({
    Value<int>? slot,
    Value<DateTime?>? cursor,
    Value<String?>? batchKey,
    Value<String?>? batchBody,
    Value<int>? generation,
  }) {
    return SyncStateCompanion(
      slot: slot ?? this.slot,
      cursor: cursor ?? this.cursor,
      batchKey: batchKey ?? this.batchKey,
      batchBody: batchBody ?? this.batchBody,
      generation: generation ?? this.generation,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (slot.present) {
      map['slot'] = Variable<int>(slot.value);
    }
    if (cursor.present) {
      map['cursor'] = Variable<int>(
        SyncState.$convertercursorn.toSql(cursor.value),
      );
    }
    if (batchKey.present) {
      map['batch_key'] = Variable<String>(batchKey.value);
    }
    if (batchBody.present) {
      map['batch_body'] = Variable<String>(batchBody.value);
    }
    if (generation.present) {
      map['generation'] = Variable<int>(generation.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateCompanion(')
          ..write('slot: $slot, ')
          ..write('cursor: $cursor, ')
          ..write('batchKey: $batchKey, ')
          ..write('batchBody: $batchBody, ')
          ..write('generation: $generation')
          ..write(')'))
        .toString();
  }
}

class PendingEdits extends Table with TableInfo<PendingEdits, PendingEditRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  PendingEdits(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY AUTOINCREMENT',
  );
  static const VerificationMeta _entityMeta = const VerificationMeta('entity');
  late final GeneratedColumn<String> entity = GeneratedColumn<String>(
    'entity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _awaitingPullMeta = const VerificationMeta(
    'awaitingPull',
  );
  late final GeneratedColumn<bool> awaitingPull = GeneratedColumn<bool>(
    'awaiting_pull',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT FALSE',
    defaultValue: const CustomExpression('FALSE'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    revision,
    entity,
    recordId,
    payload,
    awaitingPull,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_edits';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingEditRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    if (data.containsKey('entity')) {
      context.handle(
        _entityMeta,
        entity.isAcceptableOrUnknown(data['entity']!, _entityMeta),
      );
    } else if (isInserting) {
      context.missing(_entityMeta);
    }
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('awaiting_pull')) {
      context.handle(
        _awaitingPullMeta,
        awaitingPull.isAcceptableOrUnknown(
          data['awaiting_pull']!,
          _awaitingPullMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {revision};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {entity, recordId},
  ];
  @override
  PendingEditRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingEditRow(
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      entity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity'],
      )!,
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      awaitingPull: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}awaiting_pull'],
      )!,
    );
  }

  @override
  PendingEdits createAlias(String alias) {
    return PendingEdits(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const ['UNIQUE (entity, record_id)'];
  @override
  bool get dontWriteConstraints => true;
}

class PendingEditRow extends DataClass implements Insertable<PendingEditRow> {
  final int revision;
  final String entity;
  final String recordId;
  final String payload;
  final bool awaitingPull;
  const PendingEditRow({
    required this.revision,
    required this.entity,
    required this.recordId,
    required this.payload,
    required this.awaitingPull,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['revision'] = Variable<int>(revision);
    map['entity'] = Variable<String>(entity);
    map['record_id'] = Variable<String>(recordId);
    map['payload'] = Variable<String>(payload);
    map['awaiting_pull'] = Variable<bool>(awaitingPull);
    return map;
  }

  PendingEditsCompanion toCompanion(bool nullToAbsent) {
    return PendingEditsCompanion(
      revision: Value(revision),
      entity: Value(entity),
      recordId: Value(recordId),
      payload: Value(payload),
      awaitingPull: Value(awaitingPull),
    );
  }

  factory PendingEditRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingEditRow(
      revision: serializer.fromJson<int>(json['revision']),
      entity: serializer.fromJson<String>(json['entity']),
      recordId: serializer.fromJson<String>(json['record_id']),
      payload: serializer.fromJson<String>(json['payload']),
      awaitingPull: serializer.fromJson<bool>(json['awaiting_pull']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'revision': serializer.toJson<int>(revision),
      'entity': serializer.toJson<String>(entity),
      'record_id': serializer.toJson<String>(recordId),
      'payload': serializer.toJson<String>(payload),
      'awaiting_pull': serializer.toJson<bool>(awaitingPull),
    };
  }

  PendingEditRow copyWith({
    int? revision,
    String? entity,
    String? recordId,
    String? payload,
    bool? awaitingPull,
  }) => PendingEditRow(
    revision: revision ?? this.revision,
    entity: entity ?? this.entity,
    recordId: recordId ?? this.recordId,
    payload: payload ?? this.payload,
    awaitingPull: awaitingPull ?? this.awaitingPull,
  );
  PendingEditRow copyWithCompanion(PendingEditsCompanion data) {
    return PendingEditRow(
      revision: data.revision.present ? data.revision.value : this.revision,
      entity: data.entity.present ? data.entity.value : this.entity,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      payload: data.payload.present ? data.payload.value : this.payload,
      awaitingPull: data.awaitingPull.present
          ? data.awaitingPull.value
          : this.awaitingPull,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingEditRow(')
          ..write('revision: $revision, ')
          ..write('entity: $entity, ')
          ..write('recordId: $recordId, ')
          ..write('payload: $payload, ')
          ..write('awaitingPull: $awaitingPull')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(revision, entity, recordId, payload, awaitingPull);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingEditRow &&
          other.revision == this.revision &&
          other.entity == this.entity &&
          other.recordId == this.recordId &&
          other.payload == this.payload &&
          other.awaitingPull == this.awaitingPull);
}

class PendingEditsCompanion extends UpdateCompanion<PendingEditRow> {
  final Value<int> revision;
  final Value<String> entity;
  final Value<String> recordId;
  final Value<String> payload;
  final Value<bool> awaitingPull;
  const PendingEditsCompanion({
    this.revision = const Value.absent(),
    this.entity = const Value.absent(),
    this.recordId = const Value.absent(),
    this.payload = const Value.absent(),
    this.awaitingPull = const Value.absent(),
  });
  PendingEditsCompanion.insert({
    this.revision = const Value.absent(),
    required String entity,
    required String recordId,
    required String payload,
    this.awaitingPull = const Value.absent(),
  }) : entity = Value(entity),
       recordId = Value(recordId),
       payload = Value(payload);
  static Insertable<PendingEditRow> custom({
    Expression<int>? revision,
    Expression<String>? entity,
    Expression<String>? recordId,
    Expression<String>? payload,
    Expression<bool>? awaitingPull,
  }) {
    return RawValuesInsertable({
      if (revision != null) 'revision': revision,
      if (entity != null) 'entity': entity,
      if (recordId != null) 'record_id': recordId,
      if (payload != null) 'payload': payload,
      if (awaitingPull != null) 'awaiting_pull': awaitingPull,
    });
  }

  PendingEditsCompanion copyWith({
    Value<int>? revision,
    Value<String>? entity,
    Value<String>? recordId,
    Value<String>? payload,
    Value<bool>? awaitingPull,
  }) {
    return PendingEditsCompanion(
      revision: revision ?? this.revision,
      entity: entity ?? this.entity,
      recordId: recordId ?? this.recordId,
      payload: payload ?? this.payload,
      awaitingPull: awaitingPull ?? this.awaitingPull,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (entity.present) {
      map['entity'] = Variable<String>(entity.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (awaitingPull.present) {
      map['awaiting_pull'] = Variable<bool>(awaitingPull.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingEditsCompanion(')
          ..write('revision: $revision, ')
          ..write('entity: $entity, ')
          ..write('recordId: $recordId, ')
          ..write('payload: $payload, ')
          ..write('awaitingPull: $awaitingPull')
          ..write(')'))
        .toString();
  }
}

class SyncRejections extends Table
    with TableInfo<SyncRejections, SyncRejection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  SyncRejections(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY AUTOINCREMENT',
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _localDateMeta = const VerificationMeta(
    'localDate',
  );
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
    'local_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _walletMeta = const VerificationMeta('wallet');
  late final GeneratedColumn<String> wallet = GeneratedColumn<String>(
    'wallet',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    reason,
    amountMinor,
    localDate,
    wallet,
    currency,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_rejections';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncRejection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    }
    if (data.containsKey('local_date')) {
      context.handle(
        _localDateMeta,
        localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta),
      );
    }
    if (data.containsKey('wallet')) {
      context.handle(
        _walletMeta,
        wallet.isAcceptableOrUnknown(data['wallet']!, _walletMeta),
      );
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncRejection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncRejection(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      ),
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      ),
      localDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_date'],
      ),
      wallet: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet'],
      ),
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      ),
    );
  }

  @override
  SyncRejections createAlias(String alias) {
    return SyncRejections(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class SyncRejection extends DataClass implements Insertable<SyncRejection> {
  final int id;
  final String? reason;
  final int? amountMinor;
  final String? localDate;
  final String? wallet;
  final String? currency;
  const SyncRejection({
    required this.id,
    this.reason,
    this.amountMinor,
    this.localDate,
    this.wallet,
    this.currency,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    if (!nullToAbsent || amountMinor != null) {
      map['amount_minor'] = Variable<int>(amountMinor);
    }
    if (!nullToAbsent || localDate != null) {
      map['local_date'] = Variable<String>(localDate);
    }
    if (!nullToAbsent || wallet != null) {
      map['wallet'] = Variable<String>(wallet);
    }
    if (!nullToAbsent || currency != null) {
      map['currency'] = Variable<String>(currency);
    }
    return map;
  }

  SyncRejectionsCompanion toCompanion(bool nullToAbsent) {
    return SyncRejectionsCompanion(
      id: Value(id),
      reason: reason == null && nullToAbsent
          ? const Value.absent()
          : Value(reason),
      amountMinor: amountMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(amountMinor),
      localDate: localDate == null && nullToAbsent
          ? const Value.absent()
          : Value(localDate),
      wallet: wallet == null && nullToAbsent
          ? const Value.absent()
          : Value(wallet),
      currency: currency == null && nullToAbsent
          ? const Value.absent()
          : Value(currency),
    );
  }

  factory SyncRejection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncRejection(
      id: serializer.fromJson<int>(json['id']),
      reason: serializer.fromJson<String?>(json['reason']),
      amountMinor: serializer.fromJson<int?>(json['amount_minor']),
      localDate: serializer.fromJson<String?>(json['local_date']),
      wallet: serializer.fromJson<String?>(json['wallet']),
      currency: serializer.fromJson<String?>(json['currency']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'reason': serializer.toJson<String?>(reason),
      'amount_minor': serializer.toJson<int?>(amountMinor),
      'local_date': serializer.toJson<String?>(localDate),
      'wallet': serializer.toJson<String?>(wallet),
      'currency': serializer.toJson<String?>(currency),
    };
  }

  SyncRejection copyWith({
    int? id,
    Value<String?> reason = const Value.absent(),
    Value<int?> amountMinor = const Value.absent(),
    Value<String?> localDate = const Value.absent(),
    Value<String?> wallet = const Value.absent(),
    Value<String?> currency = const Value.absent(),
  }) => SyncRejection(
    id: id ?? this.id,
    reason: reason.present ? reason.value : this.reason,
    amountMinor: amountMinor.present ? amountMinor.value : this.amountMinor,
    localDate: localDate.present ? localDate.value : this.localDate,
    wallet: wallet.present ? wallet.value : this.wallet,
    currency: currency.present ? currency.value : this.currency,
  );
  SyncRejection copyWithCompanion(SyncRejectionsCompanion data) {
    return SyncRejection(
      id: data.id.present ? data.id.value : this.id,
      reason: data.reason.present ? data.reason.value : this.reason,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      wallet: data.wallet.present ? data.wallet.value : this.wallet,
      currency: data.currency.present ? data.currency.value : this.currency,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncRejection(')
          ..write('id: $id, ')
          ..write('reason: $reason, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('localDate: $localDate, ')
          ..write('wallet: $wallet, ')
          ..write('currency: $currency')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, reason, amountMinor, localDate, wallet, currency);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncRejection &&
          other.id == this.id &&
          other.reason == this.reason &&
          other.amountMinor == this.amountMinor &&
          other.localDate == this.localDate &&
          other.wallet == this.wallet &&
          other.currency == this.currency);
}

class SyncRejectionsCompanion extends UpdateCompanion<SyncRejection> {
  final Value<int> id;
  final Value<String?> reason;
  final Value<int?> amountMinor;
  final Value<String?> localDate;
  final Value<String?> wallet;
  final Value<String?> currency;
  const SyncRejectionsCompanion({
    this.id = const Value.absent(),
    this.reason = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.localDate = const Value.absent(),
    this.wallet = const Value.absent(),
    this.currency = const Value.absent(),
  });
  SyncRejectionsCompanion.insert({
    this.id = const Value.absent(),
    this.reason = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.localDate = const Value.absent(),
    this.wallet = const Value.absent(),
    this.currency = const Value.absent(),
  });
  static Insertable<SyncRejection> custom({
    Expression<int>? id,
    Expression<String>? reason,
    Expression<int>? amountMinor,
    Expression<String>? localDate,
    Expression<String>? wallet,
    Expression<String>? currency,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (reason != null) 'reason': reason,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (localDate != null) 'local_date': localDate,
      if (wallet != null) 'wallet': wallet,
      if (currency != null) 'currency': currency,
    });
  }

  SyncRejectionsCompanion copyWith({
    Value<int>? id,
    Value<String?>? reason,
    Value<int?>? amountMinor,
    Value<String?>? localDate,
    Value<String?>? wallet,
    Value<String?>? currency,
  }) {
    return SyncRejectionsCompanion(
      id: id ?? this.id,
      reason: reason ?? this.reason,
      amountMinor: amountMinor ?? this.amountMinor,
      localDate: localDate ?? this.localDate,
      wallet: wallet ?? this.wallet,
      currency: currency ?? this.currency,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (wallet.present) {
      map['wallet'] = Variable<String>(wallet.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncRejectionsCompanion(')
          ..write('id: $id, ')
          ..write('reason: $reason, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('localDate: $localDate, ')
          ..write('wallet: $wallet, ')
          ..write('currency: $currency')
          ..write(')'))
        .toString();
  }
}

abstract class _$MoneyDatabase extends GeneratedDatabase {
  _$MoneyDatabase(QueryExecutor e) : super(e);
  late final LocalAccount localAccount = LocalAccount(this);
  late final Wallets wallets = Wallets(this);
  late final Categories categories = Categories(this);
  late final UserCategorySettings userCategorySettings = UserCategorySettings(
    this,
  );
  late final CategoryWallets categoryWallets = CategoryWallets(this);
  late final Events events = Events(this);
  late final Participants participants = Participants(this);
  late final Transactions transactions = Transactions(this);
  late final AccountPreferences accountPreferences = AccountPreferences(this);
  late final Index liveCategorySettings = Index(
    'live_category_settings',
    'CREATE UNIQUE INDEX live_category_settings ON user_category_settings (owner_id, category_id) WHERE is_deleted = FALSE',
  );
  late final Index liveCategoryWallets = Index(
    'live_category_wallets',
    'CREATE UNIQUE INDEX live_category_wallets ON category_wallets (owner_id, category_id, wallet_id) WHERE is_deleted = FALSE',
  );
  late final Index transactionsCategoryLive = Index(
    'transactions_category_live',
    'CREATE INDEX transactions_category_live ON transactions (category_id, required_category_is_deleted)',
  );
  late final Index transactionsWalletDate = Index(
    'transactions_wallet_date',
    'CREATE INDEX transactions_wallet_date ON transactions (wallet_id, local_date)',
  );
  late final Index transactionsLocalDate = Index(
    'transactions_local_date',
    'CREATE INDEX transactions_local_date ON transactions (local_date)',
  );
  late final SyncState syncState = SyncState(this);
  late final PendingEdits pendingEdits = PendingEdits(this);
  late final SyncRejections syncRejections = SyncRejections(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localAccount,
    wallets,
    categories,
    userCategorySettings,
    categoryWallets,
    events,
    participants,
    transactions,
    accountPreferences,
    liveCategorySettings,
    liveCategoryWallets,
    transactionsCategoryLive,
    transactionsWalletDate,
    transactionsLocalDate,
    syncState,
    pendingEdits,
    syncRejections,
  ];
}
