import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../api/client.g.dart';
import 'database.dart';
import 'ledger_rows.dart';
import 'transfer_rate.dart';

typedef CategorySnapshot = ({
  List<CategoryRow> categories,
  List<CategorySettingRow> settings,
  List<CategoryWalletRow> assignments,
  AccountPreferencesRow? preferences,
});

class LedgerSnapshot {
  LedgerSnapshot({
    required this.categories,
    required this.settings,
    required this.assignments,
    required this.wallets,
    required Map<String, TransactionRow> transactions,
    required this.events,
    required this.participants,
    required this.preferences,
  }) : transactions = {
         for (final row in transactions.values)
           row.id: _withLocalRate(row, transactions, wallets),
       };

  static TransactionRow _withLocalRate(
    TransactionRow source,
    Map<String, TransactionRow> transactions,
    Map<String, WalletRow> wallets,
  ) {
    final destination = transactions[source.transferDestinationId];
    final from = wallets[source.walletId];
    final to = wallets[destination?.walletId];
    if (source.isDeleted ||
        destination == null ||
        destination.isDeleted ||
        from == null ||
        to == null) {
      return source;
    }
    final rate = transferRate(
      from,
      source.amountMinor,
      to,
      destination.amountMinor,
    );
    return rate == null || rate == source.transferRate
        ? source
        : source.copyWith(transferRate: Value(rate));
  }

  final Map<String, CategoryRow> categories;
  final List<CategorySettingRow> settings;
  final List<CategoryWalletRow> assignments;
  final Map<String, WalletRow> wallets;
  final Map<String, TransactionRow> transactions;
  final Map<String, EventRow> events;
  final Map<String, ParticipantRow> participants;
  final AccountPreferencesRow? preferences;

  String get baseCurrency => preferences?.baseCurrency ?? 'VND';
  int get weekStartsOn => preferences?.weekStartsOn ?? 1;

  Iterable<TransactionRow> get visibleTransactions => transactions.values.where(
    (row) => !row.isDeleted && wallets[row.walletId]?.isDeleted == false,
  );

  String? liveParticipantId(String? id) =>
      participants[id]?.isDeleted == false ? id : null;

  CategorySnapshot get categorySnapshot => (
    categories: categories.values.where((row) => !row.isDeleted).toList(),
    settings: settings.where((row) => !row.isDeleted).toList(),
    assignments: assignments.where((row) => !row.isDeleted).toList(),
    preferences: preferences,
  );
}

typedef PendingSummary = ({int count, List<String?> walletNames});

class SyncStore {
  SyncStore(this._db);

  final MoneyDatabase _db;
  bool _writable = true;

  String get accountId => _db.accountId;

  void pauseWrites() => _writable = false;

  void resumeWrites() => _writable = true;

  Future<PendingSummary> pendingSummary() => _db.transaction(() async {
    final pending = await (_db.select(
      _db.pendingEdits,
    )..where((row) => row.awaitingPull.equals(false))).get();
    if (pending.isEmpty) return (count: 0, walletNames: <String?>[]);
    final walletIds = <String>{};
    for (final edit in pending) {
      final change = SyncChange.fromJson(jsonDecode(edit.payload) as ApiJson);
      final walletId = switch (change) {
        SyncWalletChange(:final id) => id,
        SyncCategoryWalletChange(:final data) => data.walletId,
        SyncTransactionChange(:final data) => data.walletId,
        _ => null,
      };
      if (walletId != null) walletIds.add(walletId);
    }
    if (pending.any((edit) => edit.entity == 'transaction')) {
      final sources = _db.selectOnly(_db.transactions).join([
        innerJoin(
          _db.pendingEdits,
          _db.pendingEdits.recordId.equalsExp(_db.transactions.id) &
              _db.pendingEdits.entity.equals('transaction') &
              _db.pendingEdits.awaitingPull.equals(false),
          useColumns: false,
        ),
      ])..addColumns([_db.transactions.walletId]);
      for (final row in await sources.get()) {
        walletIds.add(row.read(_db.transactions.walletId)!);
      }
    }
    final wallets = await _readRows(_db.wallets, 'wallet', (row) => row.id);
    final names = {for (final wallet in wallets) wallet.id: wallet.name};
    return (
      count: pending.length,
      walletNames: [for (final id in walletIds) names[id]],
    );
  });

  Stream<LedgerSnapshot> watchLedger() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {
          _db.wallets,
          _db.categories,
          _db.userCategorySettings,
          _db.categoryWallets,
          _db.transactions,
          _db.events,
          _db.participants,
          _db.accountPreferences,
          _db.pendingEdits,
        },
      )
      .watch()
      .asyncMap((_) => _db.transaction(_readLedger));

  Future<LedgerSnapshot> _readLedger() async => LedgerSnapshot(
    categories: {
      for (final row in await _readRows(
        _db.categories,
        'category',
        (row) => row.id,
      ))
        row.id: row,
    },
    settings: (await _readRows(
      _db.userCategorySettings,
      'categorySetting',
      (row) => row.id,
    )).toList(),
    assignments: (await _readRows(
      _db.categoryWallets,
      'categoryWallet',
      (row) => row.id,
    )).toList(),
    wallets: {
      for (final row in await _readRows(_db.wallets, 'wallet', (row) => row.id))
        row.id: row,
    },
    transactions: {
      for (final row in await _readRows(
        _db.transactions,
        'transaction',
        (row) => row.id,
      ))
        row.id: row,
    },
    events: {
      for (final row in await _readRows(_db.events, 'event', (row) => row.id))
        row.id: row,
    },
    participants: {
      for (final row in await _readRows(
        _db.participants,
        'participant',
        (row) => row.id,
      ))
        row.id: row,
    },
    preferences: (await _readRows(
      _db.accountPreferences,
      'preferences',
      (row) => row.id,
    )).singleOrNull,
  );

  Future<PendingEditRow?> _pending(String entity, String id) =>
      (_db.select(_db.pendingEdits)..where(
            (table) => table.entity.equals(entity) & table.recordId.equals(id),
          ))
          .getSingleOrNull();

  Future<SyncTransaction?> pendingTransaction(String id) async {
    final row = await _pending('transaction', id);
    if (row == null || row.awaitingPull) return null;
    return (SyncChange.fromJson(
      jsonDecode(row.payload) as ApiJson,
    ) as SyncTransactionChange).data;
  }

  Future<T> writeLedger<T>(
    Future<(T, List<SyncChange>)> Function(LedgerSnapshot) prepare,
  ) => _db.transaction(() async {
    final (result, changes) = await prepare(await _readLedger());
    await saveEdits(changes);
    return result;
  });

  Stream<CategorySnapshot> watchCategories() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {
          _db.categories,
          _db.userCategorySettings,
          _db.categoryWallets,
          _db.accountPreferences,
          _db.pendingEdits,
        },
      )
      .watch()
      .asyncMap(
        (_) => _db.transaction(
          () async => (
            categories: (await _readRows(
              _db.categories,
              'category',
              (row) => row.id,
            )).where((row) => !row.isDeleted).toList(),
            settings: (await _readRows(
              _db.userCategorySettings,
              'categorySetting',
              (row) => row.id,
            )).where((row) => !row.isDeleted).toList(),
            assignments: (await _readRows(
              _db.categoryWallets,
              'categoryWallet',
              (row) => row.id,
            )).where((row) => !row.isDeleted).toList(),
            preferences: (await _readRows(
              _db.accountPreferences,
              'preferences',
              (row) => row.id,
            )).singleOrNull,
          ),
        ),
      );

  Future<void> saveCategoryArrangement(
    CategoryArrangementRequest request,
  ) => _db.transaction(() async {
    final preferences = (await _readRows(
      _db.accountPreferences,
      'preferences',
      (row) => row.id,
    )).single;
    final confirmed = await _db.select(_db.accountPreferences).getSingle();
    final pending = await _pending('preferences', _db.accountId);
    final pendingData = pending == null
        ? null
        : SyncPreferencesChange.fromJson(jsonDecode(pending.payload) as ApiJson)
              .data;
    final previous = preferences.categoryArrangement;
    final ids = {...request.orderedIds, ...?previous?.orderedIds};
    final moves = {
      for (final move in previous?.parentChanges ?? <CategoryParentChange>[])
        move.categoryId: move,
      for (final move in request.parentChanges) move.categoryId: move,
    };
    final now = DateTime.now().toUtc();
    final time = now.isAfter(preferences.clientUpdatedAt)
        ? now
        : preferences.clientUpdatedAt.add(const Duration(microseconds: 1));
    await saveEdits([
      SyncPreferencesChange(
        id: _db.accountId,
        clientUpdatedAt: time.toIso8601String(),
        isDeleted: false,
        data: SyncPreferences(
          baseCurrency: preferences.baseCurrency,
          weekStartsOn: preferences.weekStartsOn,
          language: SyncPreferencesLanguage.fromJson(preferences.language),
          categoryOrder: confirmed.categoryOrder,
          applyReportingSettings: pendingData?.applyReportingSettings,
          categoryArrangement: CategoryArrangementRequest(
            orderedIds: ids.toList(),
            parentChanges: moves.values.toList(),
          ),
        ),
      ),
    ]);
  });

  Future<void> saveEdits(List<SyncChange> changes) => _db.transaction(() async {
    if (!_writable) throw Exception('Ledger edits are paused.');
    for (final change in changes) {
      final (id, _, _) = change.identity;
      _checkScope(
        change,
        change is SyncPreferencesChange ? null : _db.accountId,
      );
      // The revision of an in-flight edit must never identify a later edit.
      await (_db.delete(_db.pendingEdits)..where(
            (row) => row.entity.equals(change.entity) & row.recordId.equals(id),
          ))
          .go();
      await _db
          .into(_db.pendingEdits)
          .insert(
            PendingEditsCompanion.insert(
              entity: change.entity,
              recordId: id,
              payload: jsonEncode(change.toJson()),
            ),
          );
    }
  });

  /// Reads visible ledger rows with their pending local versions.
  /// Deleted wallets and their history remain in storage for sync.
  Stream<List<T>> watchRows<T extends DataClass>(
    TableInfo<Table, T> table,
    String Function(T) rowId,
  ) {
    final entity = switch (table.actualTableName) {
      'wallets' => 'wallet',
      'categories' => 'category',
      'user_category_settings' => 'categorySetting',
      'category_wallets' => 'categoryWallet',
      'events' => 'event',
      'participants' => 'participant',
      'transactions' => 'transaction',
      'account_preferences' => 'preferences',
      _ => throw ArgumentError('Expected a synced table'),
    };
    final checksWallets = entity == 'transaction';
    return _db
        .customSelect(
          'SELECT ?',
          variables: [Variable.withString(entity)],
          readsFrom: {table, _db.pendingEdits, if (checksWallets) _db.wallets},
        )
        .watch()
        .asyncMap(
          (_) => _db.transaction(() async {
            final rows = await _readRows(table, entity, rowId);
            final visibleWalletIds = checksWallets
                ? {
                    for (final wallet in await _readRows(
                      _db.wallets,
                      'wallet',
                      (wallet) => wallet.id,
                    ))
                      if (!wallet.isDeleted) wallet.id,
                  }
                : const <String>{};
            return rows
                .where(
                  (row) => switch (row) {
                    TransactionRow(:final isDeleted, :final walletId) =>
                      !isDeleted && visibleWalletIds.contains(walletId),
                    WalletRow(:final isDeleted) ||
                    CategoryRow(:final isDeleted) ||
                    CategorySettingRow(:final isDeleted) ||
                    CategoryWalletRow(:final isDeleted) ||
                    EventRow(:final isDeleted) ||
                    ParticipantRow(:final isDeleted) ||
                    AccountPreferencesRow(:final isDeleted) => !isDeleted,
                    _ => false,
                  },
                )
                .toList();
          }),
        );
  }

  Future<Iterable<T>> _readRows<T extends DataClass>(
    TableInfo<Table, T> table,
    String entity,
    String Function(T) rowId,
  ) async {
    final confirmed = await _db.select(table).get();
    final rows = {for (final row in confirmed) rowId(row): row};
    final pending = await (_db.select(
      _db.pendingEdits,
    )..where((row) => row.entity.equals(entity))).get();
    for (final edit in pending) {
      final change = SyncChange.fromJson(jsonDecode(edit.payload) as ApiJson);
      rows[edit.recordId] = change.toLedgerRow(_db.accountId, null) as T;
    }
    return rows.values;
  }

  Stream<SyncRejection?> watchRejection() =>
      (_db.select(_db.syncRejections)
            ..orderBy([(row) => OrderingTerm.asc(row.id)])
            ..limit(1))
          .watchSingleOrNull();

  Future<void> dismissRejection(int id) =>
      (_db.delete(_db.syncRejections)..where((row) => row.id.equals(id))).go();

  Future<DateTime?> readCursor() async =>
      (await _db.select(_db.syncState).getSingleOrNull())?.cursor;

  Future<SyncPullRequest> beginPull({required bool full}) =>
      _db.transaction(() async {
        final state = await _db.select(_db.syncState).getSingleOrNull();
        final generation = (state?.generation ?? 0) + 1;
        await _db
            .into(_db.syncState)
            .insertOnConflictUpdate(
              SyncStateCompanion(
                slot: const Value(1),
                generation: Value(generation),
              ),
            );
        return SyncPullRequest._(
          cursor: full ? null : state?.cursor,
          generation: generation,
          full: full,
        );
      });

  Future<StoredPush?> nextPush() => _db.transaction(() async {
    final state = await _db.select(_db.syncState).getSingleOrNull();
    if (state?.batchKey case final key?) {
      return StoredPush._decode(key, state!.batchBody!);
    }

    final edits =
        await (_db.select(_db.pendingEdits)
              ..where((row) => row.awaitingPull.equals(false))
              ..orderBy([(row) => OrderingTerm.asc(row.revision)]))
            .get();
    if (edits.isEmpty) return null;

    final push = StoredPush._(const Uuid().v7(), [
      for (final edit in edits)
        (
          revision: edit.revision,
          change: SyncChange.fromJson(jsonDecode(edit.payload) as ApiJson),
        ),
    ]);
    await _db
        .into(_db.syncState)
        .insertOnConflictUpdate(
          SyncStateCompanion(
            slot: const Value(1),
            batchKey: Value(push.key),
            batchBody: Value(push.encode()),
          ),
        );
    return push;
  });

  Future<void> completePush(StoredPush push, SyncPushResult response) async {
    if (response.results.length != push._edits.length) {
      throw const FormatException('Incomplete sync push response');
    }
    for (final (index, result) in response.results.indexed) {
      final (id, _, _) = push._edits[index].change.identity;
      if (result.index != index || result.id != id) {
        throw const FormatException('Mismatched sync push response');
      }
    }

    await _db.transaction(() async {
      final state = await _db.select(_db.syncState).getSingleOrNull();
      if (state == null || state.batchKey != push.key) return;

      for (final (index, result) in response.results.indexed) {
        final edit = push._edits[index];
        if (result.status == SyncResultStatus.rejected) {
          await _recordRejection(push, edit.change, result);
          await (_db.delete(
            _db.pendingEdits,
          )..where((row) => row.revision.equals(edit.revision))).go();
        } else {
          await (_db.update(_db.pendingEdits)
                ..where((row) => row.revision.equals(edit.revision)))
              .write(const PendingEditsCompanion(awaitingPull: Value(true)));
        }
      }
      await _db
          .update(_db.syncState)
          .write(
            SyncStateCompanion(
              batchKey: const Value(null),
              batchBody: const Value(null),
              generation: Value(state.generation + 1),
            ),
          );
    });
  }

  Future<bool> applySnapshot(SyncSnapshot snapshot, SyncPullRequest pull) =>
      _db.transaction(() async {
        final state = await _db.select(_db.syncState).getSingleOrNull();
        if ((state?.generation ?? 0) != pull.generation) return false;

        DateTime? latest;
        final live = <DataClass>[];
        final deleted = <DataClass>[];

        for (final row in snapshot.rows) {
          _checkScope(row.change, row.ownerId);
          final stamp = DateTime.parse(row.updatedAt).toUtc();
          if (latest == null || stamp.isAfter(latest)) latest = stamp;

          final localRow = row.change.toLedgerRow(row.ownerId, stamp);
          final (_, _, isDeleted) = row.change.identity;
          (isDeleted ? deleted : live).add(localRow);
        }
        if (pull.cursor == null &&
            live.whereType<AccountPreferencesRow>().length != 1) {
          throw const FormatException(
            'Full snapshot must include account preferences',
          );
        }

        if (pull.full) {
          await _db.batch((batch) {
            batch.deleteAll(_db.transactions);
            batch.deleteAll(_db.categoryWallets);
            batch.deleteAll(_db.userCategorySettings);
            batch.deleteAll(_db.categories);
            batch.deleteAll(_db.wallets);
            batch.deleteAll(_db.events);
            batch.deleteAll(_db.participants);
            batch.deleteAll(_db.accountPreferences);
          });
        }

        await _db.batch((batch) {
          // A snapshot can move a unique transfer reference between rows.
          if (!pull.full) {
            for (final row in snapshot.rows) {
              if (row.change case SyncTransactionChange(:final id)) {
                batch.update(
                  _db.transactions,
                  const TransactionsCompanion(
                    transferDestinationId: Value(null),
                    transferFeeId: Value(null),
                  ),
                  where: (table) => table.id.equals(id),
                );
              }
            }
          }
          // Release the partial unique indexes before inserting replacement settings
          // and wallet assignments. Foreign keys are checked at commit.
          for (final row in deleted) {
            batch.upsertLedgerRow(_db, row);
          }
          for (final row in live) {
            batch.upsertLedgerRow(_db, row);
          }
        });

        await (_db.delete(
          _db.pendingEdits,
        )..where((row) => row.awaitingPull.equals(true))).go();
        await _db
            .into(_db.syncState)
            .insertOnConflictUpdate(
              SyncStateCompanion(
                slot: const Value(1),
                cursor: Value(latest ?? state?.cursor),
                generation: Value(pull.generation + 1),
              ),
            );
        return true;
      });

  void _checkScope(SyncChange change, String? owner) {
    final (id, timestamp, _) = change.identity;
    final validOwner = switch (change) {
      SyncPreferencesChange(:final isDeleted) =>
        owner == null && id == _db.accountId && !isDeleted,
      SyncCategoryChange(:final data) when data.systemKey != null =>
        owner == null,
      _ => owner == _db.accountId,
    };
    if (!MoneyDatabase.isUuidV7(id) ||
        !validOwner ||
        !DateTime.parse(timestamp).isUtc) {
      throw const FormatException('Invalid sync row identity');
    }
  }

  Future<void> _recordRejection(
    StoredPush push,
    SyncChange change,
    SyncResult result,
  ) async {
    final transaction = change is SyncTransactionChange ? change.data : null;
    final walletId = result.walletId ?? transaction?.walletId;
    final wallet = switch (change) {
      SyncWalletChange(:final data) => (data.name, data.currency),
      _ when walletId != null => await _findSubmittedWallet(push, walletId),
      _ => null,
    };
    await _db
        .into(_db.syncRejections)
        .insert(
          SyncRejectionsCompanion(
            reason: Value(result.reason?.wireValue),
            amountMinor: Value(result.amountMinor ?? transaction?.amountMinor),
            localDate: Value(result.localDate ?? transaction?.localDate),
            wallet: Value(wallet?.$1 ?? walletId),
            currency: Value(wallet?.$2),
          ),
        );
  }

  Future<(String, String)?> _findSubmittedWallet(
    StoredPush push,
    String walletId,
  ) async {
    for (final edit in push._edits) {
      if (edit.change case SyncWalletChange(:final id, :final data)
          when id == walletId) {
        return (data.name, data.currency);
      }
    }
    final pending =
        await (_db.select(_db.pendingEdits)..where(
              (row) =>
                  row.entity.equals('wallet') & row.recordId.equals(walletId),
            ))
            .getSingleOrNull();
    if (pending != null) {
      final wallet = SyncWalletChange.fromJson(
        jsonDecode(pending.payload) as ApiJson,
      );
      return (wallet.data.name, wallet.data.currency);
    }
    final wallet = await (_db.select(
      _db.wallets,
    )..where((row) => row.id.equals(walletId))).getSingleOrNull();
    return wallet == null ? null : (wallet.name, wallet.currency);
  }
}

extension CategoryPreferences on AccountPreferencesRow {
  List<String> get categoryOrder =>
      (jsonDecode(categoryOrderJson ?? '[]') as List).cast<String>();

  CategoryArrangementRequest? get categoryArrangement =>
      categoryArrangementJson == null
      ? null
      : CategoryArrangementRequest.fromJson(
          jsonDecode(categoryArrangementJson!) as ApiJson,
        );
}

class SyncPullRequest {
  const SyncPullRequest._({
    required this.cursor,
    required this.generation,
    required this.full,
  });

  final DateTime? cursor;
  final int generation;
  final bool full;
}

typedef _SubmittedEdit = ({int revision, SyncChange change});

class StoredPush {
  const StoredPush._(this.key, this._edits);

  final String key;
  final List<_SubmittedEdit> _edits;

  SyncPush get body =>
      SyncPush(changes: [for (final edit in _edits) edit.change]);

  String encode() => jsonEncode([
    for (final edit in _edits)
      {
        'revision': edit.revision,
        'change': edit.change.toJson(forRequest: true),
      },
  ]);

  factory StoredPush._decode(String key, String value) => StoredPush._(key, [
    for (final edit in jsonDecode(value) as List<dynamic>)
      (
        revision: edit['revision'] as int,
        change: SyncChange.fromJson(edit['change'] as ApiJson),
      ),
  ]);
}
