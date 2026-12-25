import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/api/client.g.dart';
import 'package:our_money/data/database.dart';
import 'package:our_money/data/ledger_rows.dart';
import 'package:our_money/data/sync_engine.dart';
import 'package:our_money/data/sync_store.dart';

const _account = '01942abe-0000-7000-8000-000000000001';
const _wallet = '01942abe-0000-7000-8000-000000000002';
const _category = '01942abe-0000-7000-8000-000000000003';
const _transaction = '01942abe-0000-7000-8000-000000000004';
const _event = '01942abe-0000-7000-8000-000000000005';
const _participant = '01942abe-0000-7000-8000-000000000006';
const _setting = '01942abe-0000-7000-8000-000000000007';
const _assignment = '01942abe-0000-7000-8000-000000000008';
const _replacement = '01942abe-0000-7000-8000-000000000009';
const _otherAccount = '01942abe-0000-7000-8000-000000000010';

const _start = '2026-12-24T17:05:01.678901Z';
const _next = '2026-12-24T17:05:02.123456Z';
const _last = '2026-12-24T17:05:03.345678Z';
const _day = '2026-12-25';
const _amount = 9223372036854775807;

void main() {
  late Directory directory;
  late MoneyDatabase db;
  late SyncStore store;
  late _Api api;
  late SyncEngine engine;

  void openDatabase() {
    db = MoneyDatabase.forAccount(_account, directory: directory);
    store = SyncStore(db);
    engine = SyncEngine(store: store, api: api, appVersion: 7);
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('our-money-sync-');
    api = _Api();
    openDatabase();
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<WalletRow> visibleWallet() async =>
      (await store.watchRows(db.wallets, (row) => row.id).first).single;

  Future<void> seedSnapshot(SyncSnapshot snapshot, {required bool full}) async {
    final pull = await store.beginPull(full: full);
    expect(await store.applySnapshot(snapshot, pull), isTrue);
  }

  test(
    'each observed table refreshes when its confirmed rows change',
    () async {
      final wallets = StreamIterator(
        store.watchRows(db.wallets, (row) => row.id),
      );
      final participants = StreamIterator(
        store.watchRows(db.participants, (row) => row.id),
      );
      addTearDown(wallets.cancel);
      addTearDown(participants.cancel);
      expect(await wallets.moveNext(), isTrue);
      expect(await participants.moveNext(), isTrue);
      expect(wallets.current, isEmpty);
      expect(participants.current, isEmpty);

      await seedSnapshot(
        _fullSnapshot([
          _server(
            const SyncParticipantChange(
              id: _participant,
              clientUpdatedAt: _start,
              isDeleted: false,
              data: SyncParticipant(name: 'Kim'),
            ),
          ),
        ]),
        full: false,
      );
      expect(
        await participants.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(participants.current.single.name, 'Kim');
    },
  );

  test(
    'v1 upgrades in place with ledger data and an empty sync state',
    () async {
      await seedSnapshot(
        _fullSnapshot([_server(_walletChange('Cash'))]),
        full: true,
      );
      await db.customStatement('DROP TABLE sync_rejections');
      await db.customStatement('DROP TABLE pending_edits');
      await db.customStatement('DROP TABLE sync_state');
      await db.customStatement(
        'ALTER TABLE account_preferences DROP COLUMN category_order_json',
      );
      await db.customStatement(
        'ALTER TABLE account_preferences DROP COLUMN category_arrangement_json',
      );
      await db.customStatement(
        'ALTER TABLE transactions DROP COLUMN generated_note',
      );
      await db.customStatement('PRAGMA user_version = 1');
      await db.close();
      openDatabase();

      expect((await visibleWallet()).name, 'Cash');
      expect(await store.readCursor(), isNull);
      expect(await store.nextPush(), isNull);
      expect(await store.watchRejection().first, isNull);
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
          'user_version',
        ),
        5,
      );
    },
  );

  test('v2 upgrade keeps the cursor and in-flight push', () async {
    await seedSnapshot(
      _fullSnapshot([_server(_walletChange('Confirmed'), updatedAt: _next)]),
      full: true,
    );
    await store.saveEdits([_walletChange('Pending')]);
    final original = (await store.nextPush())!;
    await db.customStatement('ALTER TABLE sync_state DROP COLUMN generation');
    await db.customStatement(
      'ALTER TABLE account_preferences DROP COLUMN category_order_json',
    );
    await db.customStatement(
      'ALTER TABLE account_preferences DROP COLUMN category_arrangement_json',
    );
    await db.customStatement(
      'ALTER TABLE transactions DROP COLUMN generated_note',
    );
    await db.customStatement('PRAGMA user_version = 2');
    await db.close();
    openDatabase();

    expect((await visibleWallet()).name, 'Pending');
    expect(await store.readCursor(), DateTime.parse(_next));
    expect((await db.select(db.syncState).getSingle()).generation, 0);
    final replay = (await store.nextPush())!;
    expect(replay.key, original.key);
    expect(
      replay.body.toJson(forRequest: true),
      original.body.toJson(forRequest: true),
    );
  });

  test(
    'pull maps every entity, keeps microseconds and applies full tombstones',
    () async {
      api.onPull = (cursor) async {
        expect(cursor, isNull);
        return _snapshot([
          _server(_transactionChange(), updatedAt: _next),
          _server(_settingChange(_setting)),
          _server(
            const SyncCategoryWalletChange(
              id: _assignment,
              clientUpdatedAt: _start,
              isDeleted: false,
              data: SyncCategoryWallet(
                categoryId: _category,
                walletId: _wallet,
              ),
            ),
          ),
          _server(
            const SyncPreferencesChange(
              id: _account,
              clientUpdatedAt: _start,
              isDeleted: false,
              data: SyncPreferences(
                baseCurrency: 'VND',
                weekStartsOn: 1,
                language: SyncPreferencesLanguage.vi,
              ),
            ),
            ownerId: null,
          ),
          _server(
            const SyncEventChange(
              id: _event,
              clientUpdatedAt: _start,
              isDeleted: false,
              data: SyncEvent(name: 'Trip', icon: 'plane', startDate: _day),
            ),
          ),
          _server(
            const SyncParticipantChange(
              id: _participant,
              clientUpdatedAt: _start,
              isDeleted: false,
              data: SyncParticipant(name: 'Kim', avatar: 'profile'),
            ),
          ),
          _server(
            const SyncCategoryChange(
              id: _category,
              clientUpdatedAt: _start,
              isDeleted: false,
              data: SyncCategory(
                type: SyncCategoryType.expense,
                appliesToAllWallets: true,
                systemKey: 'expense.other',
              ),
            ),
            ownerId: null,
          ),
          _server(_walletChange('Credit', icon: 'wallet')),
        ], cursor: _start);
      };

      expect(await engine.sync(), isNull);
      expect(api.calls, ['pull']);
      expect(await store.readCursor(), DateTime.parse(_next));
      final transaction = await db.select(db.transactions).getSingle();
      expect(transaction.amountMinor, _amount);
      expect(transaction.localDate, _day);
      expect(transaction.occurredAt, DateTime.parse(_start));
      expect(transaction.updatedAt, DateTime.parse(_next));
      expect(transaction.transferRate, '1.123456789012345678');
      expect(
        (await db.select(db.accountPreferences).getSingle()).language,
        'vi',
      );
      expect((await db.select(db.events).getSingle()).startDate, _day);
      expect((await db.select(db.participants).getSingle()).avatar, 'profile');
      expect(
        (await db.select(db.categoryWallets).getSingle()).walletId,
        _wallet,
      );
      expect(
        (await db.select(db.categories).getSingle()).systemKey,
        'expense.other',
      );

      final visibleTransactions = StreamIterator(
        store.watchRows(db.transactions, (row) => row.id),
      );
      addTearDown(visibleTransactions.cancel);
      expect(await visibleTransactions.moveNext(), isTrue);
      expect(visibleTransactions.current, [transaction]);
      await store.saveEdits([
        _walletChange('Credit', deleted: true, icon: 'wallet'),
      ]);
      expect(await visibleTransactions.moveNext(), isTrue);
      expect(visibleTransactions.current, isEmpty);
      expect(await db.select(db.transactions).getSingle(), transaction);

      api.onPull = (cursor) async {
        expect(cursor, _next);
        return _snapshot([
          _server(_settingChange(_replacement), updatedAt: _last),
          _server(_walletChange('Credit', deleted: true), updatedAt: _last),
          _server(_settingChange(_setting, deleted: true), updatedAt: _last),
        ]);
      };
      expect(await engine.sync(), isNull);
      final wallet = await db.select(db.wallets).getSingle();
      expect(wallet.isDeleted, isTrue);
      expect(wallet.icon, isNull);
      expect(wallet.name, 'Credit');
      expect(await db.select(db.transactions).getSingle(), transaction);
      expect(await store.watchRows(db.wallets, (row) => row.id).first, isEmpty);
      expect(
        await store.watchRows(db.transactions, (row) => row.id).first,
        isEmpty,
      );
      final settings = await db.select(db.userCategorySettings).get();
      expect(settings.singleWhere((row) => !row.isDeleted).id, _replacement);

      api.onPull = (cursor) async {
        expect(cursor, _last);
        return _snapshot([]);
      };
      expect(await engine.sync(), isNull);
      expect(await store.readCursor(), DateTime.parse(_last));
    },
  );

  test(
    'an interrupted push replays the exact key and order after restart',
    () async {
      await store.saveEdits([_transactionChange(), _walletChange('First')]);
      api.onPush = (_, _) async => throw _offline();
      expect(await engine.sync(), SyncFailure.offline);
      expect(api.calls, ['push']);
      final original = api.pushes.single;
      expect(MoneyDatabase.isUuidV7(original.key), isTrue);
      expect(
        (original.json['changes'] as List).map((change) => change['entity']),
        ['transaction', 'wallet'],
      );

      await store.saveEdits([
        _walletChange('Newer edit with the same timestamp'),
      ]);
      await db.close();
      openDatabase();

      api.onPush = (key, body) async {
        if (key == original.key) {
          expect(body.toJson(forRequest: true), original.json);
          return _accept(body);
        }
        expect(body.changes, hasLength(1));
        expect(
          (body.changes.single as SyncWalletChange).data.name,
          'Newer edit with the same timestamp',
        );
        return _accept(body);
      };
      api.onPull = (_) async => _fullSnapshot([
        _server(_walletChange('Server winner'), updatedAt: _last),
      ]);
      expect(await engine.sync(), isNull);
      expect(api.calls, ['push', 'push', 'push', 'pull']);
      expect(api.pushes[1].key, original.key);
      expect(api.pushes[1].json, original.json);
      expect(api.pushes[2].key, isNot(original.key));
      expect((await visibleWallet()).name, 'Server winner');
      expect(await db.select(db.pendingEdits).get(), isEmpty);
    },
  );

  test('a partial push response keeps the batch and skips pull', () async {
    await store.saveEdits([_walletChange('Cash')]);
    api.onPush = (_, _) async => const SyncPushResult(results: []);
    expect(await engine.sync(), SyncFailure.failed);
    final original = api.pushes.single;
    expect(api.calls, ['push']);
    expect((await visibleWallet()).name, 'Cash');

    api.onPush = (_, body) async =>
        _accept(body, status: SyncResultStatus.unchanged);
    api.onPull = (_) async => throw _problem(409, 'sync_pull_busy');
    expect(await engine.sync(), SyncFailure.busy);
    expect(api.pushes[1].key, original.key);
    expect(api.pushes[1].json, original.json);
    expect((await visibleWallet()).name, 'Cash');

    api.onPull = (_) async =>
        _fullSnapshot([_server(_walletChange('Existing'))]);
    expect(await engine.sync(), isNull);
    expect(api.calls, ['push', 'push', 'pull', 'pull']);
    expect((await visibleWallet()).name, 'Existing');
  });

  test(
    'rejected changes leave the queue and the notice survives restart',
    () async {
      await store.saveEdits([_walletChange('Cash'), _transactionChange()]);
      api.onPush = (_, body) async => SyncPushResult(
        results: [
          _accept(body).results.first,
          const SyncResult(
            index: 1,
            id: _transaction,
            status: SyncResultStatus.rejected,
            reason: SyncResultReason.invalidTransaction,
            walletId: _wallet,
            amountMinor: _amount,
            localDate: _day,
          ),
        ],
      );
      api.onPull = (_) async => throw _offline();
      expect(await engine.sync(), SyncFailure.offline);
      expect(await db.select(db.pendingEdits).get(), hasLength(1));
      expect(
        await store.watchRows(db.transactions, (row) => row.id).first,
        isEmpty,
      );
      await db.close();
      openDatabase();

      final notice = (await store.watchRejection().first)!;
      expect(notice.amountMinor, _amount);
      expect(notice.localDate, _day);
      expect(notice.wallet, 'Cash');
      expect(notice.currency, 'VND');
      expect(notice.reason, 'invalid_transaction');
      expect((await visibleWallet()).name, 'Cash');

      api.onPull = (_) async => _fullSnapshot([_server(_walletChange('Cash'))]);
      expect(await engine.sync(), isNull);
      expect(api.calls, ['push', 'pull', 'pull']);
      await store.dismissRejection(notice.id);
      expect(await store.watchRejection().first, isNull);
    },
  );

  test(
    'an edit made during full resync stays visible and schedules a push',
    () async {
      await seedSnapshot(
        _fullSnapshot([_server(_walletChange('Original'))]),
        full: true,
      );
      final pulling = Completer<void>();
      final snapshot = Completer<SyncSnapshot>();
      api.onPull = (cursor) async {
        expect(cursor, isNull);
        pulling.complete();
        return snapshot.future;
      };

      final full = engine.sync(full: true);
      await pulling.future;
      expect((await visibleWallet()).name, 'Original');
      await engine.saveEdits([_walletChange('Local edit')]);
      expect((await visibleWallet()).name, 'Local edit');

      final pushed = Completer<void>();
      api.onPush = (_, body) async {
        expect(
          (body.changes.single as SyncWalletChange).data.name,
          'Local edit',
        );
        pushed.complete();
        throw _offline();
      };
      snapshot.complete(
        _fullSnapshot([_server(_walletChange('Pulled'), updatedAt: _next)]),
      );
      expect(await full, isNull);
      await pushed.future;
      expect(await engine.sync(), SyncFailure.offline);
      expect((await db.select(db.wallets).getSingle()).name, 'Pulled');
      expect((await visibleWallet()).name, 'Local edit');
      expect(await store.readCursor(), DateTime.parse(_next));
    },
  );

  test('full resync pushes first and rolls back a broken snapshot', () async {
    await seedSnapshot(
      _fullSnapshot([_server(_walletChange('Original'))]),
      full: true,
    );
    await store.saveEdits([_walletChange('Local')]);
    api.onPull = (cursor) async {
      expect(cursor, isNull);
      return _fullSnapshot([_server(_transactionChange(), updatedAt: _next)]);
    };

    expect(await engine.sync(full: true), SyncFailure.failed);
    expect(api.calls, ['push', 'pull']);
    expect((await db.select(db.wallets).getSingle()).name, 'Original');
    expect((await visibleWallet()).name, 'Local');
    expect(await store.readCursor(), DateTime.parse(_start));

    api.onPull = (_) async => _fullSnapshot([
      _server(_walletChange('Forbidden'), ownerId: _otherAccount),
    ]);
    expect(await engine.sync(full: true), SyncFailure.failed);
    expect((await db.select(db.wallets).getSingle()).name, 'Original');

    for (final response in [
      _snapshot([]),
      _snapshot([_server(_walletChange('Incomplete'), updatedAt: _next)]),
    ]) {
      api.onPull = (_) async => response;
      expect(await engine.sync(full: true), SyncFailure.failed);
      expect((await db.select(db.wallets).getSingle()).name, 'Original');
      expect((await visibleWallet()).name, 'Local');
      expect(await store.readCursor(), DateTime.parse(_start));
    }

    api.onPull = (_) async =>
        _fullSnapshot([_server(_walletChange('Confirmed'), updatedAt: _next)]);
    expect(await engine.sync(full: true), isNull);
    expect((await visibleWallet()).name, 'Confirmed');
    expect(await store.readCursor(), DateTime.parse(_next));
    expect(api.calls, ['push', 'pull', 'pull', 'pull', 'pull', 'pull']);
  });

  for (final newerPullApplied in [false, true]) {
    test(
      'old pull cannot undo a newer push (newer pull applied: $newerPullApplied)',
      () async {
        await seedSnapshot(
          _fullSnapshot([_server(_walletChange('Original'))]),
          full: true,
        );
        final requested = Completer<void>();
        final oldSnapshot = Completer<SyncSnapshot>();
        api.onPull = (cursor) async {
          expect(cursor, _start);
          requested.complete();
          return oldSnapshot.future;
        };
        final oldRun = engine.sync();
        await requested.future;

        await store.saveEdits([_walletChange('Pending newer edit')]);
        final newApi = _Api()
          ..onPull = (_) async {
            if (!newerPullApplied) throw _offline();
            return _snapshot([
              _server(_walletChange('New server state'), updatedAt: _last),
            ]);
          };
        final replacement = SyncEngine(
          store: SyncStore(db),
          api: newApi,
          appVersion: 7,
        );
        expect(
          await replacement.sync(),
          newerPullApplied ? null : SyncFailure.offline,
        );
        oldSnapshot.complete(
          _snapshot([
            _server(_walletChange('Stale server state'), updatedAt: _next),
          ]),
        );

        expect(await oldRun, SyncFailure.busy);
        expect(
          (await visibleWallet()).name,
          newerPullApplied ? 'New server state' : 'Pending newer edit',
        );
        expect(
          await store.readCursor(),
          DateTime.parse(newerPullApplied ? _last : _start),
        );
        final edits = await db.select(db.pendingEdits).get();
        if (newerPullApplied) {
          expect(edits, isEmpty);
        } else {
          expect(edits.single.awaitingPull, isTrue);
        }
      },
    );
  }

  test(
    'a newer pull supersedes an older pull before either response arrives',
    () async {
      await seedSnapshot(
        _fullSnapshot([_server(_walletChange('Original'))]),
        full: true,
      );
      final oldRequested = Completer<void>();
      final oldSnapshot = Completer<SyncSnapshot>();
      api.onPull = (_) async {
        oldRequested.complete();
        return oldSnapshot.future;
      };
      final oldRun = engine.sync();
      await oldRequested.future;

      final newRequested = Completer<void>();
      final newSnapshot = Completer<SyncSnapshot>();
      final newApi = _Api()
        ..onPull = (_) async {
          newRequested.complete();
          return newSnapshot.future;
        };
      final replacement = SyncEngine(
        store: SyncStore(db),
        api: newApi,
        appVersion: 7,
      );
      final newRun = replacement.sync();
      await newRequested.future;

      oldSnapshot.complete(
        _snapshot([_server(_walletChange('Stale'), updatedAt: _next)]),
      );
      expect(await oldRun, SyncFailure.busy);
      expect((await visibleWallet()).name, 'Original');
      expect(await store.readCursor(), DateTime.parse(_start));

      newSnapshot.complete(
        _snapshot([_server(_walletChange('Current'), updatedAt: _last)]),
      );
      expect(await newRun, isNull);
      expect((await visibleWallet()).name, 'Current');
      expect(await store.readCursor(), DateTime.parse(_last));
    },
  );

  test(
    'a rejected transaction uses the wallet awaiting pull from an earlier push',
    () async {
      await store.saveEdits([_walletChange('Dollar cash', currency: 'USD')]);
      api.onPush = (_, _) async => throw _offline();
      expect(await engine.sync(), SyncFailure.offline);
      await store.saveEdits([_transactionChange()]);

      api.onPush = (_, body) async => body.changes.single is SyncWalletChange
          ? _accept(body)
          : const SyncPushResult(
              results: [
                SyncResult(
                  index: 0,
                  id: _transaction,
                  status: SyncResultStatus.rejected,
                  reason: SyncResultReason.invalidTransaction,
                ),
              ],
            );
      api.onPull = (_) async => throw _offline();
      expect(await engine.sync(), SyncFailure.offline);

      final notice = (await store.watchRejection().first)!;
      expect(notice.wallet, 'Dollar cash');
      expect(notice.currency, 'USD');
      expect(notice.amountMinor, _amount);
    },
  );

  test('a rejected wallet edit identifies the submitted wallet', () async {
    await store.saveEdits([_walletChange('Dollar cash', currency: 'USD')]);
    api.onPush = (_, _) async => const SyncPushResult(
      results: [
        SyncResult(
          index: 0,
          id: _wallet,
          status: SyncResultStatus.rejected,
          reason: SyncResultReason.invalidWallet,
        ),
      ],
    );
    api.onPull = (_) async => throw _offline();
    expect(await engine.sync(), SyncFailure.offline);

    final notice = (await store.watchRejection().first)!;
    expect(notice.wallet, 'Dollar cash');
    expect(notice.currency, 'USD');
  });
}

SyncSnapshot _snapshot(List<SyncRow> rows, {String? cursor}) =>
    SyncSnapshot(cursor: cursor, rows: rows);

SyncSnapshot _fullSnapshot(List<SyncRow> rows) => _snapshot([
  _server(
    const SyncPreferencesChange(
      id: _account,
      clientUpdatedAt: _start,
      isDeleted: false,
      data: SyncPreferences(
        baseCurrency: 'VND',
        weekStartsOn: 1,
        language: SyncPreferencesLanguage.vi,
      ),
    ),
    ownerId: null,
  ),
  ...rows,
]);

SyncRow _server(
  SyncChange change, {
  String? ownerId = _account,
  String updatedAt = _start,
}) => SyncRow(change: change, ownerId: ownerId, updatedAt: updatedAt);

SyncWalletChange _walletChange(
  String name, {
  bool deleted = false,
  String? icon,
  String currency = 'VND',
}) => SyncWalletChange(
  id: _wallet,
  clientUpdatedAt: _start,
  isDeleted: deleted,
  data: SyncWallet(
    name: name,
    type: SyncWalletType.regular,
    currency: currency,
    icon: icon,
    isArchived: false,
    excludeFromTotal: false,
  ),
);

SyncTransactionChange _transactionChange() => const SyncTransactionChange(
  id: _transaction,
  clientUpdatedAt: _start,
  isDeleted: false,
  data: SyncTransaction(
    walletId: _wallet,
    categoryId: _category,
    amountMinor: _amount,
    occurredAt: _start,
    localDate: _day,
    includeInReports: false,
    reportFlagOverridden: false,
    eventId: _event,
    participantId: _participant,
    transferRate: '1.123456789012345678',
    createdBy: _account,
  ),
);

SyncCategorySettingChange _settingChange(String id, {bool deleted = false}) =>
    SyncCategorySettingChange(
      id: id,
      clientUpdatedAt: _start,
      isDeleted: deleted,
      data: const SyncCategorySetting(
        categoryId: _category,
        hiddenFromCreation: true,
        restrictSystemWallets: false,
      ),
    );

SyncPushResult _accept(
  SyncPush body, {
  SyncResultStatus status = SyncResultStatus.accepted,
}) => SyncPushResult(
  results: [
    for (final (index, change) in body.changes.indexed)
      SyncResult(index: index, id: change.identity.$1, status: status),
  ],
);

DioException _offline() => DioException.connectionError(
  requestOptions: RequestOptions(),
  reason: 'Offline',
);

DioException _problem(int status, String code) {
  final request = RequestOptions();
  return DioException.badResponse(
    statusCode: status,
    requestOptions: request,
    response: Response(
      requestOptions: request,
      statusCode: status,
      data: {'code': code},
    ),
  );
}

class _Api extends OurMoneyApi {
  _Api() : super(Dio());

  final calls = <String>[];
  final pushes = <({String key, ApiJson json})>[];
  Future<SyncPushResult> Function(String, SyncPush) onPush = (_, body) async =>
      _accept(body);
  Future<SyncSnapshot> Function(String?) onPull = (_) async => _snapshot([]);

  @override
  Future<SyncPushResult> pushSync({
    required int xAppVersion,
    required String idempotencyKey,
    required SyncPush body,
  }) {
    expect(xAppVersion, 7);
    calls.add('push');
    pushes.add((key: idempotencyKey, json: body.toJson(forRequest: true)));
    return onPush(idempotencyKey, body);
  }

  @override
  Future<SyncSnapshot> pullSync({required int xAppVersion, String? cursor}) {
    expect(xAppVersion, 7);
    calls.add('pull');
    return onPull(cursor);
  }
}
