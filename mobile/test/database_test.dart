import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/database.dart';

const _account = '01942abe-0000-7000-8000-000000000001';
const _wallet = '01942abe-0000-7000-8000-000000000002';
const _category = '01942abe-0000-7000-8000-000000000003';
const _transaction = '01942abe-0000-7000-8000-000000000004';
const _destination = '01942abe-0000-7000-8000-000000000005';
const _event = '01942abe-0000-7000-8000-000000000006';
const _participant = '01942abe-0000-7000-8000-000000000007';
const _otherAccount = '01942abe-0000-7000-8000-000000000008';
const _customCategory = '01942abe-0000-7000-8000-000000000009';
const _childCategory = '01942abe-0000-7000-8000-00000000000a';
const _uuidV4 = '01942abe-0000-4000-8000-000000000001';

final _instant = DateTime.utc(2026, 12, 25);
final _constraintViolation = isA<Exception>().having(
  (error) => error.toString(),
  'SQLite constraint error',
  contains('constraint failed'),
);

void main() {
  test(
    'account opener persists data in a separate file for each account',
    () async {
      final directory = await _temporaryDirectory();
      final first = MoneyDatabase.forAccount(_account, directory: directory);
      try {
        await first.into(first.wallets).insert(_walletRow());
      } finally {
        await first.close();
      }

      final second = MoneyDatabase.forAccount(
        _otherAccount,
        directory: directory,
      );
      try {
        expect(await second.select(second.wallets).get(), isEmpty);
        await second
            .into(second.wallets)
            .insert(_walletRow(ownerId: _otherAccount));
      } finally {
        await second.close();
      }

      final reopened = MoneyDatabase.forAccount(
        _account.toUpperCase(),
        directory: directory,
      );
      addTearDown(reopened.close);
      expect(
        (await reopened.select(reopened.wallets).getSingle()).ownerId,
        _account,
      );
      expect(
        directory.listSync().whereType<File>().map(
          (file) => file.uri.pathSegments.last,
        ),
        unorderedEquals([
          'our_money_$_account.sqlite',
          'our_money_$_otherAccount.sqlite',
        ]),
      );
    },
  );

  test(
    'account opener refuses a database file belonging to another account',
    () async {
      final directory = await _temporaryDirectory();
      final first = MoneyDatabase.forAccount(_account, directory: directory);
      try {
        await first.into(first.wallets).insert(_walletRow());
      } finally {
        await first.close();
      }
      await File('${directory.path}/our_money_$_account.sqlite')
          .copy('${directory.path}/our_money_$_otherAccount.sqlite');

      final misplaced = MoneyDatabase.forAccount(
        _otherAccount,
        directory: directory,
      );
      addTearDown(misplaced.close);
      await expectLater(
        misplaced.select(misplaced.wallets).get(),
        throwsA(
          isA<Exception>().having(
            (error) => error.toString(),
            'database ownership error',
            contains('The ledger file does not belong to this account.'),
          ),
        ),
      );
    },
  );

  test('account opener rejects IDs outside UUIDv7', () {
    for (final id in [
      'invalid-id',
      _uuidV4,
      _account.replaceFirst('-8000-', '-0000-'),
    ]) {
      expect(() => MoneyDatabase.forAccount(id), throwsArgumentError);
    }
  });

  test('synced rows reject invalid UUIDv7 IDs', () async {
    final database = await _openTestDatabase();

    for (final id in ['invalid-id', _uuidV4, '$_wallet\u0000extra']) {
      await expectLater(
        database.into(database.wallets).insert(_walletRow(id: id)),
        throwsA(_constraintViolation),
      );
    }
    expect(await database.select(database.wallets).get(), isEmpty);
  });

  test('a transaction cannot link a wallet using a different owner', () async {
    final database = await _openTestDatabase();
    await database.into(database.wallets).insert(_walletRow());
    await database
        .into(database.categories)
        .insert(_categoryRow(_category, systemKey: 'expense.other'));

    await expectLater(
      database.transaction(() async {
        await database
            .into(database.transactions)
            .insert(_transactionRow(ownerId: _otherAccount));
      }),
      throwsA(_constraintViolation),
    );
    expect(await database.select(database.transactions).get(), isEmpty);
    expect(
      (await database.select(database.wallets).getSingle()).ownerId,
      _account,
    );
  });

  test('a user category can have a private or shared parent', () async {
    final database = await _openTestDatabase();

    // The child may arrive before its parent in a snapshot.
    await database.transaction(() async {
      await database
          .into(database.categories)
          .insert(
            _categoryRow(
              _childCategory,
              ownerId: _account,
              parentId: _customCategory,
            ),
          );
      await database
          .into(database.categories)
          .insert(_categoryRow(_customCategory, ownerId: _account));
    });
    await database
        .into(database.categories)
        .insert(_categoryRow(_category, systemKey: 'expense.other'));
    await (database.update(database.categories)
          ..where((row) => row.id.equals(_childCategory)))
        .write(const CategoriesCompanion(parentId: Value(_category)));
    expect(await database.select(database.categories).get(), hasLength(3));
  });

  test('a shared category cannot have a private parent', () async {
    final database = await _openTestDatabase();

    await expectLater(
      database.transaction(() async {
        await database
            .into(database.categories)
            .insert(
              _categoryRow(
                _childCategory,
                systemKey: 'expense.other',
                parentId: _customCategory,
              ),
            );
        await database
            .into(database.categories)
            .insert(_categoryRow(_customCategory, ownerId: _account));
      }),
      throwsA(_constraintViolation),
    );
    expect(await database.select(database.categories).get(), isEmpty);
  });

  test('live transactions block category tombstones even in a deleted wallet', () async {
    final database = await _openTestDatabase();
    await database
        .into(database.wallets)
        .insert(_walletRow().copyWith(isDeleted: const Value(true)));
    await database
        .into(database.categories)
        .insert(_categoryRow(_category, ownerId: _account));
    await database.into(database.transactions).insert(_transactionRow());

    Future<int> deleteCategory() =>
        (database.update(database.categories)
              ..where((row) => row.id.equals(_category)))
            .write(const CategoriesCompanion(isDeleted: Value(true)));
    await expectLater(deleteCategory(), throwsA(_constraintViolation));
    expect(
      (await database.select(database.categories).getSingle()).isDeleted,
      isFalse,
    );

    // A pull may apply the category tombstone before the transaction tombstone.
    await database.transaction(() async {
      await deleteCategory();
      await (database.update(database.transactions)
            ..where((row) => row.id.equals(_transaction)))
          .write(const TransactionsCompanion(isDeleted: Value(true)));
    });
    final category = await database.select(database.categories).getSingle();
    final transaction = await database
        .select(database.transactions)
        .getSingle();
    expect(category.isDeleted, isTrue);
    expect(transaction.isDeleted, isTrue);
    expect(transaction.categoryId, _category);
  });

  test('a shared category cannot be soft deleted', () async {
    final database = await _openTestDatabase();
    await database
        .into(database.categories)
        .insert(_categoryRow(_category, systemKey: 'expense.other'));

    await expectLater(
      (database.update(database.categories)
            ..where((row) => row.id.equals(_category)))
          .write(const CategoriesCompanion(isDeleted: Value(true))),
      throwsA(_constraintViolation),
    );
  });

  test('schema v3 persists exact values, references and complete tombstones', () async {
    final directory = await _temporaryDirectory();
    final original = MoneyDatabase.forAccount(_account, directory: directory);
    final updated = DateTime.parse('2026-12-26T16:55:02.654321Z');
    final occurred = DateTime.parse('2026-12-24T21:06:07.123456Z');
    const amount = 9223372036854775807;
    const rate = '123456789012.1234567890123456';

    try {
      expect(original.schemaVersion, 5);
      await original.transaction(() async {
        // Deferred references allow the pulled rows to arrive in a different order.
        await original
            .into(original.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: _transaction,
                ownerId: _account,
                clientUpdatedAt: occurred,
                updatedAt: Value(updated),
                walletId: _wallet,
                categoryId: _category,
                amountMinor: amount,
                occurredAt: occurred,
                localDate: '2026-12-25',
                isDeleted: const Value(true),
                note: const Value('Giữ nguyên nội dung'),
                includeInReports: false,
                reportFlagOverridden: true,
                eventId: const Value(_event),
                participantId: const Value(_participant),
                transferDestinationId: const Value(_destination),
                transferRate: const Value(rate),
                createdBy: const Value(_account),
                lastEditedBy: const Value(_account),
              ),
            );
        await original
            .into(original.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: _destination,
                ownerId: _account,
                clientUpdatedAt: occurred,
                walletId: _wallet,
                categoryId: _category,
                amountMinor: 1,
                occurredAt: occurred,
                localDate: '2026-12-25',
                includeInReports: false,
                reportFlagOverridden: false,
              ),
            );
        await original
            .into(original.wallets)
            .insert(
              WalletsCompanion.insert(
                id: _wallet,
                ownerId: _account,
                clientUpdatedAt: occurred,
                name: 'Credit',
                type: 'credit',
                currency: 'VND',
                creditLimitMinor: const Value(amount),
                isArchived: true,
                excludeFromTotal: true,
              ),
            );
        await original
            .into(original.categories)
            .insert(
              CategoriesCompanion.insert(
                id: _category,
                clientUpdatedAt: occurred,
                type: 'expense',
                appliesToAllWallets: true,
                systemKey: const Value('expense.other'),
              ),
            );
        await original
            .into(original.events)
            .insert(
              EventsCompanion.insert(
                id: _event,
                ownerId: _account,
                clientUpdatedAt: occurred,
                name: 'Event',
                icon: 'basic.calendar',
                startDate: const Value('2026-12-25'),
              ),
            );
        await original
            .into(original.participants)
            .insert(
              ParticipantsCompanion.insert(
                id: _participant,
                ownerId: _account,
                clientUpdatedAt: occurred,
                name: 'Linh',
              ),
            );
        await original
            .into(original.accountPreferences)
            .insert(
              AccountPreferencesCompanion.insert(
                id: _account,
                clientUpdatedAt: occurred,
                baseCurrency: 'VND',
                weekStartsOn: 1,
                language: 'vi',
              ),
            );
      });
      // Reopen the saved ledger as a v3 file to exercise the v4 preference migration.
      await original.customStatement(
        'ALTER TABLE account_preferences DROP COLUMN category_order_json',
      );
      await original.customStatement(
        'ALTER TABLE account_preferences DROP COLUMN category_arrangement_json',
      );
      await original.customStatement(
        'ALTER TABLE transactions DROP COLUMN generated_note',
      );
      await original.customStatement('PRAGMA user_version = 3');
    } finally {
      await original.close();
    }

    final reopened = MoneyDatabase.forAccount(_account, directory: directory);
    addTearDown(reopened.close);
    expect(
      (await reopened.customSelect('PRAGMA user_version').getSingle()).data,
      {'user_version': 5},
    );
    expect(
      reopened.allTables.map((table) => table.actualTableName),
      unorderedEquals([
        'account_preferences',
        'categories',
        'category_wallets',
        'events',
        'local_account',
        'participants',
        'pending_edits',
        'sync_rejections',
        'sync_state',
        'transactions',
        'user_category_settings',
        'wallets',
      ]),
    );

    final tombstone = await (reopened.select(
      reopened.transactions,
    )..where((row) => row.id.equals(_transaction))).getSingle();
    expect(tombstone.amountMinor, amount);
    expect(tombstone.isDeleted, isTrue);
    expect(tombstone.ownerId, _account);
    expect(tombstone.updatedAt, updated);
    expect(tombstone.clientUpdatedAt, occurred);
    expect(tombstone.occurredAt, occurred);
    expect(tombstone.localDate, '2026-12-25');
    expect(tombstone.note, 'Giữ nguyên nội dung');
    expect(tombstone.transferDestinationId, _destination);
    expect(tombstone.transferRate, rate);
    expect(tombstone.createdBy, _account);
    expect(
      await reopened.select(reopened.wallets).getSingle(),
      isA<WalletRow>()
          .having(
            (row) => row.updatedAt,
            'server timestamp of a new row',
            isNull,
          )
          .having((row) => row.creditLimitMinor, 'credit limit', amount)
          .having((row) => row.excludeFromTotal, 'exclude from total', isTrue),
    );
    expect(
      (await reopened.select(reopened.categories).getSingle()).ownerId,
      isNull,
    );
    expect(
      (await reopened.select(reopened.accountPreferences).getSingle()).id,
      _account,
    );
    expect(
      await reopened.customSelect('PRAGMA foreign_key_check').get(),
      isEmpty,
    );
  });
}

Future<Directory> _temporaryDirectory() async {
  final directory = await Directory.systemTemp.createTemp('our-money-test-');
  addTearDown(() => directory.delete(recursive: true));
  return directory;
}

Future<MoneyDatabase> _openTestDatabase() async {
  final database = MoneyDatabase.forAccount(
    _account,
    directory: await _temporaryDirectory(),
  );
  addTearDown(database.close);
  return database;
}

WalletsCompanion _walletRow({String id = _wallet, String ownerId = _account}) =>
    WalletsCompanion.insert(
      id: id,
      ownerId: ownerId,
      clientUpdatedAt: _instant,
      name: 'Cash',
      type: 'regular',
      currency: 'VND',
      isArchived: false,
      excludeFromTotal: false,
    );

CategoriesCompanion _categoryRow(
  String id, {
  String? ownerId,
  String? systemKey,
  String? parentId,
}) => CategoriesCompanion.insert(
  id: id,
  ownerId: Value(ownerId),
  clientUpdatedAt: _instant,
  type: 'expense',
  name: Value(ownerId == null ? null : 'Custom category'),
  parentId: Value(parentId),
  appliesToAllWallets: true,
  systemKey: Value(systemKey),
);

TransactionsCompanion _transactionRow({String ownerId = _account}) =>
    TransactionsCompanion.insert(
      id: _transaction,
      ownerId: ownerId,
      clientUpdatedAt: _instant,
      walletId: _wallet,
      categoryId: _category,
      amountMinor: 1,
      occurredAt: _instant,
      localDate: '2026-12-25',
      includeInReports: true,
      reportFlagOverridden: false,
    );
