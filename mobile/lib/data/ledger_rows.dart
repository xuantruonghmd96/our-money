import 'dart:convert';

import 'package:drift/drift.dart';

import '../api/client.g.dart';
import 'database.dart';

extension LedgerChange on SyncChange {
  (String id, String clientUpdatedAt, bool isDeleted) get identity =>
      switch (this) {
        SyncWalletChange(:final id, :final clientUpdatedAt, :final isDeleted) ||
        SyncCategoryChange(
          :final id,
          :final clientUpdatedAt,
          :final isDeleted,
        ) ||
        SyncCategorySettingChange(
          :final id,
          :final clientUpdatedAt,
          :final isDeleted,
        ) ||
        SyncCategoryWalletChange(
          :final id,
          :final clientUpdatedAt,
          :final isDeleted,
        ) ||
        SyncEventChange(:final id, :final clientUpdatedAt, :final isDeleted) ||
        SyncParticipantChange(
          :final id,
          :final clientUpdatedAt,
          :final isDeleted,
        ) ||
        SyncTransactionChange(
          :final id,
          :final clientUpdatedAt,
          :final isDeleted,
        ) ||
        SyncPreferencesChange(
          :final id,
          :final clientUpdatedAt,
          :final isDeleted,
        ) => (id, clientUpdatedAt, isDeleted),
      };

  DataClass toLedgerRow(String? ownerId, DateTime? updatedAt) {
    final (id, timestamp, isDeleted) = identity;
    final clientUpdatedAt = DateTime.parse(timestamp).toUtc();
    return switch (this) {
      SyncWalletChange(:final data) => WalletRow(
        id: id,
        ownerId: ownerId!,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        name: data.name,
        type: data.type.wireValue,
        currency: data.currency,
        creditLimitMinor: data.creditLimitMinor,
        icon: data.icon,
        isArchived: data.isArchived,
        excludeFromTotal: data.excludeFromTotal,
      ),
      SyncCategoryChange(:final data) => CategoryRow(
        id: id,
        ownerId: ownerId,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        type: data.type.wireValue,
        name: data.name,
        icon: data.icon,
        parentId: data.parentId,
        appliesToAllWallets: data.appliesToAllWallets,
        systemKey: data.systemKey,
        debtDirection: data.debtDirection?.wireValue,
      ),
      SyncCategorySettingChange(:final data) => CategorySettingRow(
        id: id,
        ownerId: ownerId!,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        categoryId: data.categoryId,
        hiddenFromCreation: data.hiddenFromCreation,
        restrictSystemWallets: data.restrictSystemWallets,
      ),
      SyncCategoryWalletChange(:final data) => CategoryWalletRow(
        id: id,
        ownerId: ownerId!,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        categoryId: data.categoryId,
        walletId: data.walletId,
      ),
      SyncEventChange(:final data) => EventRow(
        id: id,
        ownerId: ownerId!,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        name: data.name,
        icon: data.icon,
        startDate: data.startDate,
        endDate: data.endDate,
        note: data.note,
      ),
      SyncParticipantChange(:final data) => ParticipantRow(
        id: id,
        ownerId: ownerId!,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        name: data.name,
        avatar: data.avatar,
      ),
      SyncTransactionChange(:final data) => TransactionRow(
        id: id,
        ownerId: ownerId!,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        walletId: data.walletId,
        categoryId: data.categoryId,
        amountMinor: data.amountMinor,
        occurredAt: DateTime.parse(data.occurredAt).toUtc(),
        localDate: data.localDate,
        note: data.note,
        generatedNote: data.generatedNote?.wireValue,
        includeInReports: data.includeInReports,
        reportFlagOverridden: data.reportFlagOverridden,
        eventId: data.eventId,
        participantId: data.participantId,
        transferDestinationId: data.transferDestinationId,
        transferFeeId: data.transferFeeId,
        transferRate: data.transferRate,
        createdBy: data.createdBy,
        lastEditedBy: data.lastEditedBy,
      ),
      SyncPreferencesChange(:final data) => AccountPreferencesRow(
        id: id,
        clientUpdatedAt: clientUpdatedAt,
        updatedAt: updatedAt,
        isDeleted: isDeleted,
        baseCurrency: data.baseCurrency,
        weekStartsOn: data.weekStartsOn,
        language: data.language.wireValue,
        categoryOrderJson: data.categoryOrder == null
            ? null
            : jsonEncode(data.categoryOrder),
        categoryArrangementJson: data.categoryArrangement == null
            ? null
            : jsonEncode(data.categoryArrangement!.toJson()),
      ),
    };
  }
}

extension WriteLedgerRows on Batch {
  void upsertLedgerRow(MoneyDatabase db, DataClass row) {
    switch (row) {
      case WalletRow():
        _replaceFields(db.wallets, row);
      case CategoryRow():
        _replaceFields(db.categories, row);
      case CategorySettingRow():
        _replaceFields(db.userCategorySettings, row);
      case CategoryWalletRow():
        _replaceFields(db.categoryWallets, row);
      case EventRow():
        _replaceFields(db.events, row);
      case ParticipantRow():
        _replaceFields(db.participants, row);
      case TransactionRow():
        _replaceFields(db.transactions, row);
      case AccountPreferencesRow():
        _replaceFields(db.accountPreferences, row);
      default:
        throw ArgumentError('Not a ledger row');
    }
  }
}

extension on Batch {
  void _replaceFields<T extends Table, D>(
    TableInfo<T, D> table,
    Insertable<D> row,
  ) {
    final fields = RawValuesInsertable<D>(row.toColumns(false));
    insert(table, fields, onConflict: DoUpdate((_) => fields));
  }
}
