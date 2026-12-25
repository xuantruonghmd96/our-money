import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Brightness, Locale, Size, SizedBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show AlertDialog, CircleAvatar, FilledButton, Icons, Theme, ThemeMode;
import 'package:our_money/api/client.g.dart';
import 'package:our_money/app/device_settings.dart';
import 'package:our_money/app/ledger_ui.dart';
import 'package:our_money/auth/google_account.dart';
import 'package:our_money/auth/session_api.dart';
import 'package:our_money/auth/session_controller.dart';
import 'package:our_money/auth/session_storage.dart';
import 'package:our_money/data/database.dart';
import 'package:our_money/data/sync_engine.dart';
import 'package:our_money/main.dart';

const _origin = 'https://ledger.example.test';
const _account = '01942abe-0000-7000-8000-000000000001';
const _otherAccount = '01942abe-0000-7000-8000-000000000002';
const _wallet = '01942abe-0000-7000-8000-000000000003';
const _destination = '01942abe-0000-7000-8000-000000000004';
const _category = '01942abe-0000-7000-8000-000000000005';
const _transaction = '01942abe-0000-7000-8000-000000000006';
const _email = 'alex@example.test';
const _stamp = '2026-12-25T00:00:00Z';
const _newStamp = '2026-12-26T00:00:00Z';
final _firstCookie = 'A' * 43;
final _nextCookie = 'B' * 43;
const _localWallet = SyncWalletChange(
  id: _wallet,
  clientUpdatedAt: _stamp,
  isDeleted: false,
  data: SyncWallet(
    name: 'Cash',
    type: SyncWalletType.regular,
    currency: 'VND',
    isArchived: false,
    excludeFromTotal: false,
  ),
);

const _preferences = SyncPreferencesChange(
  id: _account,
  clientUpdatedAt: _stamp,
  isDeleted: false,
  data: SyncPreferences(
    baseCurrency: 'VND',
    weekStartsOn: 1,
    language: SyncPreferencesLanguage.en,
  ),
);

SyncTransactionChange _entry(String walletId, String updatedAt) =>
    SyncTransactionChange(
      id: _transaction,
      clientUpdatedAt: updatedAt,
      isDeleted: false,
      data: SyncTransaction(
        walletId: walletId,
        categoryId: _category,
        amountMinor: 1000,
        occurredAt: _stamp,
        localDate: '2026-12-25',
        includeInReports: true,
        reportFlagOverridden: false,
      ),
    );

SyncRow _confirmed(SyncChange change, {String? owner = _account}) =>
    SyncRow(change: change, ownerId: owner, updatedAt: _stamp);

void main() {
  late Directory directory;
  late _Storage storage;
  late _Google google;
  late _Server server;
  late DateTime clock;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('our-money-session-');
    storage = _Storage();
    google = _Google();
    server = _Server();
    clock = DateTime.utc(2026, 12, 25);
  });

  tearDown(() => directory.delete(recursive: true));

  File file(String id, [String suffix = '']) =>
      File('${directory.path}/our_money_$id.sqlite$suffix');

  SessionController controller({
    String origin = _origin,
    Future<void> Function(String)? deleteDatabase,
  }) => SessionController(
    api: SessionApi(origin, createDio: server.client),
    storage: storage,
    google: google,
    openDatabase: (id) async =>
        MoneyDatabase.forAccount(id, executor: NativeDatabase(file(id))),
    deleteDatabase:
        deleteDatabase ??
        (id) => MoneyDatabase.deleteAccountFiles(id, directory),
    appVersion: 3,
    now: () => clock,
  );

  Future<void> enter(SessionController session) async {
    await session.restore();
    await session.signIn();
    expect(session.email, _email);
  }

  test(
    'first sign-in requires a server session and handles email proof',
    () async {
      final session = controller();
      addTearDown(session.dispose);
      await session.restore();
      expect(session.engine, isNull);

      server.offline = true;
      await session.signIn();
      expect(session.problem, SessionProblem.offline);
      expect(google.clients, isEmpty);

      server.offline = false;
      server.googleStatus = 428;
      await session.signIn();
      expect(session.problem, SessionProblem.emailProof);
      expect(storage.value, isNull);
      expect(await file(_account).exists(), isFalse);

      server.googleStatus = 200;
      await session.signIn();
      expect(session.email, _email);
      expect(session.engine, isNotNull);
      expect(google.clients, ['web-client-id', 'web-client-id']);
      expect(storage.value?.refreshToken, _firstCookie);
      expect(storage.value!.encode(), isNot(contains('access-google')));
      final request = server.requests.last;
      expect(request.data, {'idToken': 'google-id-token'});
      expect(request.headers[HttpHeaders.cookieHeader], isNull);
    },
  );

  test('expiry and an offline restart preserve unsynced edits', () async {
    final first = controller();
    await enter(first);
    await first.engine!.store.saveEdits([_localWallet]);
    clock = clock.add(const Duration(minutes: 31));
    server.offline = true;
    expect(await first.engine!.sync(), SyncFailure.offline);
    first.dispose();
    await Future<void>(() {});

    final restarted = controller();
    addTearDown(restarted.dispose);
    final requestsBeforeOpen = server.requests.length;
    await restarted.restore();
    expect(server.requests, hasLength(requestsBeforeOpen));
    expect(restarted.email, _email);
    expect(await restarted.engine!.sync(), SyncFailure.offline);
    final pending = await restarted.engine!.store.pendingSummary();
    expect(pending.count, 1);
    expect(pending.walletNames, ['Cash']);
    expect(storage.value?.refreshToken, _firstCookie);
    expect(restarted.needsSignIn, isFalse);
  });

  test('concurrent requests share refresh and a 401 retries once', () async {
    storage.value = _saved(_firstCookie);
    final session = controller();
    addTearDown(session.dispose);
    await session.restore();
    final dataApi = OurMoneyApi(server.clients.single);
    final releaseRefresh = Completer<void>();
    server.refreshGate = releaseRefresh.future;

    final original = Future.wait([
      dataApi.listWallets(),
      dataApi.listWallets(),
    ]);
    await server.refreshStarted.future;
    releaseRefresh.complete();
    expect(await original, [isEmpty, isEmpty]);
    expect(server.refreshRequests, hasLength(1));
    expect(
      server.refreshRequests.single.headers[HttpHeaders.cookieHeader],
      'our-money.refresh=$_firstCookie',
    );
    expect(storage.value?.refreshToken, _nextCookie);
    expect(
      server.dataRequests.map((r) => r.headers[HttpHeaders.cookieHeader]),
      everyElement(isNull),
    );

    server.rejectAccess = 'access-1';
    expect(await dataApi.listWallets(), isEmpty);
    expect(server.refreshRequests, hasLength(2));
    expect(
      server.refreshRequests.last.headers[HttpHeaders.cookieHeader],
      'our-money.refresh=$_nextCookie',
    );
    expect(
      server.dataRequests.last.headers[HttpHeaders.authorizationHeader],
      'Bearer access-2',
    );
    server.rejectAllAccess = true;
    await expectLater(dataApi.listWallets(), throwsA(isA<DioException>()));
    expect(server.refreshRequests, hasLength(3));
    expect(session.needsSignIn, isTrue);
    expect(storage.value?.refreshToken, isNull);
  });

  test(
    'sync push retries with identical body and headers, then pulls',
    () async {
      final session = controller();
      addTearDown(session.dispose);
      await enter(session);
      final engine = session.engine!;
      await engine.store.saveEdits([_localWallet]);
      server.completeSync = true;
      server.rejectAccess = 'access-google';

      expect(await engine.sync(), isNull);
      final syncRequests = server.requests
          .where((request) => request.path.startsWith('/api/v1/sync/'))
          .toList();
      expect(syncRequests.map((request) => request.path), [
        '/api/v1/sync/push',
        '/api/v1/sync/push',
        '/api/v1/sync/pull',
      ]);
      final first = syncRequests[0];
      final retry = syncRequests[1];
      expect(first.data, {
        'changes': [_localWallet.toJson(forRequest: true)],
      });
      expect(retry.data, first.data);
      final key = first.headers['Idempotency-Key'] as String;
      expect(MoneyDatabase.isUuidV7(key), isTrue);
      expect(retry.headers['Idempotency-Key'], key);
      expect(syncRequests.map((request) => request.headers['X-App-Version']), [
        3,
        3,
        3,
      ]);
      expect(
        first.headers[HttpHeaders.authorizationHeader],
        'Bearer access-google',
      );
      expect(retry.headers[HttpHeaders.authorizationHeader], 'Bearer access-1');
      expect((await engine.store.pendingSummary()).count, 0);
      expect(await engine.store.readCursor(), DateTime.parse(_stamp));
    },
  );

  test('a second sync 401 preserves the pending batch until Google reauthentication', () async {
    final session = controller();
    addTearDown(session.dispose);
    await enter(session);
    final engine = session.engine!;
    await engine.store.saveEdits([_localWallet]);
    server.completeSync = true;
    server.rejectAllAccess = true;

    expect(await engine.sync(), SyncFailure.signInRequired);
    expect(session.needsSignIn, isTrue);
    expect((await engine.store.pendingSummary()).count, 1);
    final firstPush = server.requests.firstWhere(
      (request) => request.path == '/api/v1/sync/push',
    );

    server.rejectAllAccess = false;
    await session.signIn();
    expect(await engine.sync(), isNull);
    expect(session.needsSignIn, isFalse);
    expect((await engine.store.pendingSummary()).count, 0);
    final lastPush = server.requests.lastWhere(
      (request) => request.path == '/api/v1/sync/push',
    );
    expect(
      lastPush.headers['Idempotency-Key'],
      firstPush.headers['Idempotency-Key'],
    );
    expect(lastPush.data, firstPush.data);
  });

  test(
    'refresh rejection keeps the ledger and requires the same account',
    () async {
      storage.value = _saved(_firstCookie);
      server.refreshStatus = 401;
      final session = controller();
      addTearDown(session.dispose);
      await session.restore();
      final engine = session.engine!;
      await engine.store.saveEdits([_localWallet]);
      expect(await engine.sync(), SyncFailure.signInRequired);
      expect(session.needsSignIn, isTrue);
      expect(storage.value?.refreshToken, isNull);

      server.googleAccount = _otherAccount;
      await session.signIn();
      expect(session.problem, SessionProblem.anotherAccount);
      expect(server.requests.last.path, '/api/v1/auth/google/reauth');
      expect(server.requests.last.data, {
        'idToken': 'google-id-token',
        'expectedUserId': _account,
      });
      expect(session.engine, same(engine));
      expect(await file(_otherAccount).exists(), isFalse);
      expect(storage.value?.accountId, _account);

      server.googleAccount = _account;
      await session.signIn();
      expect(session.needsSignIn, isFalse);
      expect(session.engine, same(engine));
      expect(storage.value?.refreshToken, _firstCookie);
      expect((await engine.store.pendingSummary()).count, 1);
    },
  );

  test('a different API origin never receives the saved credential', () async {
    storage.value = _saved(_firstCookie);
    final session = controller(origin: 'https://other.example.test');
    addTearDown(session.dispose);
    await session.restore();
    expect(session.needsSignIn, isTrue);
    expect(await session.engine!.sync(), SyncFailure.signInRequired);
    await session.signOut();
    expect(server.requests, isEmpty);
    expect(storage.value, isNull);
  });

  test('sign-out revokes the credential from an in-flight refresh', () async {
    storage.value = _saved(_firstCookie);
    final session = controller();
    addTearDown(session.dispose);
    await session.restore();
    final releaseRefresh = Completer<void>();
    server.refreshGate = releaseRefresh.future;
    final sync = session.engine!.sync();
    await server.refreshStarted.future;

    final engine = session.engine!;
    final signOut = session.signOut();
    final writeStopped = expectLater(
      engine.store.saveEdits([_localWallet]),
      throwsException,
    );
    releaseRefresh.complete();
    await writeStopped;
    await signOut;
    await sync;
    final logout = server.requests.singleWhere(
      (request) => request.path == '/api/v1/auth/logout',
    );
    expect(
      logout.headers[HttpHeaders.cookieHeader],
      'our-money.refresh=$_nextCookie',
    );
    expect(storage.value, isNull);
    expect(session.email, isNull);
    expect(await file(_account).exists(), isFalse);
  });

  test(
    'cancelling sign-out during refresh restores edits and queued sync',
    () async {
      storage.value = _saved(_firstCookie);
      final session = controller();
      addTearDown(session.dispose);
      await session.restore();
      final engine = session.engine!;
      final releaseRefresh = Completer<void>();
      server.refreshGate = releaseRefresh.future;
      final sync = engine.sync();
      await server.refreshStarted.future;
      final queued = engine.sync(full: true);

      await session.signOut(
        confirm: (_) async {
          await expectLater(
            engine.store.saveEdits([_localWallet]),
            throwsException,
          );
          expect(await engine.sync(), SyncFailure.busy);
          return false;
        },
      );
      await engine.store.saveEdits([_localWallet]);
      expect(session.engine, same(engine));
      releaseRefresh.complete();
      await sync;
      await queued;
      expect(storage.value?.refreshToken, _nextCookie);
      expect(server.requests.any((r) => r.path.endsWith('/logout')), isFalse);
    },
  );

  test(
    'recovering from a failed cleanup marker restores local writes',
    () async {
      storage.value = _saved(null);
      storage.rejectWipeMarker = true;
      final session = controller();
      addTearDown(session.dispose);
      await session.restore();
      final engine = session.engine!;
      await session.signOut();
      expect(session.problem, SessionProblem.signOut);
      expect(session.engine, same(engine));
      await engine.store.saveEdits([_localWallet]);
      expect((await engine.store.pendingSummary()).count, 1);
      expect(storage.value?.wiping, isFalse);
    },
  );

  test(
    'offline logout removes account files and resumes an interrupted wipe',
    () async {
      storage.value = _saved(_firstCookie);
      server.offline = true;
      final session = controller(
        deleteDatabase: (_) async {
          throw const FileSystemException('interrupted wipe');
        },
      );
      await session.restore();
      final engine = session.engine!;
      await engine.store.saveEdits([_localWallet]);
      await file(_otherAccount).writeAsString('another ledger');
      await session.signOut();
      expect(session.engine, isNull);
      expect(session.problem, SessionProblem.signOut);
      expect(storage.value?.wiping, isTrue);
      expect(storage.value?.refreshToken, isNull);
      expect(await file(_account).exists(), isTrue);
      server.requests.clear();
      expect(await engine.sync(), isNull);
      expect(server.requests, isEmpty);
      session.dispose();

      await file(_account, '-wal').create();
      await file(_account, '-shm').create();
      await file(_account, '-journal').create();
      final restarted = controller();
      addTearDown(restarted.dispose);
      await restarted.restore();
      expect(restarted.ready, isTrue);
      expect(restarted.engine, isNull);
      expect(storage.value, isNull);
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        expect(await file(_account, suffix).exists(), isFalse);
      }
      expect(await file(_otherAccount).readAsString(), 'another ledger');
    },
  );

  testWidgets(
    'Account warns about unsynced edits and cancellation keeps them',
    (tester) async {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
      storage.value = _saved(null);
      final session = controller();
      await tester.runAsync(() async {
        await session.restore();
        await session.engine!.store.saveEdits([_localWallet]);
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionControllerProvider.overrideWith((_) => session)],
          child: const OurMoneyApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(find.text(_email), findsOneWidget);
      expect(find.text('Sign in to continue syncing.'), findsOneWidget);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('1 unsynced change will be lost.'),
        findsOneWidget,
      );
      expect(find.textContaining('Cash'), findsWidgets);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(session.engine, isNotNull);
      expect(storage.value?.accountId, _account);
    },
  );

  testWidgets('Account shows both wallets and confirms sign-out', (
    tester,
  ) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    storage.value = _saved(null);
    final session = controller(
      deleteDatabase: (id) async => file(id).deleteSync(),
    );
    await tester.runAsync(() async {
      await session.restore();
      final store = session.engine!.store;
      final pull = await store.beginPull(full: true);
      expect(
        await store.applySnapshot(
          SyncSnapshot(
            cursor: _stamp,
            rows: [
              _confirmed(_preferences, owner: null),
              _confirmed(_localWallet),
              _confirmed(
                const SyncWalletChange(
                  id: _destination,
                  clientUpdatedAt: _stamp,
                  isDeleted: false,
                  data: SyncWallet(
                    name: 'Bank',
                    type: SyncWalletType.regular,
                    currency: 'VND',
                    isArchived: false,
                    excludeFromTotal: false,
                  ),
                ),
              ),
              _confirmed(
                const SyncCategoryChange(
                  id: _category,
                  clientUpdatedAt: _stamp,
                  isDeleted: false,
                  data: SyncCategory(
                    type: SyncCategoryType.expense,
                    name: 'Food',
                    appliesToAllWallets: true,
                  ),
                ),
              ),
              _confirmed(_entry(_wallet, _stamp)),
            ],
          ),
          pull,
        ),
        isTrue,
      );
      await store.saveEdits([_entry(_destination, _newStamp)]);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionControllerProvider.overrideWith((_) => session)],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.textContaining('Bank')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.textContaining('Cash')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.textContaining('1 unsynced change'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: dialog,
        matching: find.widgetWithText(FilledButton, 'Sign out'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(storage.value, isNull);
    expect(await tester.runAsync(() => file(_account).exists()), isFalse);
  });

  for (final (locale, accountLabel, signOutLabel) in [
    (const Locale('en'), 'Account', 'Sign out'),
    (const Locale('vi'), 'Tài khoản', 'Đăng xuất'),
  ]) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'Account sections and profile match the mockup in ${locale.languageCode} ${mode.name}',
        (tester) async {
          storage.value = _saved(_firstCookie);
          server.offline = true;
          final session = controller();
          await tester.runAsync(session.restore);
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 1));
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sessionControllerProvider.overrideWith((_) => session),
                initialPreferencesProvider.overrideWithValue(
                  DevicePreferences(theme: mode, locale: locale),
                ),
              ],
              child: const OurMoneyApp(),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(accountLabel));
          await tester.pumpAndSettle();
          final avatar = find.byType(CircleAvatar);
          expect(
            find.descendant(of: avatar, matching: find.text('A')),
            findsOneWidget,
          );
          expect(tester.getSize(avatar), const Size.square(48));
          expect(find.byType(LedgerSection), findsNWidgets(4));
          final signOut = find.ancestor(
            of: find.text(signOutLabel),
            matching: find.byType(LedgerRow),
          );
          expect(
            find.descendant(
              of: signOut,
              matching: find.byIcon(Icons.chevron_right),
            ),
            findsNothing,
          );
          expect(
            Theme.of(tester.element(avatar)).brightness,
            mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
          );
        },
      );
    }
  }

  test(
    'auth transport refuses cleartext and does not follow redirects',
    () async {
      expect(
        () => SessionApi('http://ledger.example.test'),
        throwsArgumentError,
      );
      final api = SessionApi(_origin, createDio: server.client);
      server.refreshStatus = 302;
      await expectLater(
        api.refresh(_firstCookie),
        throwsA(isA<DioException>()),
      );
      expect(server.requests.single.followRedirects, isFalse);
    },
  );

  test('an invalid refresh cookie fails the exchange without retrying', () async {
    final api = SessionApi(_origin, createDio: server.client);
    server.cookieOverride =
        'our-money.refresh=$_nextCookie; Path=/api/v1/auth; Secure; HttpOnly; Max-Age';
    await expectLater(api.refresh(_firstCookie), throwsFormatException);
    expect(server.requests, hasLength(1));
  });
}

SavedSession _saved(String? token) => SavedSession(
  accountId: _account,
  email: _email,
  origin: _origin,
  refreshToken: token,
);

class _Storage implements SessionStorage {
  SavedSession? value;
  bool rejectWipeMarker = false;

  @override
  Future<SavedSession?> read() async => value;

  @override
  Future<void> write(SavedSession session) async {
    if (rejectWipeMarker && session.wiping) {
      throw const FileSystemException('Cannot save wipe marker');
    }
    value = SavedSession.decode(session.encode());
  }

  @override
  Future<void> clear() async => value = null;
}

class _Google implements GoogleAccount {
  final clients = <String>[];

  @override
  Future<String> select(String serverClientId) async {
    clients.add(serverClientId);
    return 'google-id-token';
  }

  @override
  Future<void> signOut() async {}
}

class _Server {
  final clients = <Dio>[];
  final requests = <RequestOptions>[];
  final refreshStarted = Completer<void>();
  Future<void>? refreshGate;
  int googleStatus = 200;
  int refreshStatus = 200;
  String googleAccount = _account;
  String? cookieOverride;
  String? rejectAccess;
  bool rejectAllAccess = false;
  bool completeSync = false;
  bool offline = false;

  List<RequestOptions> get refreshRequests => requests
      .where((request) => request.path == '/api/v1/auth/refresh')
      .toList();

  Iterable<RequestOptions> get dataRequests =>
      requests.where((request) => request.path == '/api/v1/wallets');

  Dio client() {
    final dio = Dio()..httpClientAdapter = _Adapter(_respond);
    clients.add(dio);
    return dio;
  }

  Future<ResponseBody> _respond(RequestOptions request) async {
    requests.add(request);
    if (offline) {
      throw DioException.connectionError(
        requestOptions: request,
        reason: 'Offline',
      );
    }
    switch (request.path) {
      case '/api/v1/auth/options':
        return _response(200, {
          'googleClientId': 'web-client-id',
          'registrationEnabled': true,
        });
      case '/api/v1/auth/google':
        return googleStatus == 200
            ? _issue(googleAccount, 'access-google', _firstCookie)
            : _response(googleStatus, {});
      case '/api/v1/auth/google/reauth':
        final body = request.data as ApiJson;
        return googleAccount == body['expectedUserId']
            ? _issue(googleAccount, 'access-google', _firstCookie)
            : _response(409, {});
      case '/api/v1/auth/refresh':
        if (!refreshStarted.isCompleted) refreshStarted.complete();
        await refreshGate;
        return refreshStatus == 200
            ? _issue(_account, 'access-${refreshRequests.length}', _nextCookie)
            : _response(refreshStatus, {});
      case '/api/v1/auth/logout':
        return _response(204, null);
      case '/api/v1/wallets':
        final denied =
            rejectAllAccess ||
            request.headers[HttpHeaders.authorizationHeader] ==
                'Bearer $rejectAccess';
        return denied ? _response(401, {}) : _response(200, []);
      case '/api/v1/sync/push' when completeSync:
        if (rejectAllAccess ||
            request.headers[HttpHeaders.authorizationHeader] ==
                'Bearer $rejectAccess') {
          return _response(401, {});
        }
        return _response(
          200,
          const SyncPushResult(
            results: [
              SyncResult(
                index: 0,
                id: _wallet,
                status: SyncResultStatus.accepted,
              ),
            ],
          ).toJson(),
        );
      case '/api/v1/sync/pull' when completeSync:
        return _response(
          200,
          SyncSnapshot(
            cursor: _stamp,
            rows: [
              _confirmed(_preferences, owner: null),
              _confirmed(_localWallet),
            ],
          ).toJson(),
        );
      default:
        return _response(503, {});
    }
  }

  ResponseBody _issue(String id, String access, String refresh) => _response(
    200,
    {
      'userId': id,
      'email': _email,
      'tokenType': 'Bearer',
      'accessToken': access,
      'expiresIn': 1800,
    },
    cookie:
        cookieOverride ??
        'our-money.refresh=$refresh; Path=/api/v1/auth; Secure; HttpOnly; SameSite=Strict',
  );

  ResponseBody _response(int status, Object? body, {String? cookie}) =>
      ResponseBody.fromString(
        body == null ? '' : jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
          if (cookie != null) HttpHeaders.setCookieHeader: [cookie],
          if (status == 302)
            HttpHeaders.locationHeader: ['https://other.example.test'],
        },
      );
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);

  @override
  void close({bool force = false}) {}
}
