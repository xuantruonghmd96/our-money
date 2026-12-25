import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/api/client.g.dart';
import 'package:our_money/data/database.dart';
import 'package:our_money/data/ledger_service.dart';
import 'package:our_money/data/sync_engine.dart';
import 'package:our_money/data/sync_store.dart';
import 'package:uuid/uuid.dart';

const _version = 1;
const _password = 'a sync harness passphrase';
const _uuid = Uuid();
const _pushPath = '/api/v1/sync/push';
const _pullPath = '/api/v1/sync/pull';
final _entryDate = DateTime(2026, 6, 15, 12);

void main() {
  final url = Platform.environment['OUR_MONEY_SYNC_TEST_URL'];
  final mail = Platform.environment['OUR_MONEY_SYNC_TEST_MAIL'];
  if (url == null && mail == null) {
    test('live sync harness', () {}, skip: 'Run node tool/test-sync-live.mjs.');
    return;
  }
  final origin = Uri.tryParse(url ?? '');
  if (origin == null ||
      origin.scheme != 'http' ||
      origin.host != '127.0.0.1' ||
      mail == null) {
    throw ArgumentError(
      'Run the harness with its local API and capture inbox.',
    );
  }

  late _Device a;
  late _Device b;

  final warn = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warn);

  setUp(() async {
    final bootstrap = _dio(origin.origin);
    addTearDown(() => bootstrap.close(force: true));
    final api = OurMoneyApi(bootstrap);
    final email = '${_uuid.v7()}@example.test';
    await api.signUp(body: EmailRequest(email: email));
    final first = await api.verifyEmail(
      body: VerifyEmailRequest(
        token: await _verificationToken(Directory(mail), email),
        password: _password,
      ),
    );
    final second = await api.logIn(
      body: LoginRequest(email: email, password: _password),
    );
    expect(second.userId, first.userId);
    expect(second.accessToken, isNot(first.accessToken));
    final folder = await Directory.systemTemp.createTemp(
      'our-money-live-sync-',
    );
    addTearDown(() => folder.delete(recursive: true));
    a = _Device(
      first,
      origin.origin,
      await Directory('${folder.path}/a').create(),
    );
    addTearDown(a.close);
    b = _Device(
      second,
      origin.origin,
      await Directory('${folder.path}/b').create(),
    );
    addTearDown(b.close);
    await a.sync();
    await b.sync();
    a.requests.clear();
    b.requests.clear();
  });

  test('offline edits survive restart and both devices resolve conflicts and clock skew', () async {
    a.offline = true;
    final id = await a.addWallet('Offline cash');
    await a.addEntry(id);
    expect((await b.ledgerView()).wallets, isNot(contains(id)));
    expect(await a.engine.sync(), SyncFailure.offline);
    await a.reopen();
    final offline = await a.ledgerView();
    expect(offline.wallets[id]?.name, 'Offline cash');
    expect(offline.visibleTransactions.single.amountMinor, 12500);
    a.offline = false;
    await a.sync();
    await b.sync();
    final initial = (await b.ledgerView()).wallets[id]!;
    final firstEdit = initial.clientUpdatedAt.add(
      const Duration(microseconds: 1),
    );
    final latestEdit = firstEdit.add(const Duration(microseconds: 1));
    await a.rename(initial, 'Earlier edit', firstEdit);
    await b.rename(initial, 'Later edit', latestEdit);
    expect((await a.ledgerView()).wallets[id]?.name, 'Earlier edit');
    expect((await b.ledgerView()).wallets[id]?.name, 'Later edit');
    await b.sync();
    await a.sync();
    expect(a.pushes.last.results.single.status, SyncResultStatus.unchanged);
    expect(await _sameWallet(a, b, id), 'Later edit');

    final winner = (await a.ledgerView()).wallets[id]!;
    await a.rename(winner, 'Equal timestamp', winner.clientUpdatedAt);
    await a.sync();
    expect(a.pushes.last.results.single.status, SyncResultStatus.unchanged);
    expect(await _sameWallet(a, b, id), 'Later edit');

    final future = DateTime.now().toUtc().add(const Duration(days: 1));
    await b.rename(winner, 'Clock ahead', future);
    await b.sync();
    await a.sync();
    expect(await _sameWallet(a, b, id), 'Clock ahead');
    final clamped = (await a.ledgerView()).wallets[id]!;
    expect(clamped.clientUpdatedAt, isNot(future));
    expect(clamped.clientUpdatedAt.isAfter(winner.clientUpdatedAt), isTrue);
    expect(clamped.clientUpdatedAt.isAfter(clamped.updatedAt!), isFalse);
    expect(
      (await a.ledgerView()).visibleTransactions.single,
      (await b.ledgerView()).visibleTransactions.single,
    );
    expect((await a.store.pendingSummary()).count, 0);
  });

  test('a wallet tombstone hides its ledger entries on both devices and keeps the data', () async {
    final id = await a.addWallet('Hidden history');
    await a.addEntry(id);
    await a.sync();
    await b.sync();
    final before = await b.ledgerView();
    final entry = before.visibleTransactions.single;
    final wallet = before.wallets[id]!;

    await a.ledger.deleteWallet(id);
    expect((await a.ledgerView()).visibleTransactions, isEmpty);
    await a.sync();
    await b.sync();
    final snapshot = b.pulls.last;
    final tombstone = snapshot.rows
        .map((row) => row.change)
        .whereType<SyncWalletChange>()
        .singleWhere((row) => row.id == id);
    expect(tombstone.isDeleted, isTrue);
    expect(tombstone.data.name, wallet.name);
    expect(tombstone.data.currency, wallet.currency);
    final history = snapshot.rows
        .map((row) => row.change)
        .whereType<SyncTransactionChange>()
        .singleWhere((row) => row.id == entry.id);
    expect(history.isDeleted, isFalse);
    expect(history.data.walletId, id);
    expect(history.data.amountMinor, entry.amountMinor);
    for (final device in [a, b]) {
      final view = await device.ledgerView();
      expect(
        view.wallets.values.where((row) => !row.isDeleted).map((row) => row.id),
        isNot(contains(id)),
      );
      expect(view.visibleTransactions, isEmpty);
      expect(view.transactions[entry.id], entry);
      expect(view.wallets[id]?.isDeleted, isTrue);
    }
  });

  test('a committed push with a lost response replays the saved batch after restart', () async {
    final id = await a.addWallet('Committed once');
    await a.addEntry(id);
    a.dropNextPushResponse = true;
    expect(await a.engine.sync(), SyncFailure.offline);
    final original = a.requests.single;
    expect(original.path, _pushPath);
    expect(MoneyDatabase.isUuidV7(original.key!), isTrue);
    expect(original.version, _version);
    expect(a.pushes.single.results, hasLength(2));
    expect(
      a.pushes.single.results.map((result) => result.status),
      everyElement(SyncResultStatus.accepted),
    );
    await b.sync();
    final committed = await b.ledgerView();
    expect(committed.wallets[id]?.name, 'Committed once');
    final entry = committed.visibleTransactions.single;

    await a.reopen();
    await a.sync();
    expect(a.requests.map((request) => request.path), [
      _pushPath,
      _pushPath,
      _pullPath,
    ]);
    expect(a.requests[1], original);
    expect(a.pushes[1].toJson(), a.pushes[0].toJson());
    await b.sync();
    expect(await _sameWallet(a, b, id), 'Committed once');
    for (final device in [a, b]) {
      final view = await device.ledgerView();
      expect(view.wallets[id], committed.wallets[id]);
      expect(view.visibleTransactions.single, entry);
      expect((await device.store.pendingSummary()).count, 0);
    }
  });

  test(
    'full resync resets a stale cache and sends the edits made during the pull',
    () async {
      final seed = (await a.ledgerView()).wallets.values.single;
      final staleId = _uuid.v7();
      final future = DateTime.now().toUtc().add(const Duration(days: 1));
      final localPull = await a.store.beginPull(full: false);
      expect(
        await a.store.applySnapshot(
          SyncSnapshot(
            cursor: future.toIso8601String(),
            rows: [
              SyncRow(
                change: _renamed(
                  seed,
                  'Stale cache',
                  seed.clientUpdatedAt,
                  id: staleId,
                ),
                ownerId: a.accountId,
                updatedAt: future.toIso8601String(),
              ),
            ],
          ),
          localPull,
        ),
        isTrue,
      );
      final remote = await b.addWallet('New on device B');
      await b.sync();
      await a.sync();
      expect(a.pulls.last.rows, isEmpty);
      expect(DateTime.parse(a.pulls.last.cursor!), future);
      expect(await a.store.readCursor(), future);
      expect((await a.ledgerView()).wallets, isNot(contains(remote)));
      a.requests.clear();

      final firstEdit = seed.clientUpdatedAt.add(
        const Duration(microseconds: 1),
      );
      await a.rename(seed, 'Before full resync', firstEdit);
      final heldPull = _Gate();
      final nextPush = _Gate();
      a.holdPull = heldPull;
      final full = a.engine.sync(full: true);
      try {
        await heldPull.waitForArrival();
        expect(a.requests.map((request) => request.path), [
          _pushPath,
          _pullPath,
        ]);
        expect(a.requests.last.cursor, isNull);
        final received = a.pulls.last;
        expect((await a.ledgerView()).wallets, contains(staleId));

        a.holdPush = nextPush;
        await a.engine.saveEdits([
          _renamed(
            seed,
            'During full resync',
            firstEdit.add(const Duration(microseconds: 1)),
          ),
        ]);
        heldPull.release();
        expect(await full, isNull);
        await nextPush.waitForArrival();
        expect(await a.store.readCursor(), DateTime.parse(received.cursor!));
        final intermediate = await a.ledgerView();
        expect(intermediate.wallets, isNot(contains(staleId)));
        expect(intermediate.wallets[remote]?.name, 'New on device B');
        expect(intermediate.wallets[seed.id]?.name, 'During full resync');
        expect(
          (await a.db.select(a.db.wallets).get())
              .singleWhere((row) => row.id == seed.id)
              .name,
          'Before full resync',
        );

        nextPush.release();
        await a.sync();
        await b.sync();
        expect(a.requests.map((request) => request.path), [
          _pushPath,
          _pullPath,
          _pushPath,
          _pullPath,
        ]);
        expect(a.requests[2].key, isNot(a.requests[0].key));
        expect(await _sameWallet(a, b, seed.id), 'During full resync');
      } finally {
        heldPull.release();
        nextPush.release();
      }
    },
  );
}

Dio _dio(String url) => Dio(
  BaseOptions(
    baseUrl: url,
    followRedirects: false,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
  ),
);

Future<String> _verificationToken(Directory mailbox, String email) async {
  await for (final item in mailbox.list()) {
    if (item is! File || !item.path.endsWith('.json')) continue;
    final message = jsonDecode(await item.readAsString()) as ApiJson;
    if (message['address'] != email) continue;
    final link = Uri.parse(message['link'] as String);
    if (link.path == '/verify-email') {
      return Uri.splitQueryString(link.fragment)['token']!;
    }
  }
  throw StateError('The local API did not capture the verification email.');
}

SyncWalletChange _renamed(
  WalletRow wallet,
  String name,
  DateTime timestamp, {
  String? id,
}) => SyncWalletChange(
  id: id ?? wallet.id,
  clientUpdatedAt: timestamp.toUtc().toIso8601String(),
  isDeleted: false,
  data: SyncWallet(
    name: name,
    type: SyncWalletType.fromJson(wallet.type),
    currency: wallet.currency,
    creditLimitMinor: wallet.creditLimitMinor,
    icon: wallet.icon,
    isArchived: wallet.isArchived,
    excludeFromTotal: wallet.excludeFromTotal,
  ),
);

Future<String> _sameWallet(_Device a, _Device b, String id) async {
  final first = (await a.ledgerView()).wallets[id]!;
  expect(first, (await b.ledgerView()).wallets[id]);
  return first.name;
}

class _Gate {
  final _arrived = Completer<void>();
  final _released = Completer<void>();

  Future<void> waitForArrival() =>
      _arrived.future.timeout(const Duration(seconds: 10));

  Future<void> hold() {
    _arrived.complete();
    return _released.future.timeout(const Duration(seconds: 10));
  }

  void release() {
    if (!_released.isCompleted) _released.complete();
  }
}

typedef _Request = ({
  String path,
  String? key,
  int? version,
  String? cursor,
  String? body,
});

class _Device {
  _Device(Session session, String url, this.directory)
    : accountId = session.userId,
      dio = _dio(url) {
    dio.options.headers[HttpHeaders.authorizationHeader] =
        'Bearer ${session.accessToken}';
    dio.interceptors.add(
      InterceptorsWrapper(onRequest: _request, onResponse: _response),
    );
    _open();
  }

  final String accountId;
  final Directory directory;
  final Dio dio;
  final requests = <_Request>[];
  final pushes = <SyncPushResult>[];
  final pulls = <SyncSnapshot>[];
  late MoneyDatabase db;
  late SyncStore store;
  late SyncEngine engine;
  late LedgerService ledger;
  bool offline = false;
  bool dropNextPushResponse = false;
  _Gate? holdPull;
  _Gate? holdPush;

  void _open() {
    db = MoneyDatabase.forAccount(accountId, directory: directory);
    store = SyncStore(db);
    engine = SyncEngine(
      store: store,
      api: OurMoneyApi(dio),
      appVersion: _version,
    );
    // The scenarios drive sync explicitly unless an edit is queued during a pull.
    ledger = LedgerService(store, () {});
  }

  Future<void> reopen() async {
    await engine.stop();
    await db.close();
    _open();
  }

  Future<void> close() async {
    await engine.stop();
    await db.close();
    dio.close(force: true);
  }

  Future<void> sync() async => expect(await engine.sync(), isNull);

  Future<LedgerSnapshot> ledgerView() => store.watchLedger().first;

  Future<String> addWallet(String name) => ledger.saveWallet(
    wallet: SyncWallet(
      name: name,
      type: SyncWalletType.regular,
      currency: 'VND',
      isArchived: false,
      excludeFromTotal: false,
    ),
    date: _entryDate,
  );

  Future<void> addEntry(String id) async {
    final view = await ledgerView();
    final category = view.categories.values.singleWhere(
      (row) => row.systemKey == 'expense.other',
    );
    await ledger.saveEntry(
      walletId: id,
      categoryId: category.id,
      amount: 12500,
      date: _entryDate,
      note: 'Offline expense',
    );
  }

  Future<void> rename(WalletRow wallet, String name, DateTime timestamp) =>
      store.saveEdits([_renamed(wallet, name, timestamp)]);

  DioException _disconnected(RequestOptions request) =>
      DioException.connectionError(
        requestOptions: request,
        reason: 'Live harness disconnected this device.',
      );

  void _request(
    RequestOptions request,
    RequestInterceptorHandler handler,
  ) async {
    requests.add((
      path: request.path,
      key: request.headers['Idempotency-Key'] as String?,
      version: request.headers['X-App-Version'] as int?,
      cursor: request.queryParameters['cursor'] as String?,
      body: request.data == null ? null : jsonEncode(request.data),
    ));
    if (offline) {
      handler.reject(_disconnected(request));
      return;
    }
    if (holdPush case final gate? when request.path == _pushPath) {
      holdPush = null;
      try {
        await gate.hold();
      } on TimeoutException {
        handler.reject(_disconnected(request));
        return;
      }
    }
    handler.next(request);
  }

  void _response(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final request = response.requestOptions;
    try {
      if (request.path == _pushPath) {
        pushes.add(SyncPushResult.fromJson(response.data as ApiJson));
        if (dropNextPushResponse) {
          dropNextPushResponse = false;
          handler.reject(_disconnected(request));
          return;
        }
      } else if (request.path == _pullPath) {
        pulls.add(SyncSnapshot.fromJson(response.data as ApiJson));
        final gate = holdPull;
        holdPull = null;
        await gate?.hold();
      }
      handler.next(response);
    } catch (error, stackTrace) {
      handler.reject(
        DioException(
          requestOptions: request,
          error: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
