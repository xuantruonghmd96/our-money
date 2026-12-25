import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/database.dart';

const _account = '01942abe-0000-7000-8000-000000000001';
const _wallet = '01942abe-0000-7000-8000-000000000002';
const _category = '01942abe-0000-7000-8000-000000000003';
const _transaction = '01942abe-0000-7000-8000-000000000004';
const _destination = '01942abe-0000-7000-8000-000000000005';
const _event = '01942abe-0000-7000-8000-000000000006';
const _participant = '01942abe-0000-7000-8000-000000000007';

void main() {
  test(
    'schema v1 persists exact values, references and complete tombstones',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'our-money-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/ledger.sqlite');
      final original = MoneyDatabase(NativeDatabase(file));
      final updated = DateTime.parse('2026-12-26T16:55:02.654321Z');
      final occurred = DateTime.parse('2026-12-24T21:06:07.123456Z');
      const amount = 9223372036854775807;
      const rate = '123456789012.1234567890123456';

      try {
        expect(original.schemaVersion, 1);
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
      } finally {
        await original.close();
      }

      final reopened = MoneyDatabase(NativeDatabase(file));
      addTearDown(reopened.close);
      expect(
        (await reopened.customSelect('PRAGMA user_version').getSingle()).data,
        {'user_version': 1},
      );
      expect(
        reopened.allTables.map((table) => table.actualTableName),
        unorderedEquals([
          'account_preferences',
          'categories',
          'category_wallets',
          'events',
          'participants',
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
            .having(
              (row) => row.excludeFromTotal,
              'exclude from total',
              isTrue,
            ),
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
    },
  );
}
