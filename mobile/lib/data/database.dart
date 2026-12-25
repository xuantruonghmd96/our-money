import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// SQLite stores exact UTC microseconds as integers. Drift's default integer
/// DateTime mapping only stores seconds.
class UtcMicroseconds extends TypeConverter<DateTime, int> {
  const UtcMicroseconds();

  @override
  DateTime fromSql(int fromDb) =>
      DateTime.fromMicrosecondsSinceEpoch(fromDb, isUtc: true);

  @override
  int toSql(DateTime value) => value.microsecondsSinceEpoch;
}

@DriftDatabase(include: {'schema.drift'})
class MoneyDatabase extends _$MoneyDatabase {
  /// The account ID identifies the private SQLite file for that account.
  factory MoneyDatabase.forAccount(
    String accountId, {
    Directory? directory,
    QueryExecutor? executor,
  }) {
    final id = _normalizedAccountId(accountId);
    return MoneyDatabase._(
      executor ??
          driftDatabase(
            name: _fileName(id),
            native: directory == null
                ? null
                : DriftNativeOptions(
                    databaseDirectory: () async => directory,
                    tempDirectoryPath: () async => directory.path,
                  ),
          ),
      id,
    );
  }

  static String _normalizedAccountId(String accountId) {
    final id = accountId.toLowerCase();
    if (!isUuidV7(id)) {
      throw ArgumentError.value(accountId, 'accountId', 'Expected a UUIDv7');
    }
    return id;
  }

  static String _fileName(String id) => 'our_money_$id';

  /// Delete an account file and any SQLite sidecars after closing its database.
  static Future<void> deleteAccountFiles(
    String accountId,
    Directory directory,
  ) async {
    final id = _normalizedAccountId(accountId);
    final path = '${directory.path}/${_fileName(id)}.sqlite';
    for (final suffix in ['-wal', '-shm', '-journal', '']) {
      final file = File('$path$suffix');
      if (await file.exists()) await file.delete();
    }
  }

  MoneyDatabase._(super.executor, this._accountId);

  final String _accountId;

  String get accountId => _accountId;

  static final _accountIdPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  static bool isUuidV7(String id) => _accountIdPattern.hasMatch(id);

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => transaction(() async {
      await migrator.createAll();
      await into(localAccount).insert(
        LocalAccountCompanion.insert(
          slot: const Value(1),
          accountId: _accountId,
        ),
      );
    }),
    onUpgrade: (migrator, from, _) => transaction(() async {
      if (from == 1) {
        await migrator.createTable(syncState);
        await migrator.createTable(pendingEdits);
        await migrator.createTable(syncRejections);
      } else if (from == 2) {
        await migrator.addColumn(syncState, syncState.generation);
      }
      if (from < 4) {
        await migrator.addColumn(
          accountPreferences,
          accountPreferences.categoryOrderJson,
        );
        await migrator.addColumn(
          accountPreferences,
          accountPreferences.categoryArrangementJson,
        );
      }
      if (from < 5) {
        await migrator.addColumn(transactions, transactions.generatedNote);
      }
    }),
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
      final account = await select(localAccount).getSingleOrNull();
      if (account?.accountId != _accountId) {
        throw StateError('The ledger file does not belong to this account.');
      }
    },
  );
}
