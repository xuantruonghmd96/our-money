import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/api/client.g.dart';
import 'package:our_money/data/database.dart';
import 'package:our_money/data/ledger_report.dart';
import 'package:our_money/data/ledger_service.dart';
import 'package:our_money/data/ledger_rows.dart';
import 'package:our_money/data/sync_store.dart';
import 'package:uuid/uuid.dart';

const _account = '01942abe-0000-7000-8000-000000000001';
const _now = '2026-01-20T02:00:00Z';
final _day = DateTime(2026, 1, 15, 9);
const _uuid = Uuid();

Object _fixture(String name) =>
    jsonDecode(File('../shared/fixtures/reports/$name.json').readAsStringSync())
        as Object;

BigInt _minor(Object? value) => BigInt.from(value! as int);

SyncRow _server(SyncChange change, {String? owner}) =>
    SyncRow.fromJson({...change.toJson(), 'ownerId': owner, 'updatedAt': _now});

SyncCategoryChange _category(String key) {
  final type = key == 'Food' ? 'expense' : key.split('.').first;
  return SyncCategoryChange(
    id: _uuid.v7(),
    clientUpdatedAt: _now,
    isDeleted: false,
    data: SyncCategory(
      name: key == 'Food' ? key : null,
      type: SyncCategoryType.fromJson(type),
      appliesToAllWallets: true,
      systemKey: key == 'Food' ? null : key,
      debtDirection: type != 'debt'
          ? null
          : switch (key) {
              'debt.borrow' ||
              'debt.collect' => SyncCategoryDebtDirection.inflow,
              _ => SyncCategoryDebtDirection.outflow,
            },
    ),
  );
}

void main() {
  late Directory directory;
  late MoneyDatabase database;
  late SyncStore store;
  late LedgerService service;
  late Map<String, String> categories;
  late int syncRequests;

  void reopen() {
    database = MoneyDatabase.forAccount(_account, directory: directory);
    store = SyncStore(database);
    service = LedgerService(
      store,
      () => syncRequests++,
      clock: () => DateTime.parse(_now),
    );
  }

  Future<LedgerSnapshot> ledger() => store.watchLedger().first;

  Future<String> wallet(
    String currency, {
    int opening = 0,
    bool excluded = false,
  }) => service.saveWallet(
    wallet: SyncWallet(
      name: currency,
      type: SyncWalletType.regular,
      currency: currency,
      isArchived: false,
      excludeFromTotal: excluded,
    ),
    date: _day,
    openingMinor: opening,
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('our-money-ledger-');
    reopen();
    syncRequests = 0;
    final rows = [
      for (final key in [
        'Food',
        'income.deposit',
        'income.other',
        'income.received_money',
        'expense.other',
        'expense.sent_money',
        'expense.withdraw',
        'debt.lend',
        'debt.collect',
        'debt.borrow',
        'debt.repay',
      ])
        (key, _category(key)),
    ];
    categories = {for (final (key, row) in rows) key: row.id};
    final snapshot = SyncSnapshot(
      cursor: _now,
      rows: [
        _server(
          const SyncPreferencesChange(
            id: _account,
            clientUpdatedAt: _now,
            isDeleted: false,
            data: SyncPreferences(
              baseCurrency: 'VND',
              weekStartsOn: 1,
              language: SyncPreferencesLanguage.en,
            ),
          ),
        ),
        for (final (key, row) in rows)
          _server(row, owner: key == 'Food' ? _account : null),
      ],
    );
    expect(
      await store.applySnapshot(snapshot, await store.beginPull(full: true)),
      isTrue,
    );
  });

  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  test('matches every shared calendar case', () {
    for (final row in (_fixture('calendar') as List).cast<ApiJson>()) {
      final period = LedgerPeriod.values.byName(row['period']! as String);
      final bounds = DateBounds.resolve(
        period,
        DateTime.parse(row['anchor']! as String),
        DateTime.parse(row['asOf']! as String),
        weekStartsOn: row['weekStartsOn']! as int,
      );
      expect(
        (bounds.from, bounds.to),
        (row['from'], row['to']),
        reason: '$row',
      );
    }
  });

  test(
    'matches the shared monthly report using the recorded local date',
    () async {
      final fixture = _fixture('monthly') as ApiJson;
      final id = await wallet(fixture['currency']! as String);
      final expected = fixture['expected']! as ApiJson;
      await store.saveEdits([
        for (final entry in (fixture['transactions']! as List).cast<ApiJson>())
          SyncTransactionChange(
            id: _uuid.v7(),
            clientUpdatedAt: _now,
            isDeleted: false,
            data: SyncTransaction.fromJson({
              ...entry,
              'categoryId': categories[entry['category']],
              'walletId': id,
              'reportFlagOverridden': true,
            }),
          ),
      ]);
      final data = await ledger();
      final report = LedgerReport(
        data,
        const DateBounds('2026-12-01', '2027-01-01'),
      );
      expect(walletBalance(data, id), _minor(expected['balanceMinor']));
      expect(report.inflow, _minor(expected['inflowMinor']));
      expect(report.outflow, _minor(expected['outflowMinor']));
      expect(report.inflow - report.outflow, _minor(expected['netMinor']));
      for (final row in (expected['categories']! as ApiJson).entries) {
        expect(report.categories[categories[row.key]], _minor(row.value));
      }
      expect(report.entries, hasLength(5));
    },
  );

  test(
    'replays shared multi-currency activity, transfer fee and debt on SQLite',
    () async {
      final fixture = _fixture('activity') as ApiJson;
      final code = fixture['baseCurrency']! as String;
      final date = fixture['asOf']! as String;
      final wallets = {code: await wallet(code), 'USD': await wallet('USD')};
      final people = <String, String>{};
      for (final entry in (fixture['transactions']! as List).cast<ApiJson>()) {
        if (entry['participant'] case final String name) {
          people[name] ??= await service.saveParticipant(name);
        }
        await store.saveEdits([
          SyncTransactionChange(
            id: _uuid.v7(),
            clientUpdatedAt: _now,
            isDeleted: false,
            data: SyncTransaction(
              walletId: wallets[entry['currency']]!,
              categoryId: categories[entry['category']]!,
              amountMinor: entry['amountMinor']! as int,
              occurredAt: '${entry['localDate']}T${fixture['localTime']}',
              localDate: entry['localDate']! as String,
              participantId: people[entry['participant']],
              includeInReports: entry['includeInReports']! as bool,
              reportFlagOverridden: true,
            ),
          ),
        ]);
      }
      final transfer = fixture['transfer']! as ApiJson;
      await service.transfer(
        fromId: wallets[transfer['fromCurrency']]!,
        toId: wallets[transfer['toCurrency']]!,
        amount: transfer['amountMinor']! as int,
        receivedAmount: transfer['receivedAmountMinor']! as int,
        fee: transfer['feeMinor']! as int,
        date: DateTime.parse(transfer['localDate']! as String),
      );
      final data = await ledger();
      final expected = fixture['expected']! as ApiJson;
      for (final (key, through) in [
        ('balancesMinor', date),
        ('projectedBalancesMinor', null),
      ]) {
        expect(
          walletTotals(data, through: through),
          (expected[key]! as ApiJson).map(
            (code, amount) => MapEntry(code, _minor(amount)),
          ),
        );
      }
      final asOf = DateTime.parse(date);
      final range = DateBounds.resolve(
        LedgerPeriod.month,
        asOf,
        asOf,
        weekStartsOn: 1,
      );
      final report = LedgerReport(data, range);
      final target = expected['report']! as ApiJson;
      expect((range.from, range.to), (target['from'], target['to']));
      expect(report.opening, _minor(target['openingBalanceMinor']));
      expect(report.ending, _minor(target['endingBalanceMinor']));
      expect(report.ending - report.opening, _minor(target['netIncomeMinor']));
      expect(report.inflow, _minor(target['inflowMinor']));
      expect(report.outflow, _minor(target['outflowMinor']));
      expect(report.inflow - report.outflow, _minor(target['netMinor']));
      expect(
        report.omittedCurrencies,
        unorderedEquals(target['omittedCurrencies']! as List),
      );
      expect(
        report.categories,
        (target['categories']! as ApiJson).map(
          (key, value) => MapEntry(categories[key]!, _minor(value)),
        ),
      );
      final debt = LedgerDebt(data);
      final expectedDebts = expected['debts']! as ApiJson;
      final expectedTotals = expectedDebts['totals']! as ApiJson;
      expect(debt.receivable, _minor(expectedTotals['theyOweYouMinor']));
      expect(debt.payable, _minor(expectedTotals['youOweMinor']));
      expect(
        debt.receivable - debt.payable,
        _minor(expectedTotals['netMinor']),
      );
      expect(
        debt.omittedCurrencies,
        unorderedEquals(expectedDebts['omittedCurrencies']! as List),
      );
      for (final row in (expectedDebts['people']! as List).cast<ApiJson>()) {
        expect(
          debt.people[people[row['participant']]]?.movement,
          _minor(row['balanceMinor']),
        );
      }
      final periodDebt = target['debt']! as ApiJson;
      expect(
        report.debt.values
            .where((row) => row.movement.isNegative)
            .fold(BigInt.zero, (total, row) => total - row.movement),
        _minor(periodDebt['theyOweYouMinor']),
      );
      expect(
        report.debt.values
            .where((row) => !row.movement.isNegative)
            .fold(BigInt.zero, (total, row) => total + row.movement),
        _minor(periodDebt['youOweMinor']),
      );
    },
  );

  test('opening and balance adjustments survive restart and wallet deletion hides history', () async {
    final id = await wallet('VND', opening: 1000);
    await service.adjustBalance(id, -500, _day);
    await service.saveEntry(
      walletId: id,
      categoryId: categories['expense.other']!,
      amount: 400,
      date: _day.add(const Duration(days: 1)),
    );
    await database.close();
    reopen();
    var data = await ledger();
    expect(walletBalance(data, id, through: dateKey(_day)), BigInt.from(-500));
    expect(walletBalance(data, id), BigInt.from(-900));
    expect(
      data.visibleTransactions.where((row) => !row.includeInReports),
      hasLength(2),
    );
    final push = (await store.nextPush())!;
    expect(
      push.body.changes.whereType<SyncTransactionChange>().map(
        (change) => change.data.origin,
      ),
      unorderedEquals([
        SyncTransactionOrigin.openingBalance,
        SyncTransactionOrigin.balanceAdjustment,
        null,
      ]),
    );
    await service.deleteWallet(id);
    data = await ledger();
    expect(data.visibleTransactions, isEmpty);
    expect(data.transactions, hasLength(3));
    expect(syncRequests, 4);
  });

  test('category protection, pending transfer merge and pair-only deletion preserve the fee', () async {
    final cash = await wallet('VND');
    final bank = await wallet('USD');
    await service.transfer(
      fromId: cash,
      toId: bank,
      amount: 20000,
      receivedAmount: 100,
      fee: 300,
      date: _day,
    );
    var data = await ledger();
    final source = data.visibleTransactions.firstWhere(
      (row) => row.transferDestinationId != null,
    );
    final target = categories['Food']!;
    await service.mergeCategories(categories['expense.sent_money']!, target);
    await expectLater(
      service.deleteCategory(target),
      throwsA(
        isA<LedgerException>().having(
          (error) => error.problem,
          'problem',
          LedgerProblem.categoryInUse,
        ),
      ),
    );
    data = await ledger();
    final moved = data.transactions[source.id]!;
    expect(moved.categoryId, target);
    expect(moved.includeInReports, isFalse);
    expect(moved.transferRate, '0.0000500000000000');
    expect(
      (await store.pendingTransaction(source.id))!.categoryMergeFromId,
      source.categoryId,
    );
    final destination = livePair(data, moved)!;
    final fee = data.transactions[source.transferFeeId]!;
    await service.deleteEntry(source.id, applyToPair: false);
    data = await ledger();
    expect(data.transactions[source.id]?.isDeleted, isTrue);
    expect(data.transactions[fee.id]?.isDeleted, isFalse);
    await service.deleteEntry(destination.id);
    data = await ledger();
    expect(data.visibleTransactions, isEmpty);
    expect(data.transactions[fee.id]?.isDeleted, isTrue);
  });

  test('contacts reuse normalized names and debt groups deleted participants under Someone', () async {
    final id = await service.saveParticipant('  Hòa ');
    expect(await service.saveParticipant('HO\u0300A'), id);
    final cash = await wallet('VND', excluded: true);
    await service.saveEntry(
      walletId: cash,
      categoryId: categories['debt.lend']!,
      amount: 6000,
      date: _day,
      participantId: id,
    );
    await service.deleteWallet(cash);
    var data = await ledger();
    expect(LedgerDebt(data).people, isEmpty);
    final bank = await wallet('VND');
    await service.saveEntry(
      walletId: bank,
      categoryId: categories['debt.lend']!,
      amount: 7000,
      date: _day,
      participantId: id,
    );
    await service.saveParticipant('Hòa', id: id, deleted: true);
    data = await ledger();
    expect(LedgerDebt(data).people[null]?.movement, BigInt.from(7000));
    expect(
      LedgerReport(data, const DateBounds(null, null)).outflow,
      BigInt.zero,
    );
  });
  test('category scopes protect ordinary entries and keep automatic entries available', () async {
    final cash = await wallet('VND');
    final bank = await wallet('USD');
    await service.saveCategory(
      id: categories['expense.other'],
      type: 'expense',
      name: '',
      hidden: true,
      walletIds: {bank},
    );
    await expectLater(
      service.saveEntry(
        walletId: cash,
        categoryId: categories['expense.other']!,
        amount: 20,
        date: _day,
      ),
      throwsA(isA<LedgerException>()),
    );
    await service.adjustBalance(cash, -75, _day);
    await service.saveCategory(type: 'expense', name: 'Parent', hidden: false);
    var data = await ledger();
    final parent = data.categories.values.singleWhere(
      (row) => row.name == 'Parent',
    );
    await service.saveCategory(
      type: 'expense',
      name: 'Child',
      parentId: parent.id,
      hidden: false,
    );
    await service.deleteCategory(parent.id);
    data = await ledger();
    expect(
      data.categories.values.singleWhere((row) => row.name == 'Child').parentId,
      isNull,
    );
    expect(data.categories[parent.id]?.isDeleted, isTrue);
    expect(data.visibleTransactions.single.includeInReports, isFalse);
  });

  test(
    'flag-only edits keep transfer dates, notes and amounts distinct',
    () async {
      final cash = await wallet('VND');
      final bank = await wallet('VND');
      await service.transfer(fromId: cash, toId: bank, amount: 20, date: _day);
      var data = await ledger();
      final source = data.visibleTransactions.singleWhere(
        (row) => row.transferDestinationId != null,
      );
      final peer = livePair(data, source)!;
      final peerDate = _day.subtract(const Duration(days: 1));
      await service.saveEntry(
        id: peer.id,
        walletId: bank,
        categoryId: peer.categoryId,
        amount: 27,
        date: peerDate,
        note: 'Received',
        applyToPair: false,
      );
      await service.saveEntry(
        id: source.id,
        walletId: cash,
        categoryId: source.categoryId,
        amount: 20,
        date: _day,
        note: source.note,
        include: true,
        applyToPair: true,
      );
      data = await ledger();
      final updatedPeer = data.transactions[peer.id]!;
      expect(updatedPeer.amountMinor, 27);
      expect(updatedPeer.localDate, dateKey(peerDate));
      expect(updatedPeer.note, 'Received');
      expect(updatedPeer.includeInReports, isTrue);
    },
  );

  test(
    'report settings and category ordering share the offline preferences edit',
    () async {
      final parent = categories['Food']!;
      final order = CategoryArrangementRequest(
        orderedIds: [parent],
        parentChanges: [],
      );
      await service.saveReportingPreferences(currency: 'USD', weekStartsOn: 0);
      await store.saveCategoryArrangement(order);
      final current = await ledger();
      expect((current.baseCurrency, current.weekStartsOn), ('USD', 0));
      final push = (await store.nextPush())!.body.changes
          .whereType<SyncPreferencesChange>()
          .single;
      expect(push.data.applyReportingSettings, isTrue);
      expect(push.data.categoryArrangement?.orderedIds, [parent]);
    },
  );
  test(
    'a hidden transfer peer keeps the surviving side linked and editable',
    () async {
      final cash = await wallet('VND');
      final bank = await wallet('USD');
      await service.transfer(
        fromId: cash,
        toId: bank,
        amount: 20000,
        receivedAmount: 100,
        date: _day,
      );
      var data = await ledger();
      final source = data.visibleTransactions.firstWhere(
        (row) => row.transferDestinationId != null,
      );
      await service.deleteWallet(bank);
      data = await ledger();
      expect(livePair(data, source), isNull);
      await expectLater(
        service.saveEntry(
          id: source.id,
          walletId: cash,
          categoryId: categories['expense.other']!,
          amount: 10000,
          date: _day,
        ),
        throwsA(isA<LedgerException>()),
      );
      await service.saveEntry(
        id: source.id,
        walletId: cash,
        categoryId: source.categoryId,
        amount: 10000,
        date: _day,
        note: source.note,
      );
      data = await ledger();
      expect(
        data.visibleTransactions.single.transferRate,
        '0.0001000000000000',
      );
    },
  );
  test(
    'editing the receiving amount leaves the sending snapshot alone',
    () async {
      final cash = await wallet('VND');
      final bank = await wallet('USD');
      await service.transfer(
        fromId: cash,
        toId: bank,
        amount: 20000,
        receivedAmount: 100,
        date: _day,
      );
      final initial = (await store.nextPush())!;
      final records = initial.body.changes;
      await store.completePush(
        initial,
        SyncPushResult(
          results: [
            for (final (index, change) in records.indexed)
              SyncResult(
                index: index,
                id: change.identity.$1,
                status: SyncResultStatus.accepted,
              ),
          ],
        ),
      );
      final before = await ledger();
      final source = before.visibleTransactions.singleWhere(
        (row) => row.transferDestinationId != null,
      );
      final peer = livePair(before, source)!;
      await service.saveEntry(
        id: peer.id,
        walletId: bank,
        categoryId: peer.categoryId,
        amount: 125,
        date: _day,
        note: peer.note,
        applyToPair: false,
      );
      final update = (await store.nextPush())!.body.changes
          .whereType<SyncTransactionChange>()
          .single;
      expect(update.id, peer.id);
      expect(
        (await ledger()).transactions[source.id]?.transferRate,
        '0.0000625000000000',
      );
    },
  );

  test(
    'deleting the visible side keeps the fee when the other wallet is hidden',
    () async {
      final cash = await wallet('VND');
      final bank = await wallet('USD');
      await service.transfer(
        fromId: cash,
        toId: bank,
        amount: 20000,
        receivedAmount: 100,
        fee: 10,
        date: _day,
      );
      final before = await ledger();
      final source = before.visibleTransactions.singleWhere(
        (row) => row.transferDestinationId != null,
      );
      await service.deleteWallet(bank);
      await service.deleteEntry(source.id);
      final after = await ledger();
      expect(
        after.transactions[source.transferDestinationId]?.isDeleted,
        isFalse,
      );
      expect(after.visibleTransactions.single.id, source.transferFeeId);
    },
  );

  test('an ordinary category edit replaces pending merge intent', () async {
    final cash = await wallet('VND');
    await service.saveEntry(
      walletId: cash,
      categoryId: categories['Food']!,
      amount: 10,
      date: _day,
    );
    final row = (await ledger()).visibleTransactions.single;
    await service.mergeCategories(
      categories['Food']!,
      categories['expense.other']!,
    );
    await service.saveEntry(
      id: row.id,
      walletId: cash,
      categoryId: categories['income.deposit']!,
      amount: 10,
      date: _day,
    );
    final pending = (await store.pendingTransaction(row.id))!;
    expect(pending.categoryId, categories['income.deposit']);
    expect(pending.categoryMergeFromId, isNull);
  });
}
