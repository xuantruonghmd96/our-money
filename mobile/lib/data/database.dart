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
  factory MoneyDatabase.forAccount(String accountId) {
    final id = accountId.toLowerCase();
    if (!_accountIdPattern.hasMatch(id)) {
      throw ArgumentError.value(accountId, 'accountId', 'Expected a UUID');
    }
    return MoneyDatabase(driftDatabase(name: 'our_money_$id'));
  }

  MoneyDatabase(super.executor);

  static final _accountIdPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
