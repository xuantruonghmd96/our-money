// Generated from shared/openapi/our-money.yaml by tool/generate_api.dart.

import 'package:dio/dio.dart';

typedef ApiJson = Map<String, Object?>;

/// An explicitly supplied nullable field in an update request.
class NullableField<T> {
  const NullableField(this.value);
  final T? value;
}

enum SyncWalletType {
  regular('regular'),
  credit('credit');

  const SyncWalletType(this.wireValue);
  final String wireValue;

  static SyncWalletType fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SyncCategoryType {
  income('income'),
  expense('expense'),
  debt('debt');

  const SyncCategoryType(this.wireValue);
  final String wireValue;

  static SyncCategoryType fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SyncCategoryDebtDirection {
  inflow('inflow'),
  outflow('outflow');

  const SyncCategoryDebtDirection(this.wireValue);
  final String wireValue;

  static SyncCategoryDebtDirection fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SyncTransactionGeneratedNote {
  openingBalance('openingBalance'),
  balanceAdjustment('balanceAdjustment'),
  transferTo('transferTo'),
  transferFrom('transferFrom'),
  transferFee('transferFee');

  const SyncTransactionGeneratedNote(this.wireValue);
  final String wireValue;

  static SyncTransactionGeneratedNote fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SyncTransactionOrigin {
  openingBalance('openingBalance'),
  balanceAdjustment('balanceAdjustment');

  const SyncTransactionOrigin(this.wireValue);
  final String wireValue;

  static SyncTransactionOrigin fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SyncPreferencesLanguage {
  en('en'),
  vi('vi');

  const SyncPreferencesLanguage(this.wireValue);
  final String wireValue;

  static SyncPreferencesLanguage fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SyncResultStatus {
  accepted('accepted'),
  unchanged('unchanged'),
  rejected('rejected');

  const SyncResultStatus(this.wireValue);
  final String wireValue;

  static SyncResultStatus fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SyncResultReason {
  categoryInUse('category_in_use'),
  categoryLocked('category_locked'),
  categoryUnavailable('category_unavailable'),
  dependencyRejected('dependency_rejected'),
  duplicateRecord('duplicate_record'),
  iconUnavailable('icon_unavailable'),
  immutableAssignment('immutable_assignment'),
  immutableAvatar('immutable_avatar'),
  immutableCategoryReference('immutable_category_reference'),
  immutableCategoryType('immutable_category_type'),
  immutableWalletFields('immutable_wallet_fields'),
  invalidAssignment('invalid_assignment'),
  invalidAutomaticEntry('invalid_automatic_entry'),
  invalidCategory('invalid_category'),
  invalidCategoryParent('invalid_category_parent'),
  invalidDependency('invalid_dependency'),
  invalidEvent('invalid_event'),
  invalidParticipant('invalid_participant'),
  invalidPreferences('invalid_preferences'),
  invalidRecord('invalid_record'),
  invalidTransaction('invalid_transaction'),
  invalidTransfer('invalid_transfer'),
  invalidWallet('invalid_wallet'),
  invalidWalletScope('invalid_wallet_scope'),
  recordConflict('record_conflict'),
  referenceUnavailable('reference_unavailable');

  const SyncResultReason(this.wireValue);
  final String wireValue;

  static SyncResultReason fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum CategoryType {
  income('income'),
  expense('expense'),
  debt('debt');

  const CategoryType(this.wireValue);
  final String wireValue;

  static CategoryType fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum CreateWalletRequestType {
  regular('regular'),
  credit('credit');

  const CreateWalletRequestType(this.wireValue);
  final String wireValue;

  static CreateWalletRequestType fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum WalletType {
  regular('regular'),
  credit('credit');

  const WalletType(this.wireValue);
  final String wireValue;

  static WalletType fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum TransactionType {
  income('income'),
  expense('expense'),
  debt('debt');

  const TransactionType(this.wireValue);
  final String wireValue;

  static TransactionType fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum TransactionDirection {
  inflow('inflow'),
  outflow('outflow');

  const TransactionDirection(this.wireValue);
  final String wireValue;

  static TransactionDirection fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum SessionTokenType {
  bearer('Bearer');

  const SessionTokenType(this.wireValue);
  final String wireValue;

  static SessionTokenType fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

enum GetReportPeriod {
  day('day'),
  week('week'),
  month('month'),
  quarter('quarter'),
  year('year'),
  custom('custom'),
  all('all'),
  future('future');

  const GetReportPeriod(this.wireValue);
  final String wireValue;

  static GetReportPeriod fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}

sealed class SyncChange {
  const SyncChange();

  String get entity;
  ApiJson toJson({bool forRequest = false});

  factory SyncChange.fromJson(ApiJson json) => switch (json['entity']) {
    'wallet' => SyncWalletChange.fromJson(json),
    'category' => SyncCategoryChange.fromJson(json),
    'categorySetting' => SyncCategorySettingChange.fromJson(json),
    'categoryWallet' => SyncCategoryWalletChange.fromJson(json),
    'event' => SyncEventChange.fromJson(json),
    'participant' => SyncParticipantChange.fromJson(json),
    'transaction' => SyncTransactionChange.fromJson(json),
    'preferences' => SyncPreferencesChange.fromJson(json),
    _ => throw FormatException('Unknown entity', json['entity']),
  };
}

final class SyncChangeBase {
  const SyncChangeBase({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
  });

  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;

  factory SyncChangeBase.fromJson(ApiJson json) => SyncChangeBase(
    id: json['id'] as String,
    clientUpdatedAt: json['clientUpdatedAt'] as String,
    isDeleted: json['isDeleted'] as bool,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
  };
}

final class SyncWalletChange extends SyncChange {
  const SyncWalletChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'wallet';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncWallet data;

  factory SyncWalletChange.fromJson(ApiJson json) => SyncWalletChange(
    id: json['id'] as String,
    clientUpdatedAt: json['clientUpdatedAt'] as String,
    isDeleted: json['isDeleted'] as bool,
    data: SyncWallet.fromJson(json['data'] as ApiJson),
  );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncCategoryChange extends SyncChange {
  const SyncCategoryChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'category';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncCategory data;

  factory SyncCategoryChange.fromJson(ApiJson json) => SyncCategoryChange(
    id: json['id'] as String,
    clientUpdatedAt: json['clientUpdatedAt'] as String,
    isDeleted: json['isDeleted'] as bool,
    data: SyncCategory.fromJson(json['data'] as ApiJson),
  );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncCategorySettingChange extends SyncChange {
  const SyncCategorySettingChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'categorySetting';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncCategorySetting data;

  factory SyncCategorySettingChange.fromJson(ApiJson json) =>
      SyncCategorySettingChange(
        id: json['id'] as String,
        clientUpdatedAt: json['clientUpdatedAt'] as String,
        isDeleted: json['isDeleted'] as bool,
        data: SyncCategorySetting.fromJson(json['data'] as ApiJson),
      );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncCategoryWalletChange extends SyncChange {
  const SyncCategoryWalletChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'categoryWallet';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncCategoryWallet data;

  factory SyncCategoryWalletChange.fromJson(ApiJson json) =>
      SyncCategoryWalletChange(
        id: json['id'] as String,
        clientUpdatedAt: json['clientUpdatedAt'] as String,
        isDeleted: json['isDeleted'] as bool,
        data: SyncCategoryWallet.fromJson(json['data'] as ApiJson),
      );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncEventChange extends SyncChange {
  const SyncEventChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'event';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncEvent data;

  factory SyncEventChange.fromJson(ApiJson json) => SyncEventChange(
    id: json['id'] as String,
    clientUpdatedAt: json['clientUpdatedAt'] as String,
    isDeleted: json['isDeleted'] as bool,
    data: SyncEvent.fromJson(json['data'] as ApiJson),
  );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncParticipantChange extends SyncChange {
  const SyncParticipantChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'participant';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncParticipant data;

  factory SyncParticipantChange.fromJson(ApiJson json) => SyncParticipantChange(
    id: json['id'] as String,
    clientUpdatedAt: json['clientUpdatedAt'] as String,
    isDeleted: json['isDeleted'] as bool,
    data: SyncParticipant.fromJson(json['data'] as ApiJson),
  );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncTransactionChange extends SyncChange {
  const SyncTransactionChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'transaction';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncTransaction data;

  factory SyncTransactionChange.fromJson(ApiJson json) => SyncTransactionChange(
    id: json['id'] as String,
    clientUpdatedAt: json['clientUpdatedAt'] as String,
    isDeleted: json['isDeleted'] as bool,
    data: SyncTransaction.fromJson(json['data'] as ApiJson),
  );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncPreferencesChange extends SyncChange {
  const SyncPreferencesChange({
    required this.id,
    required this.clientUpdatedAt,
    required this.isDeleted,
    required this.data,
  });

  @override
  String get entity => 'preferences';
  final String id;
  final String clientUpdatedAt;
  final bool isDeleted;
  final SyncPreferences data;

  factory SyncPreferencesChange.fromJson(ApiJson json) => SyncPreferencesChange(
    id: json['id'] as String,
    clientUpdatedAt: json['clientUpdatedAt'] as String,
    isDeleted: json['isDeleted'] as bool,
    data: SyncPreferences.fromJson(json['data'] as ApiJson),
  );

  @override
  ApiJson toJson({bool forRequest = false}) => {
    'entity': entity,
    'id': id,
    'clientUpdatedAt': clientUpdatedAt,
    'isDeleted': isDeleted,
    'data': data.toJson(forRequest: forRequest),
  };
}

final class SyncRow {
  const SyncRow({
    required this.change,
    required this.ownerId,
    required this.updatedAt,
  });

  final SyncChange change;
  final String? ownerId;
  final String updatedAt;

  factory SyncRow.fromJson(ApiJson json) => SyncRow(
    change: SyncChange.fromJson(json),
    ownerId: json['ownerId'] == null ? null : json['ownerId'] as String,
    updatedAt: json['updatedAt'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    ...change.toJson(forRequest: forRequest),
    'ownerId': ownerId,
    'updatedAt': updatedAt,
  };
}

final class SyncWallet {
  const SyncWallet({
    required this.name,
    required this.type,
    required this.currency,
    this.creditLimitMinor,
    this.icon,
    required this.isArchived,
    required this.excludeFromTotal,
  });

  final Name name;
  final SyncWalletType type;
  final Currency currency;
  final int? creditLimitMinor;
  final String? icon;
  final bool isArchived;
  final bool excludeFromTotal;

  factory SyncWallet.fromJson(ApiJson json) => SyncWallet(
    name: json['name'] as String,
    type: SyncWalletType.fromJson(json['type']),
    currency: json['currency'] as String,
    creditLimitMinor: json['creditLimitMinor'] == null
        ? null
        : json['creditLimitMinor'] as int,
    icon: json['icon'] == null ? null : json['icon'] as String,
    isArchived: json['isArchived'] as bool,
    excludeFromTotal: json['excludeFromTotal'] as bool,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    'type': type.wireValue,
    'currency': currency,
    'creditLimitMinor': ?creditLimitMinor,
    'icon': ?icon,
    'isArchived': isArchived,
    'excludeFromTotal': excludeFromTotal,
  };
}

final class SyncCategory {
  const SyncCategory({
    required this.type,
    this.name,
    this.icon,
    this.parentId,
    required this.appliesToAllWallets,
    this.systemKey,
    this.debtDirection,
  });

  final SyncCategoryType type;
  final String? name;
  final String? icon;
  final String? parentId;
  final bool appliesToAllWallets;
  final String? systemKey;
  final SyncCategoryDebtDirection? debtDirection;

  factory SyncCategory.fromJson(ApiJson json) => SyncCategory(
    type: SyncCategoryType.fromJson(json['type']),
    name: json['name'] == null ? null : json['name'] as String,
    icon: json['icon'] == null ? null : json['icon'] as String,
    parentId: json['parentId'] == null ? null : json['parentId'] as String,
    appliesToAllWallets: json['appliesToAllWallets'] as bool,
    systemKey: json['systemKey'] == null ? null : json['systemKey'] as String,
    debtDirection: json['debtDirection'] == null
        ? null
        : SyncCategoryDebtDirection.fromJson(json['debtDirection']),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'type': type.wireValue,
    'name': ?name,
    'icon': ?icon,
    'parentId': ?parentId,
    'appliesToAllWallets': appliesToAllWallets,
    if (!forRequest) 'systemKey': ?systemKey,
    if (!forRequest) 'debtDirection': ?debtDirection?.wireValue,
  };
}

final class SyncCategorySetting {
  const SyncCategorySetting({
    required this.categoryId,
    required this.hiddenFromCreation,
    required this.restrictSystemWallets,
  });

  final String categoryId;
  final bool hiddenFromCreation;
  final bool restrictSystemWallets;

  factory SyncCategorySetting.fromJson(ApiJson json) => SyncCategorySetting(
    categoryId: json['categoryId'] as String,
    hiddenFromCreation: json['hiddenFromCreation'] as bool,
    restrictSystemWallets: json['restrictSystemWallets'] as bool,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'categoryId': categoryId,
    'hiddenFromCreation': hiddenFromCreation,
    'restrictSystemWallets': restrictSystemWallets,
  };
}

final class SyncCategoryWallet {
  const SyncCategoryWallet({required this.categoryId, required this.walletId});

  final String categoryId;
  final String walletId;

  factory SyncCategoryWallet.fromJson(ApiJson json) => SyncCategoryWallet(
    categoryId: json['categoryId'] as String,
    walletId: json['walletId'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'categoryId': categoryId,
    'walletId': walletId,
  };
}

final class SyncEvent {
  const SyncEvent({
    required this.name,
    required this.icon,
    this.startDate,
    this.endDate,
    this.note,
  });

  final Name name;
  final String icon;
  final String? startDate;
  final String? endDate;
  final String? note;

  factory SyncEvent.fromJson(ApiJson json) => SyncEvent(
    name: json['name'] as String,
    icon: json['icon'] as String,
    startDate: json['startDate'] == null ? null : json['startDate'] as String,
    endDate: json['endDate'] == null ? null : json['endDate'] as String,
    note: json['note'] == null ? null : json['note'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    'icon': icon,
    'startDate': ?startDate,
    'endDate': ?endDate,
    'note': ?note,
  };
}

final class SyncParticipant {
  const SyncParticipant({required this.name, this.avatar});

  final Name name;
  final String? avatar;

  factory SyncParticipant.fromJson(ApiJson json) => SyncParticipant(
    name: json['name'] as String,
    avatar: json['avatar'] == null ? null : json['avatar'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    'avatar': ?avatar,
  };
}

final class SyncTransaction {
  const SyncTransaction({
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
    this.origin,
    this.categoryMergeFromId,
  });

  final String walletId;
  final String categoryId;
  final int amountMinor;
  final String occurredAt;
  final String localDate;
  final String? note;
  final SyncTransactionGeneratedNote? generatedNote;
  final bool includeInReports;
  final bool reportFlagOverridden;
  final String? eventId;
  final String? participantId;
  final String? transferDestinationId;
  final String? transferFeeId;
  final String? transferRate;
  final String? createdBy;
  final String? lastEditedBy;
  final SyncTransactionOrigin? origin;
  final String? categoryMergeFromId;

  factory SyncTransaction.fromJson(ApiJson json) => SyncTransaction(
    walletId: json['walletId'] as String,
    categoryId: json['categoryId'] as String,
    amountMinor: json['amountMinor'] as int,
    occurredAt: json['occurredAt'] as String,
    localDate: json['localDate'] as String,
    note: json['note'] == null ? null : json['note'] as String,
    generatedNote: json['generatedNote'] == null
        ? null
        : SyncTransactionGeneratedNote.fromJson(json['generatedNote']),
    includeInReports: json['includeInReports'] as bool,
    reportFlagOverridden: json['reportFlagOverridden'] as bool,
    eventId: json['eventId'] == null ? null : json['eventId'] as String,
    participantId: json['participantId'] == null
        ? null
        : json['participantId'] as String,
    transferDestinationId: json['transferDestinationId'] == null
        ? null
        : json['transferDestinationId'] as String,
    transferFeeId: json['transferFeeId'] == null
        ? null
        : json['transferFeeId'] as String,
    transferRate: json['transferRate'] == null
        ? null
        : json['transferRate'] as String,
    createdBy: json['createdBy'] == null ? null : json['createdBy'] as String,
    lastEditedBy: json['lastEditedBy'] == null
        ? null
        : json['lastEditedBy'] as String,
    origin: json['origin'] == null
        ? null
        : SyncTransactionOrigin.fromJson(json['origin']),
    categoryMergeFromId: json['categoryMergeFromId'] == null
        ? null
        : json['categoryMergeFromId'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'walletId': walletId,
    'categoryId': categoryId,
    'amountMinor': amountMinor,
    'occurredAt': occurredAt,
    'localDate': localDate,
    'note': ?note,
    'generatedNote': ?generatedNote?.wireValue,
    'includeInReports': includeInReports,
    'reportFlagOverridden': reportFlagOverridden,
    'eventId': ?eventId,
    'participantId': ?participantId,
    'transferDestinationId': ?transferDestinationId,
    'transferFeeId': ?transferFeeId,
    if (!forRequest) 'transferRate': ?transferRate,
    if (!forRequest) 'createdBy': ?createdBy,
    if (!forRequest) 'lastEditedBy': ?lastEditedBy,
    'origin': ?origin?.wireValue,
    'categoryMergeFromId': ?categoryMergeFromId,
  };
}

final class SyncPreferences {
  const SyncPreferences({
    required this.baseCurrency,
    required this.weekStartsOn,
    required this.language,
    this.categoryOrder,
    this.categoryArrangement,
    this.applyReportingSettings,
  });

  final Currency baseCurrency;
  final int weekStartsOn;
  final SyncPreferencesLanguage language;
  final List<String>? categoryOrder;
  final CategoryArrangementRequest? categoryArrangement;
  final bool? applyReportingSettings;

  factory SyncPreferences.fromJson(ApiJson json) => SyncPreferences(
    baseCurrency: json['baseCurrency'] as String,
    weekStartsOn: json['weekStartsOn'] as int,
    language: SyncPreferencesLanguage.fromJson(json['language']),
    categoryOrder: json['categoryOrder'] == null
        ? null
        : (json['categoryOrder'] as List)
              .map((item) => item as String)
              .toList(),
    categoryArrangement: json['categoryArrangement'] == null
        ? null
        : CategoryArrangementRequest.fromJson(
            json['categoryArrangement'] as ApiJson,
          ),
    applyReportingSettings: json['applyReportingSettings'] == null
        ? null
        : json['applyReportingSettings'] as bool,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'baseCurrency': baseCurrency,
    'weekStartsOn': weekStartsOn,
    'language': language.wireValue,
    if (!forRequest) 'categoryOrder': ?categoryOrder,
    'categoryArrangement': ?categoryArrangement?.toJson(forRequest: forRequest),
    'applyReportingSettings': ?applyReportingSettings,
  };
}

final class SyncPush {
  const SyncPush({required this.changes});

  final List<SyncChange> changes;

  factory SyncPush.fromJson(ApiJson json) => SyncPush(
    changes: (json['changes'] as List)
        .map((item) => SyncChange.fromJson(item as ApiJson))
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'changes': changes
        .map((item) => item.toJson(forRequest: forRequest))
        .toList(),
  };
}

final class SyncPushResult {
  const SyncPushResult({required this.results});

  final List<SyncResult> results;

  factory SyncPushResult.fromJson(ApiJson json) => SyncPushResult(
    results: (json['results'] as List)
        .map((item) => SyncResult.fromJson(item as ApiJson))
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'results': results
        .map((item) => item.toJson(forRequest: forRequest))
        .toList(),
  };
}

final class SyncResult {
  const SyncResult({
    required this.index,
    required this.id,
    required this.status,
    this.reason,
    this.walletId,
    this.localDate,
    this.amountMinor,
  });

  final int index;
  final String? id;
  final SyncResultStatus status;
  final SyncResultReason? reason;
  final String? walletId;
  final String? localDate;
  final int? amountMinor;

  factory SyncResult.fromJson(ApiJson json) => SyncResult(
    index: json['index'] as int,
    id: json['id'] == null ? null : json['id'] as String,
    status: SyncResultStatus.fromJson(json['status']),
    reason: json['reason'] == null
        ? null
        : SyncResultReason.fromJson(json['reason']),
    walletId: json['walletId'] == null ? null : json['walletId'] as String,
    localDate: json['localDate'] == null ? null : json['localDate'] as String,
    amountMinor: json['amountMinor'] == null
        ? null
        : json['amountMinor'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'index': index,
    'id': id,
    'status': status.wireValue,
    'reason': ?reason?.wireValue,
    'walletId': ?walletId,
    'localDate': ?localDate,
    'amountMinor': ?amountMinor,
  };
}

final class SyncSnapshot {
  const SyncSnapshot({required this.cursor, required this.rows});

  final String? cursor;
  final List<SyncRow> rows;

  factory SyncSnapshot.fromJson(ApiJson json) => SyncSnapshot(
    cursor: json['cursor'] == null ? null : json['cursor'] as String,
    rows: (json['rows'] as List)
        .map((item) => SyncRow.fromJson(item as ApiJson))
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'cursor': cursor,
    'rows': rows.map((item) => item.toJson(forRequest: forRequest)).toList(),
  };
}

typedef Currency = String;

typedef Name = String;

final class UpdateCategoryRequest {
  const UpdateCategoryRequest({
    this.name,
    this.icon,
    this.hiddenFromCreation,
    this.parentId,
    this.walletIds,
  });

  final Name? name;
  final NullableField<String>? icon;
  final bool? hiddenFromCreation;
  final NullableField<String>? parentId;
  final NullableField<List<String>>? walletIds;

  factory UpdateCategoryRequest.fromJson(ApiJson json) => UpdateCategoryRequest(
    name: json['name'] == null ? null : json['name'] as String,
    icon: json.containsKey('icon')
        ? NullableField(json['icon'] == null ? null : json['icon'] as String)
        : null,
    hiddenFromCreation: json['hiddenFromCreation'] == null
        ? null
        : json['hiddenFromCreation'] as bool,
    parentId: json.containsKey('parentId')
        ? NullableField(
            json['parentId'] == null ? null : json['parentId'] as String,
          )
        : null,
    walletIds: json.containsKey('walletIds')
        ? NullableField(
            json['walletIds'] == null
                ? null
                : (json['walletIds'] as List)
                      .map((item) => item as String)
                      .toList(),
          )
        : null,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': ?name,
    if (icon != null) 'icon': icon!.value,
    'hiddenFromCreation': ?hiddenFromCreation,
    if (parentId != null) 'parentId': parentId!.value,
    if (walletIds != null) 'walletIds': walletIds!.value,
  };
}

final class CreateWalletRequest {
  const CreateWalletRequest({
    required this.name,
    this.type,
    this.icon,
    this.creditLimitMinor,
    this.openingBalanceMinor,
    this.localDate,
    required this.currency,
    this.excludeFromTotal,
  });

  final Name name;
  final CreateWalletRequestType? type;
  final String? icon;
  final int? creditLimitMinor;
  final int? openingBalanceMinor;
  final String? localDate;
  final Currency currency;
  final bool? excludeFromTotal;

  factory CreateWalletRequest.fromJson(ApiJson json) => CreateWalletRequest(
    name: json['name'] as String,
    type: json['type'] == null
        ? null
        : CreateWalletRequestType.fromJson(json['type']),
    icon: json['icon'] == null ? null : json['icon'] as String,
    creditLimitMinor: json['creditLimitMinor'] == null
        ? null
        : json['creditLimitMinor'] as int,
    openingBalanceMinor: json['openingBalanceMinor'] == null
        ? null
        : json['openingBalanceMinor'] as int,
    localDate: json['localDate'] == null ? null : json['localDate'] as String,
    currency: json['currency'] as String,
    excludeFromTotal: json['excludeFromTotal'] == null
        ? null
        : json['excludeFromTotal'] as bool,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    'type': ?type?.wireValue,
    'icon': ?icon,
    'creditLimitMinor': ?creditLimitMinor,
    'openingBalanceMinor': ?openingBalanceMinor,
    'localDate': ?localDate,
    'currency': currency,
    'excludeFromTotal': ?excludeFromTotal,
  };
}

final class UpdateWalletRequest {
  const UpdateWalletRequest({
    required this.name,
    this.icon,
    this.creditLimitMinor,
    this.isArchived,
    this.excludeFromTotal,
  });

  final Name name;
  final NullableField<String>? icon;
  final NullableField<int>? creditLimitMinor;
  final bool? isArchived;
  final bool? excludeFromTotal;

  factory UpdateWalletRequest.fromJson(ApiJson json) => UpdateWalletRequest(
    name: json['name'] as String,
    icon: json.containsKey('icon')
        ? NullableField(json['icon'] == null ? null : json['icon'] as String)
        : null,
    creditLimitMinor: json.containsKey('creditLimitMinor')
        ? NullableField(
            json['creditLimitMinor'] == null
                ? null
                : json['creditLimitMinor'] as int,
          )
        : null,
    isArchived: json['isArchived'] == null ? null : json['isArchived'] as bool,
    excludeFromTotal: json['excludeFromTotal'] == null
        ? null
        : json['excludeFromTotal'] as bool,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    if (icon != null) 'icon': icon!.value,
    if (creditLimitMinor != null) 'creditLimitMinor': creditLimitMinor!.value,
    'isArchived': ?isArchived,
    'excludeFromTotal': ?excludeFromTotal,
  };
}

final class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.isArchived,
    required this.excludeFromTotal,
    required this.creditLimitMinor,
    required this.amountOwedMinor,
    required this.availableCreditMinor,
    required this.currency,
    required this.balanceMinor,
    required this.projectedBalanceMinor,
    required this.transactionCount,
  });

  final String id;
  final Name name;
  final WalletType type;
  final String? icon;
  final bool isArchived;
  final bool excludeFromTotal;
  final int? creditLimitMinor;
  final int? amountOwedMinor;
  final int? availableCreditMinor;
  final Currency currency;
  final int balanceMinor;
  final int projectedBalanceMinor;
  final int transactionCount;

  factory Wallet.fromJson(ApiJson json) => Wallet(
    id: json['id'] as String,
    name: json['name'] as String,
    type: WalletType.fromJson(json['type']),
    icon: json['icon'] == null ? null : json['icon'] as String,
    isArchived: json['isArchived'] as bool,
    excludeFromTotal: json['excludeFromTotal'] as bool,
    creditLimitMinor: json['creditLimitMinor'] == null
        ? null
        : json['creditLimitMinor'] as int,
    amountOwedMinor: json['amountOwedMinor'] == null
        ? null
        : json['amountOwedMinor'] as int,
    availableCreditMinor: json['availableCreditMinor'] == null
        ? null
        : json['availableCreditMinor'] as int,
    currency: json['currency'] as String,
    balanceMinor: json['balanceMinor'] as int,
    projectedBalanceMinor: json['projectedBalanceMinor'] as int,
    transactionCount: json['transactionCount'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'id': id,
    'name': name,
    'type': type.wireValue,
    'icon': icon,
    'isArchived': isArchived,
    'excludeFromTotal': excludeFromTotal,
    'creditLimitMinor': creditLimitMinor,
    'amountOwedMinor': amountOwedMinor,
    'availableCreditMinor': availableCreditMinor,
    'currency': currency,
    'balanceMinor': balanceMinor,
    'projectedBalanceMinor': projectedBalanceMinor,
    'transactionCount': transactionCount,
  };
}

final class CreateCategoryRequest {
  const CreateCategoryRequest({
    required this.name,
    this.icon,
    this.hiddenFromCreation,
    this.parentId,
    this.walletIds,
    required this.type,
  });

  final Name name;
  final String? icon;
  final bool? hiddenFromCreation;
  final String? parentId;
  final List<String>? walletIds;
  final CategoryType type;

  factory CreateCategoryRequest.fromJson(ApiJson json) => CreateCategoryRequest(
    name: json['name'] as String,
    icon: json['icon'] == null ? null : json['icon'] as String,
    hiddenFromCreation: json['hiddenFromCreation'] == null
        ? null
        : json['hiddenFromCreation'] as bool,
    parentId: json['parentId'] == null ? null : json['parentId'] as String,
    walletIds: json['walletIds'] == null
        ? null
        : (json['walletIds'] as List).map((item) => item as String).toList(),
    type: CategoryType.fromJson(json['type']),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    'icon': ?icon,
    'hiddenFromCreation': ?hiddenFromCreation,
    'parentId': ?parentId,
    'walletIds': ?walletIds,
    'type': type.wireValue,
  };
}

final class Category {
  const Category({
    required this.id,
    required this.type,
    required this.name,
    required this.systemKey,
    required this.icon,
    required this.hiddenFromCreation,
    this.sortOrder,
    required this.parentId,
    required this.walletIds,
  });

  final String id;
  final CategoryType type;
  final String? name;
  final String? systemKey;
  final String? icon;
  final bool hiddenFromCreation;
  final int? sortOrder;
  final String? parentId;
  final List<String>? walletIds;

  factory Category.fromJson(ApiJson json) => Category(
    id: json['id'] as String,
    type: CategoryType.fromJson(json['type']),
    name: json['name'] == null ? null : json['name'] as String,
    systemKey: json['systemKey'] == null ? null : json['systemKey'] as String,
    icon: json['icon'] == null ? null : json['icon'] as String,
    hiddenFromCreation: json['hiddenFromCreation'] as bool,
    sortOrder: json['sortOrder'] == null ? null : json['sortOrder'] as int,
    parentId: json['parentId'] == null ? null : json['parentId'] as String,
    walletIds: json['walletIds'] == null
        ? null
        : (json['walletIds'] as List).map((item) => item as String).toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'id': id,
    'type': type.wireValue,
    'name': name,
    'systemKey': systemKey,
    'icon': icon,
    'hiddenFromCreation': hiddenFromCreation,
    'sortOrder': ?sortOrder,
    'parentId': parentId,
    'walletIds': walletIds,
  };
}

final class CategoryArrangementRequest {
  const CategoryArrangementRequest({
    required this.orderedIds,
    required this.parentChanges,
  });

  final List<String> orderedIds;
  final List<CategoryParentChange> parentChanges;

  factory CategoryArrangementRequest.fromJson(ApiJson json) =>
      CategoryArrangementRequest(
        orderedIds: (json['orderedIds'] as List)
            .map((item) => item as String)
            .toList(),
        parentChanges: (json['parentChanges'] as List)
            .map((item) => CategoryParentChange.fromJson(item as ApiJson))
            .toList(),
      );

  ApiJson toJson({bool forRequest = false}) => {
    'orderedIds': orderedIds,
    'parentChanges': parentChanges
        .map((item) => item.toJson(forRequest: forRequest))
        .toList(),
  };
}

final class CategoryParentChange {
  const CategoryParentChange({
    required this.categoryId,
    required this.parentId,
  });

  final String categoryId;
  final String? parentId;

  factory CategoryParentChange.fromJson(ApiJson json) => CategoryParentChange(
    categoryId: json['categoryId'] as String,
    parentId: json['parentId'] == null ? null : json['parentId'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'categoryId': categoryId,
    'parentId': parentId,
  };
}

final class MergeCategoryRequest {
  const MergeCategoryRequest({required this.destinationId});

  final String destinationId;

  factory MergeCategoryRequest.fromJson(ApiJson json) =>
      MergeCategoryRequest(destinationId: json['destinationId'] as String);

  ApiJson toJson({bool forRequest = false}) => {'destinationId': destinationId};
}

final class CategoryImpact {
  const CategoryImpact({
    required this.transactionCount,
    required this.childCount,
    required this.walletIds,
  });

  final int transactionCount;
  final int childCount;
  final List<String> walletIds;

  factory CategoryImpact.fromJson(ApiJson json) => CategoryImpact(
    transactionCount: json['transactionCount'] as int,
    childCount: json['childCount'] as int,
    walletIds: (json['walletIds'] as List)
        .map((item) => item as String)
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'transactionCount': transactionCount,
    'childCount': childCount,
    'walletIds': walletIds,
  };
}

final class BalanceRequest {
  const BalanceRequest({
    required this.newBalanceMinor,
    required this.occurredAt,
    required this.localDate,
  });

  final int newBalanceMinor;
  final String occurredAt;
  final String localDate;

  factory BalanceRequest.fromJson(ApiJson json) => BalanceRequest(
    newBalanceMinor: json['newBalanceMinor'] as int,
    occurredAt: json['occurredAt'] as String,
    localDate: json['localDate'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'newBalanceMinor': newBalanceMinor,
    'occurredAt': occurredAt,
    'localDate': localDate,
  };
}

final class TransferRequest {
  const TransferRequest({
    required this.fromWalletId,
    required this.toWalletId,
    required this.amountMinor,
    this.receivedAmountMinor,
    this.feeMinor,
    required this.occurredAt,
    required this.localDate,
    this.note,
    this.includeInReports,
  });

  final String fromWalletId;
  final String toWalletId;
  final int amountMinor;
  final int? receivedAmountMinor;
  final int? feeMinor;
  final String occurredAt;
  final String localDate;
  final String? note;
  final bool? includeInReports;

  factory TransferRequest.fromJson(ApiJson json) => TransferRequest(
    fromWalletId: json['fromWalletId'] as String,
    toWalletId: json['toWalletId'] as String,
    amountMinor: json['amountMinor'] as int,
    receivedAmountMinor: json['receivedAmountMinor'] == null
        ? null
        : json['receivedAmountMinor'] as int,
    feeMinor: json['feeMinor'] == null ? null : json['feeMinor'] as int,
    occurredAt: json['occurredAt'] as String,
    localDate: json['localDate'] as String,
    note: json['note'] == null ? null : json['note'] as String,
    includeInReports: json['includeInReports'] == null
        ? null
        : json['includeInReports'] as bool,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'fromWalletId': fromWalletId,
    'toWalletId': toWalletId,
    'amountMinor': amountMinor,
    'receivedAmountMinor': ?receivedAmountMinor,
    'feeMinor': ?feeMinor,
    'occurredAt': occurredAt,
    'localDate': localDate,
    'note': ?note,
    'includeInReports': ?includeInReports,
  };
}

final class ReferenceImpact {
  const ReferenceImpact({
    required this.transactionCount,
    required this.walletIds,
  });

  final int transactionCount;
  final List<String> walletIds;

  factory ReferenceImpact.fromJson(ApiJson json) => ReferenceImpact(
    transactionCount: json['transactionCount'] as int,
    walletIds: (json['walletIds'] as List)
        .map((item) => item as String)
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'transactionCount': transactionCount,
    'walletIds': walletIds,
  };
}

final class EventRequest {
  const EventRequest({
    required this.name,
    required this.icon,
    this.startDate,
    this.endDate,
    this.note,
  });

  final String name;
  final String icon;
  final String? startDate;
  final String? endDate;
  final String? note;

  factory EventRequest.fromJson(ApiJson json) => EventRequest(
    name: json['name'] as String,
    icon: json['icon'] as String,
    startDate: json['startDate'] == null ? null : json['startDate'] as String,
    endDate: json['endDate'] == null ? null : json['endDate'] as String,
    note: json['note'] == null ? null : json['note'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    'icon': icon,
    'startDate': ?startDate,
    'endDate': ?endDate,
    'note': ?note,
  };
}

final class MoneyEvent {
  const MoneyEvent({
    required this.id,
    required this.name,
    required this.icon,
    required this.startDate,
    required this.endDate,
    required this.note,
    required this.totals,
  });

  final String id;
  final String name;
  final String icon;
  final String? startDate;
  final String? endDate;
  final String? note;
  final List<EventTotal> totals;

  factory MoneyEvent.fromJson(ApiJson json) => MoneyEvent(
    id: json['id'] as String,
    name: json['name'] as String,
    icon: json['icon'] as String,
    startDate: json['startDate'] == null ? null : json['startDate'] as String,
    endDate: json['endDate'] == null ? null : json['endDate'] as String,
    note: json['note'] == null ? null : json['note'] as String,
    totals: (json['totals'] as List)
        .map((item) => EventTotal.fromJson(item as ApiJson))
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'id': id,
    'name': name,
    'icon': icon,
    'startDate': startDate,
    'endDate': endDate,
    'note': note,
    'totals': totals
        .map((item) => item.toJson(forRequest: forRequest))
        .toList(),
  };
}

final class EventTotal {
  const EventTotal({required this.currency, required this.netMinor});

  final Currency currency;
  final int netMinor;

  factory EventTotal.fromJson(ApiJson json) => EventTotal(
    currency: json['currency'] as String,
    netMinor: json['netMinor'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'currency': currency,
    'netMinor': netMinor,
  };
}

final class CreateParticipantRequest {
  const CreateParticipantRequest({required this.name, this.avatar});

  final String name;
  final String? avatar;

  factory CreateParticipantRequest.fromJson(ApiJson json) =>
      CreateParticipantRequest(
        name: json['name'] as String,
        avatar: json['avatar'] == null ? null : json['avatar'] as String,
      );

  ApiJson toJson({bool forRequest = false}) => {
    'name': name,
    'avatar': ?avatar,
  };
}

final class RenameParticipantRequest {
  const RenameParticipantRequest({required this.name});

  final String name;

  factory RenameParticipantRequest.fromJson(ApiJson json) =>
      RenameParticipantRequest(name: json['name'] as String);

  ApiJson toJson({bool forRequest = false}) => {'name': name};
}

final class Participant {
  const Participant({
    required this.id,
    required this.name,
    required this.avatar,
  });

  final String id;
  final String name;
  final String? avatar;

  factory Participant.fromJson(ApiJson json) => Participant(
    id: json['id'] as String,
    name: json['name'] as String,
    avatar: json['avatar'] == null ? null : json['avatar'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'id': id,
    'name': name,
    'avatar': avatar,
  };
}

final class ParticipantChoice {
  const ParticipantChoice({required this.id, required this.name});

  final String id;
  final String name;

  factory ParticipantChoice.fromJson(ApiJson json) =>
      ParticipantChoice(id: json['id'] as String, name: json['name'] as String);

  ApiJson toJson({bool forRequest = false}) => {'id': id, 'name': name};
}

final class TransactionImpact {
  const TransactionImpact({
    required this.transactionCount,
    required this.walletIds,
    required this.feeWalletId,
    required this.feeMinor,
    required this.pairedAmountMinor,
  });

  final int transactionCount;
  final List<String> walletIds;
  final String? feeWalletId;
  final int? feeMinor;
  final int? pairedAmountMinor;

  factory TransactionImpact.fromJson(ApiJson json) => TransactionImpact(
    transactionCount: json['transactionCount'] as int,
    walletIds: (json['walletIds'] as List)
        .map((item) => item as String)
        .toList(),
    feeWalletId: json['feeWalletId'] == null
        ? null
        : json['feeWalletId'] as String,
    feeMinor: json['feeMinor'] == null ? null : json['feeMinor'] as int,
    pairedAmountMinor: json['pairedAmountMinor'] == null
        ? null
        : json['pairedAmountMinor'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'transactionCount': transactionCount,
    'walletIds': walletIds,
    'feeWalletId': feeWalletId,
    'feeMinor': feeMinor,
    'pairedAmountMinor': pairedAmountMinor,
  };
}

final class TransactionRequest {
  const TransactionRequest({
    required this.walletId,
    required this.categoryId,
    required this.amountMinor,
    required this.occurredAt,
    required this.localDate,
    this.note,
    this.includeInReports,
    this.participantId,
    this.eventId,
    this.applyToPair,
    this.pairedAmountMinor,
  });

  final String walletId;
  final String categoryId;
  final int amountMinor;
  final String occurredAt;
  final String localDate;
  final String? note;
  final bool? includeInReports;
  final String? participantId;
  final String? eventId;
  final bool? applyToPair;
  final int? pairedAmountMinor;

  factory TransactionRequest.fromJson(ApiJson json) => TransactionRequest(
    walletId: json['walletId'] as String,
    categoryId: json['categoryId'] as String,
    amountMinor: json['amountMinor'] as int,
    occurredAt: json['occurredAt'] as String,
    localDate: json['localDate'] as String,
    note: json['note'] == null ? null : json['note'] as String,
    includeInReports: json['includeInReports'] == null
        ? null
        : json['includeInReports'] as bool,
    participantId: json['participantId'] == null
        ? null
        : json['participantId'] as String,
    eventId: json['eventId'] == null ? null : json['eventId'] as String,
    applyToPair: json['applyToPair'] == null
        ? null
        : json['applyToPair'] as bool,
    pairedAmountMinor: json['pairedAmountMinor'] == null
        ? null
        : json['pairedAmountMinor'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'walletId': walletId,
    'categoryId': categoryId,
    'amountMinor': amountMinor,
    'occurredAt': occurredAt,
    'localDate': localDate,
    'note': ?note,
    'includeInReports': ?includeInReports,
    'participantId': ?participantId,
    'eventId': ?eventId,
    'applyToPair': ?applyToPair,
    'pairedAmountMinor': ?pairedAmountMinor,
  };
}

final class Transaction {
  const Transaction({
    required this.id,
    required this.walletId,
    required this.categoryId,
    required this.amountMinor,
    required this.occurredAt,
    required this.localDate,
    required this.note,
    required this.includeInReports,
    required this.currency,
    required this.type,
    required this.direction,
    required this.reportFlagOverridden,
    required this.participantId,
    required this.participantName,
    required this.eventId,
    required this.eventName,
    required this.pairedTransactionId,
    required this.transferRate,
  });

  final String id;
  final String walletId;
  final String categoryId;
  final int amountMinor;
  final String occurredAt;
  final String localDate;
  final String? note;
  final bool includeInReports;
  final Currency currency;
  final TransactionType type;
  final TransactionDirection direction;
  final bool reportFlagOverridden;
  final String? participantId;
  final String? participantName;
  final String? eventId;
  final String? eventName;
  final String? pairedTransactionId;
  final String? transferRate;

  factory Transaction.fromJson(ApiJson json) => Transaction(
    id: json['id'] as String,
    walletId: json['walletId'] as String,
    categoryId: json['categoryId'] as String,
    amountMinor: json['amountMinor'] as int,
    occurredAt: json['occurredAt'] as String,
    localDate: json['localDate'] as String,
    note: json['note'] == null ? null : json['note'] as String,
    includeInReports: json['includeInReports'] as bool,
    currency: json['currency'] as String,
    type: TransactionType.fromJson(json['type']),
    direction: TransactionDirection.fromJson(json['direction']),
    reportFlagOverridden: json['reportFlagOverridden'] as bool,
    participantId: json['participantId'] == null
        ? null
        : json['participantId'] as String,
    participantName: json['participantName'] == null
        ? null
        : json['participantName'] as String,
    eventId: json['eventId'] == null ? null : json['eventId'] as String,
    eventName: json['eventName'] == null ? null : json['eventName'] as String,
    pairedTransactionId: json['pairedTransactionId'] == null
        ? null
        : json['pairedTransactionId'] as String,
    transferRate: json['transferRate'] == null
        ? null
        : json['transferRate'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'id': id,
    'walletId': walletId,
    'categoryId': categoryId,
    'amountMinor': amountMinor,
    'occurredAt': occurredAt,
    'localDate': localDate,
    'note': note,
    'includeInReports': includeInReports,
    'currency': currency,
    'type': type.wireValue,
    'direction': direction.wireValue,
    'reportFlagOverridden': reportFlagOverridden,
    'participantId': participantId,
    'participantName': participantName,
    'eventId': eventId,
    'eventName': eventName,
    'pairedTransactionId': pairedTransactionId,
    'transferRate': transferRate,
  };
}

final class ReportSettings {
  const ReportSettings({
    required this.baseCurrency,
    required this.weekStartsOn,
  });

  final Currency baseCurrency;
  final int weekStartsOn;

  factory ReportSettings.fromJson(ApiJson json) => ReportSettings(
    baseCurrency: json['baseCurrency'] as String,
    weekStartsOn: json['weekStartsOn'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'baseCurrency': baseCurrency,
    'weekStartsOn': weekStartsOn,
  };
}

final class DebtTotals {
  const DebtTotals({
    required this.theyOweYouMinor,
    required this.youOweMinor,
    required this.netMinor,
  });

  final int theyOweYouMinor;
  final int youOweMinor;
  final int netMinor;

  factory DebtTotals.fromJson(ApiJson json) => DebtTotals(
    theyOweYouMinor: json['theyOweYouMinor'] as int,
    youOweMinor: json['youOweMinor'] as int,
    netMinor: json['netMinor'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'theyOweYouMinor': theyOweYouMinor,
    'youOweMinor': youOweMinor,
    'netMinor': netMinor,
  };
}

final class DebtBalance {
  const DebtBalance({
    required this.participantId,
    required this.participantName,
    required this.avatar,
    required this.balanceMinor,
    required this.lastLocalDate,
    required this.lastCategoryId,
  });

  final String? participantId;
  final String? participantName;
  final String? avatar;
  final int balanceMinor;
  final String lastLocalDate;
  final String lastCategoryId;

  factory DebtBalance.fromJson(ApiJson json) => DebtBalance(
    participantId: json['participantId'] == null
        ? null
        : json['participantId'] as String,
    participantName: json['participantName'] == null
        ? null
        : json['participantName'] as String,
    avatar: json['avatar'] == null ? null : json['avatar'] as String,
    balanceMinor: json['balanceMinor'] as int,
    lastLocalDate: json['lastLocalDate'] as String,
    lastCategoryId: json['lastCategoryId'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'participantId': participantId,
    'participantName': participantName,
    'avatar': avatar,
    'balanceMinor': balanceMinor,
    'lastLocalDate': lastLocalDate,
    'lastCategoryId': lastCategoryId,
  };
}

final class DebtBalances {
  const DebtBalances({
    required this.currency,
    required this.totals,
    required this.people,
    required this.omittedCurrencies,
  });

  final Currency currency;
  final DebtTotals totals;
  final List<DebtBalance> people;
  final OmittedCurrencies omittedCurrencies;

  factory DebtBalances.fromJson(ApiJson json) => DebtBalances(
    currency: json['currency'] as String,
    totals: DebtTotals.fromJson(json['totals'] as ApiJson),
    people: (json['people'] as List)
        .map((item) => DebtBalance.fromJson(item as ApiJson))
        .toList(),
    omittedCurrencies: (json['omittedCurrencies'] as List)
        .map((item) => item as String)
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'currency': currency,
    'totals': totals.toJson(forRequest: forRequest),
    'people': people
        .map((item) => item.toJson(forRequest: forRequest))
        .toList(),
    'omittedCurrencies': omittedCurrencies,
  };
}

typedef OmittedCurrencies = List<Currency>;

final class Report {
  const Report({
    required this.from,
    required this.to,
    required this.currency,
    required this.inflowMinor,
    required this.outflowMinor,
    required this.netMinor,
    required this.openingBalanceMinor,
    required this.endingBalanceMinor,
    required this.netIncomeMinor,
    required this.categories,
    required this.debt,
    required this.omittedCurrencies,
  });

  final String? from;
  final String? to;
  final Currency currency;
  final int inflowMinor;
  final int outflowMinor;
  final int netMinor;
  final int openingBalanceMinor;
  final int endingBalanceMinor;
  final int netIncomeMinor;
  final List<CategoryTotal> categories;
  final DebtTotals debt;
  final OmittedCurrencies omittedCurrencies;

  factory Report.fromJson(ApiJson json) => Report(
    from: json['from'] == null ? null : json['from'] as String,
    to: json['to'] == null ? null : json['to'] as String,
    currency: json['currency'] as String,
    inflowMinor: json['inflowMinor'] as int,
    outflowMinor: json['outflowMinor'] as int,
    netMinor: json['netMinor'] as int,
    openingBalanceMinor: json['openingBalanceMinor'] as int,
    endingBalanceMinor: json['endingBalanceMinor'] as int,
    netIncomeMinor: json['netIncomeMinor'] as int,
    categories: (json['categories'] as List)
        .map((item) => CategoryTotal.fromJson(item as ApiJson))
        .toList(),
    debt: DebtTotals.fromJson(json['debt'] as ApiJson),
    omittedCurrencies: (json['omittedCurrencies'] as List)
        .map((item) => item as String)
        .toList(),
  );

  ApiJson toJson({bool forRequest = false}) => {
    'from': from,
    'to': to,
    'currency': currency,
    'inflowMinor': inflowMinor,
    'outflowMinor': outflowMinor,
    'netMinor': netMinor,
    'openingBalanceMinor': openingBalanceMinor,
    'endingBalanceMinor': endingBalanceMinor,
    'netIncomeMinor': netIncomeMinor,
    'categories': categories
        .map((item) => item.toJson(forRequest: forRequest))
        .toList(),
    'debt': debt.toJson(forRequest: forRequest),
    'omittedCurrencies': omittedCurrencies,
  };
}

final class CategoryTotal {
  const CategoryTotal({
    required this.categoryId,
    required this.type,
    required this.amountMinor,
  });

  final String categoryId;
  final CategoryType type;
  final int amountMinor;

  factory CategoryTotal.fromJson(ApiJson json) => CategoryTotal(
    categoryId: json['categoryId'] as String,
    type: CategoryType.fromJson(json['type']),
    amountMinor: json['amountMinor'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'categoryId': categoryId,
    'type': type.wireValue,
    'amountMinor': amountMinor,
  };
}

typedef Email = String;

final class EmailRequest {
  const EmailRequest({required this.email});

  final Email email;

  factory EmailRequest.fromJson(ApiJson json) =>
      EmailRequest(email: json['email'] as String);

  ApiJson toJson({bool forRequest = false}) => {'email': email};
}

final class LinkRequest {
  const LinkRequest({required this.userId, required this.token});

  final String userId;
  final String token;

  factory LinkRequest.fromJson(ApiJson json) => LinkRequest(
    userId: json['userId'] as String,
    token: json['token'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'userId': userId,
    'token': token,
  };
}

final class ResetRequest {
  const ResetRequest({
    required this.userId,
    required this.token,
    required this.password,
  });

  final String userId;
  final String token;
  final String password;

  factory ResetRequest.fromJson(ApiJson json) => ResetRequest(
    userId: json['userId'] as String,
    token: json['token'] as String,
    password: json['password'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'userId': userId,
    'token': token,
    'password': password,
  };
}

final class AuthOptions {
  const AuthOptions({
    required this.registrationEnabled,
    required this.googleClientId,
  });

  final bool registrationEnabled;
  final String? googleClientId;

  factory AuthOptions.fromJson(ApiJson json) => AuthOptions(
    registrationEnabled: json['registrationEnabled'] as bool,
    googleClientId: json['googleClientId'] == null
        ? null
        : json['googleClientId'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'registrationEnabled': registrationEnabled,
    'googleClientId': googleClientId,
  };
}

final class GoogleRequest {
  const GoogleRequest({required this.idToken, this.emailProof});

  final String idToken;
  final String? emailProof;

  factory GoogleRequest.fromJson(ApiJson json) => GoogleRequest(
    idToken: json['idToken'] as String,
    emailProof: json['emailProof'] == null
        ? null
        : json['emailProof'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'idToken': idToken,
    'emailProof': ?emailProof,
  };
}

final class GoogleReauthRequest {
  const GoogleReauthRequest({
    required this.idToken,
    required this.expectedUserId,
  });

  final String idToken;
  final String expectedUserId;

  factory GoogleReauthRequest.fromJson(ApiJson json) => GoogleReauthRequest(
    idToken: json['idToken'] as String,
    expectedUserId: json['expectedUserId'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'idToken': idToken,
    'expectedUserId': expectedUserId,
  };
}

final class VerificationToken {
  const VerificationToken({required this.token});

  final String token;

  factory VerificationToken.fromJson(ApiJson json) =>
      VerificationToken(token: json['token'] as String);

  ApiJson toJson({bool forRequest = false}) => {'token': token};
}

final class VerifyEmailRequest {
  const VerifyEmailRequest({required this.token, required this.password});

  final String token;
  final String password;

  factory VerifyEmailRequest.fromJson(ApiJson json) => VerifyEmailRequest(
    token: json['token'] as String,
    password: json['password'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'token': token,
    'password': password,
  };
}

final class LoginRequest {
  const LoginRequest({required this.email, required this.password});

  final Email email;
  final String password;

  factory LoginRequest.fromJson(ApiJson json) => LoginRequest(
    email: json['email'] as String,
    password: json['password'] as String,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'email': email,
    'password': password,
  };
}

final class ProblemDetails {
  const ProblemDetails({this.type, this.title, required this.status});

  final String? type;
  final String? title;
  final int status;

  factory ProblemDetails.fromJson(ApiJson json) => ProblemDetails(
    type: json['type'] == null ? null : json['type'] as String,
    title: json['title'] == null ? null : json['title'] as String,
    status: json['status'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'type': ?type,
    'title': ?title,
    'status': status,
  };
}

final class ValidationProblemDetails {
  const ValidationProblemDetails({
    this.type,
    this.title,
    required this.status,
    required this.errors,
  });

  final String? type;
  final String? title;
  final int status;
  final Map<String, List<String>> errors;

  factory ValidationProblemDetails.fromJson(ApiJson json) =>
      ValidationProblemDetails(
        type: json['type'] == null ? null : json['type'] as String,
        title: json['title'] == null ? null : json['title'] as String,
        status: json['status'] as int,
        errors: (json['errors'] as ApiJson).map(
          (key, value) => MapEntry(
            key,
            (value as List).map((item) => item as String).toList(),
          ),
        ),
      );

  ApiJson toJson({bool forRequest = false}) => {
    'type': ?type,
    'title': ?title,
    'status': status,
    'errors': errors,
  };
}

final class Session {
  const Session({
    required this.email,
    required this.userId,
    required this.tokenType,
    required this.accessToken,
    required this.expiresIn,
  });

  final Email email;
  final String userId;
  final SessionTokenType tokenType;
  final String accessToken;
  final int expiresIn;

  factory Session.fromJson(ApiJson json) => Session(
    email: json['email'] as String,
    userId: json['userId'] as String,
    tokenType: SessionTokenType.fromJson(json['tokenType']),
    accessToken: json['accessToken'] as String,
    expiresIn: json['expiresIn'] as int,
  );

  ApiJson toJson({bool forRequest = false}) => {
    'email': email,
    'userId': userId,
    'tokenType': tokenType.wireValue,
    'accessToken': accessToken,
    'expiresIn': expiresIn,
  };
}

/// Uses the caller's Dio configuration for its base URL, credentials and timeouts.
class OurMoneyApi {
  OurMoneyApi(this._dio);

  final Dio _dio;

  Future<String> checkHealth() async {
    final response = await _dio.request<Object?>(
      '/health',

      options: Options(method: 'GET', responseType: ResponseType.plain),
    );
    return response.data as String;
  }

  Future<AuthOptions> authOptions() async {
    final response = await _dio.request<Object?>(
      '/api/v1/auth/options',

      options: Options(method: 'GET'),
    );
    return AuthOptions.fromJson(response.data as ApiJson);
  }

  Future<void> signUp({required EmailRequest body}) async {
    await _dio.request<Object?>(
      '/api/v1/auth/signup',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
  }

  Future<Session> logIn({required LoginRequest body}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/auth/login',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Session.fromJson(response.data as ApiJson);
  }

  Future<EmailRequest> previewVerification({
    required VerificationToken body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/auth/verify-email/preview',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return EmailRequest.fromJson(response.data as ApiJson);
  }

  Future<Session> verifyEmail({required VerifyEmailRequest body}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/auth/verify-email',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Session.fromJson(response.data as ApiJson);
  }

  Future<void> resendVerification({required EmailRequest body}) async {
    await _dio.request<Object?>(
      '/api/v1/auth/resend-verification',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
  }

  Future<void> forgotPassword({required EmailRequest body}) async {
    await _dio.request<Object?>(
      '/api/v1/auth/forgot-password',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
  }

  Future<void> resetPassword({required ResetRequest body}) async {
    await _dio.request<Object?>(
      '/api/v1/auth/reset-password',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
  }

  Future<Session> google({required GoogleRequest body}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/auth/google',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Session.fromJson(response.data as ApiJson);
  }

  Future<Session> reauthenticateGoogle({
    required GoogleReauthRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/auth/google/reauth',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Session.fromJson(response.data as ApiJson);
  }

  Future<Session> refresh() async {
    final response = await _dio.request<Object?>(
      '/api/v1/auth/refresh',

      options: Options(method: 'POST'),
    );
    return Session.fromJson(response.data as ApiJson);
  }

  Future<void> logout() async {
    await _dio.request<Object?>(
      '/api/v1/auth/logout',

      options: Options(method: 'POST'),
    );
  }

  Future<List<String>> listIconPacks() async {
    final response = await _dio.request<Object?>(
      '/api/v1/icon-packs',

      options: Options(method: 'GET'),
    );
    return (response.data as List).map((item) => item as String).toList();
  }

  Future<List<Wallet>> listWallets({String? asOf}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/wallets',

      queryParameters: {'asOf': ?asOf},
      options: Options(method: 'GET'),
    );
    return (response.data as List)
        .map((item) => Wallet.fromJson(item as ApiJson))
        .toList();
  }

  Future<Wallet> createWallet({required CreateWalletRequest body}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/wallets',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Wallet.fromJson(response.data as ApiJson);
  }

  Future<Wallet> getWallet({required String id, String? asOf}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/wallets/${Uri.encodeComponent(id)}',

      queryParameters: {'asOf': ?asOf},
      options: Options(method: 'GET'),
    );
    return Wallet.fromJson(response.data as ApiJson);
  }

  Future<Wallet> updateWallet({
    required String id,
    required UpdateWalletRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/wallets/${Uri.encodeComponent(id)}',
      data: body.toJson(forRequest: true),

      options: Options(method: 'PUT'),
    );
    return Wallet.fromJson(response.data as ApiJson);
  }

  Future<void> deleteWallet({required String id}) async {
    await _dio.request<Object?>(
      '/api/v1/wallets/${Uri.encodeComponent(id)}',

      options: Options(method: 'DELETE'),
    );
  }

  Future<List<Category>> listCategories({bool? includeDebt}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/categories',

      queryParameters: {'includeDebt': ?includeDebt},
      options: Options(method: 'GET'),
    );
    return (response.data as List)
        .map((item) => Category.fromJson(item as ApiJson))
        .toList();
  }

  Future<Category> createCategory({required CreateCategoryRequest body}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/categories',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Category.fromJson(response.data as ApiJson);
  }

  Future<void> arrangeCategories({
    required CategoryArrangementRequest body,
  }) async {
    await _dio.request<Object?>(
      '/api/v1/categories/order',
      data: body.toJson(forRequest: true),

      options: Options(method: 'PUT'),
    );
  }

  Future<Category> getCategory({required String id}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/categories/${Uri.encodeComponent(id)}',

      options: Options(method: 'GET'),
    );
    return Category.fromJson(response.data as ApiJson);
  }

  Future<Category> updateCategory({
    required String id,
    required UpdateCategoryRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/categories/${Uri.encodeComponent(id)}',
      data: body.toJson(forRequest: true),

      options: Options(method: 'PUT'),
    );
    return Category.fromJson(response.data as ApiJson);
  }

  Future<void> deleteCategory({required String id}) async {
    await _dio.request<Object?>(
      '/api/v1/categories/${Uri.encodeComponent(id)}',

      options: Options(method: 'DELETE'),
    );
  }

  Future<CategoryImpact> getCategoryImpact({required String id}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/categories/${Uri.encodeComponent(id)}/impact',

      options: Options(method: 'GET'),
    );
    return CategoryImpact.fromJson(response.data as ApiJson);
  }

  Future<void> mergeCategory({
    required String id,
    required MergeCategoryRequest body,
  }) async {
    await _dio.request<Object?>(
      '/api/v1/categories/${Uri.encodeComponent(id)}/merge',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
  }

  Future<Transaction> createTransfer({required TransferRequest body}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/transfers',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Transaction.fromJson(response.data as ApiJson);
  }

  Future<Transaction> adjustBalance({
    required String id,
    required BalanceRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/wallets/${Uri.encodeComponent(id)}/adjust-balance',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Transaction.fromJson(response.data as ApiJson);
  }

  Future<List<ParticipantChoice>> listTransactionParticipants() async {
    final response = await _dio.request<Object?>(
      '/api/v1/transactions/participants',

      options: Options(method: 'GET'),
    );
    return (response.data as List)
        .map((item) => ParticipantChoice.fromJson(item as ApiJson))
        .toList();
  }

  Future<TransactionImpact> getTransactionImpact({
    required String id,
    bool? deleting,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/transactions/${Uri.encodeComponent(id)}/impact',

      queryParameters: {'deleting': ?deleting},
      options: Options(method: 'GET'),
    );
    return TransactionImpact.fromJson(response.data as ApiJson);
  }

  Future<List<MoneyEvent>> listEvents() async {
    final response = await _dio.request<Object?>(
      '/api/v1/events',

      options: Options(method: 'GET'),
    );
    return (response.data as List)
        .map((item) => MoneyEvent.fromJson(item as ApiJson))
        .toList();
  }

  Future<MoneyEvent> createEvent({required EventRequest body}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/events',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return MoneyEvent.fromJson(response.data as ApiJson);
  }

  Future<MoneyEvent> getEvent({required String id}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/events/${Uri.encodeComponent(id)}',

      options: Options(method: 'GET'),
    );
    return MoneyEvent.fromJson(response.data as ApiJson);
  }

  Future<MoneyEvent> updateEvent({
    required String id,
    required EventRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/events/${Uri.encodeComponent(id)}',
      data: body.toJson(forRequest: true),

      options: Options(method: 'PUT'),
    );
    return MoneyEvent.fromJson(response.data as ApiJson);
  }

  Future<void> deleteEvent({required String id}) async {
    await _dio.request<Object?>(
      '/api/v1/events/${Uri.encodeComponent(id)}',

      options: Options(method: 'DELETE'),
    );
  }

  Future<ReferenceImpact> getEventImpact({required String id}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/events/${Uri.encodeComponent(id)}/impact',

      options: Options(method: 'GET'),
    );
    return ReferenceImpact.fromJson(response.data as ApiJson);
  }

  Future<List<Participant>> listParticipants() async {
    final response = await _dio.request<Object?>(
      '/api/v1/participants',

      options: Options(method: 'GET'),
    );
    return (response.data as List)
        .map((item) => Participant.fromJson(item as ApiJson))
        .toList();
  }

  Future<Participant> createParticipant({
    required CreateParticipantRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/participants',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Participant.fromJson(response.data as ApiJson);
  }

  Future<Participant> getParticipant({required String id}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/participants/${Uri.encodeComponent(id)}',

      options: Options(method: 'GET'),
    );
    return Participant.fromJson(response.data as ApiJson);
  }

  Future<Participant> updateParticipant({
    required String id,
    required RenameParticipantRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/participants/${Uri.encodeComponent(id)}',
      data: body.toJson(forRequest: true),

      options: Options(method: 'PUT'),
    );
    return Participant.fromJson(response.data as ApiJson);
  }

  Future<void> deleteParticipant({required String id}) async {
    await _dio.request<Object?>(
      '/api/v1/participants/${Uri.encodeComponent(id)}',

      options: Options(method: 'DELETE'),
    );
  }

  Future<ReferenceImpact> getParticipantImpact({required String id}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/participants/${Uri.encodeComponent(id)}/impact',

      options: Options(method: 'GET'),
    );
    return ReferenceImpact.fromJson(response.data as ApiJson);
  }

  Future<List<Transaction>> listTransactions({
    String? from,
    String? to,
    String? walletId,
    bool? respectWalletExclusions,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/transactions',

      queryParameters: {
        'from': ?from,
        'to': ?to,
        'walletId': ?walletId,
        'respectWalletExclusions': ?respectWalletExclusions,
      },
      options: Options(method: 'GET'),
    );
    return (response.data as List)
        .map((item) => Transaction.fromJson(item as ApiJson))
        .toList();
  }

  Future<Transaction> createTransaction({
    required TransactionRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/transactions',
      data: body.toJson(forRequest: true),

      options: Options(method: 'POST'),
    );
    return Transaction.fromJson(response.data as ApiJson);
  }

  Future<Transaction> getTransaction({required String id}) async {
    final response = await _dio.request<Object?>(
      '/api/v1/transactions/${Uri.encodeComponent(id)}',

      options: Options(method: 'GET'),
    );
    return Transaction.fromJson(response.data as ApiJson);
  }

  Future<Transaction> updateTransaction({
    required String id,
    required TransactionRequest body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/transactions/${Uri.encodeComponent(id)}',
      data: body.toJson(forRequest: true),

      options: Options(method: 'PUT'),
    );
    return Transaction.fromJson(response.data as ApiJson);
  }

  Future<void> deleteTransaction({
    required String id,
    bool? applyToPair,
  }) async {
    await _dio.request<Object?>(
      '/api/v1/transactions/${Uri.encodeComponent(id)}',

      queryParameters: {'applyToPair': ?applyToPair},
      options: Options(method: 'DELETE'),
    );
  }

  Future<Report> getReport({
    GetReportPeriod? period,
    String? anchor,
    String? asOf,
    String? from,
    String? to,
    String? walletId,
    Currency? currency,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/reports',

      queryParameters: {
        'period': ?period?.wireValue,
        'anchor': ?anchor,
        'asOf': ?asOf,
        'from': ?from,
        'to': ?to,
        'walletId': ?walletId,
        'currency': ?currency,
      },
      options: Options(method: 'GET'),
    );
    return Report.fromJson(response.data as ApiJson);
  }

  Future<DebtBalances> getDebtBalances() async {
    final response = await _dio.request<Object?>(
      '/api/v1/reports/debts',

      options: Options(method: 'GET'),
    );
    return DebtBalances.fromJson(response.data as ApiJson);
  }

  Future<ReportSettings> getReportSettings() async {
    final response = await _dio.request<Object?>(
      '/api/v1/reports/settings',

      options: Options(method: 'GET'),
    );
    return ReportSettings.fromJson(response.data as ApiJson);
  }

  Future<ReportSettings> updateReportSettings({
    required ReportSettings body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/reports/settings',
      data: body.toJson(forRequest: true),

      options: Options(method: 'PUT'),
    );
    return ReportSettings.fromJson(response.data as ApiJson);
  }

  Future<SyncPushResult> pushSync({
    required int xAppVersion,
    required String idempotencyKey,
    required SyncPush body,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/sync/push',
      data: body.toJson(forRequest: true),

      options: Options(
        method: 'POST',
        headers: {
          'X-App-Version': xAppVersion,
          'Idempotency-Key': idempotencyKey,
        },
      ),
    );
    return SyncPushResult.fromJson(response.data as ApiJson);
  }

  Future<SyncSnapshot> pullSync({
    required int xAppVersion,
    String? cursor,
  }) async {
    final response = await _dio.request<Object?>(
      '/api/v1/sync/pull',

      queryParameters: {'cursor': ?cursor},
      options: Options(method: 'GET', headers: {'X-App-Version': xAppVersion}),
    );
    return SyncSnapshot.fromJson(response.data as ApiJson);
  }
}
