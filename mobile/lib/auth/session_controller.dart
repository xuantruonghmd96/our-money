import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../api/client.g.dart';
import '../data/database.dart';
import '../data/sync_engine.dart';
import '../data/sync_store.dart';
import 'google_account.dart';
import 'session_api.dart';
import 'session_storage.dart';

final sessionControllerProvider = ChangeNotifierProvider<SessionController?>(
  (ref) => null,
);

enum SessionProblem {
  unavailable,
  offline,
  emailProof,
  registrationClosed,
  accountConflict,
  anotherAccount,
  signIn,
  storage,
  signOut,
}

class SessionController extends ChangeNotifier {
  SessionController({
    required this._api,
    required this._storage,
    required this._google,
    required this._openDatabase,
    required this._deleteDatabase,
    required this._appVersion,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final SessionApi _api;
  final SessionStorage _storage;
  final GoogleAccount _google;
  final Future<MoneyDatabase> Function(String) _openDatabase;
  final Future<void> Function(String) _deleteDatabase;
  final int _appVersion;
  final DateTime Function() _now;

  SavedSession? _saved;
  _LocalAccount? _account;
  _LocalAccount? _closingAccount;
  ({String token, DateTime expiresAt})? _access;
  Future<String?>? _refreshing;
  bool _busy = false;
  bool _ready = false;
  bool _signingOut = false;
  bool _disposed = false;
  SessionProblem? _problem;

  bool get busy => _busy;
  bool get ready => _ready;
  bool get signingOut => _signingOut || _saved?.wiping == true;
  String? get email => _account == null ? null : _saved?.email;
  SyncEngine? get engine => _account?.engine;
  SessionProblem? get problem => _problem;
  bool get needsSignIn =>
      _account != null &&
      (_saved?.refreshToken == null || _saved!.origin != _api.origin);

  Future<void> restore() async {
    if (_busy || _account != null) return;
    _start();
    try {
      _saved = await _storage.read();
      if (_saved case final saved?) {
        if (saved.wiping) {
          await _wipe(saved);
        } else {
          await _attach(saved.accountId);
        }
      }
      _ready = true;
    } catch (_) {
      _problem = signingOut ? SessionProblem.signOut : SessionProblem.storage;
    } finally {
      _finish();
    }
  }

  Future<void> signIn() async {
    if (_busy || !_ready || signingOut) return;
    _start();
    try {
      final options = await _api.options();
      final clientId = options.googleClientId;
      if (clientId == null || clientId.isEmpty) {
        _problem = SessionProblem.unavailable;
        return;
      }
      final idToken = await _google.select(clientId);
      if (idToken == null) return;

      final accountId = _saved?.accountId;
      final issued = accountId == null
          ? await _api.signIn(idToken)
          : await _api.reauthenticate(idToken, accountId);
      final id = issued.session.userId.toLowerCase();
      if (accountId != null && accountId != id) {
        unawaited(_revoke(issued.refreshToken));
        _problem = SessionProblem.anotherAccount;
        return;
      }
      await _remember(issued);
      if (_account == null) {
        await _attach(id);
      } else {
        unawaited(_account!.engine.sync());
      }
    } on DioException catch (error) {
      _problem = switch (error.response?.statusCode) {
        403 => SessionProblem.registrationClosed,
        409 when _saved != null => SessionProblem.anotherAccount,
        409 => SessionProblem.accountConflict,
        428 => SessionProblem.emailProof,
        _ when error.response == null => SessionProblem.offline,
        _ => SessionProblem.signIn,
      };
    } catch (_) {
      if (_saved != null && _account == null) {
        _ready = false;
        _problem = SessionProblem.storage;
      } else {
        _problem = SessionProblem.signIn;
      }
    } finally {
      _finish();
    }
  }

  Future<void> signOut({Future<bool> Function(PendingSummary)? confirm}) async {
    final account = _account;
    if (_busy || account == null) return;
    account.engine.pause();
    _start();
    try {
      if (confirm != null &&
          !await confirm(await account.engine.store.pendingSummary())) {
        return;
      }
      _signingOut = true;
      _notify();
      await _refreshing?.then<void>(
        (_) {},
        onError: (Object _, StackTrace _) {},
      );
      final saved = _saved!;
      final marker = saved.withoutToken(wiping: true);
      await _storage.write(marker);
      _saved = marker;
      _access = null;
      _closingAccount = account;
      _account = null;
      _notify();
      if (saved.refreshToken case final token?
          when saved.origin == _api.origin) {
        unawaited(_revoke(token));
      }
      await _wipe(marker);
    } on Exception {
      _problem = SessionProblem.signOut;
    } finally {
      _signingOut = false;
      if (_account == account) account.engine.resume();
      _finish();
    }
  }

  Future<void> _wipe(SavedSession marker) async {
    await _closingAccount?.close();
    _closingAccount = null;
    await _deleteDatabase(marker.accountId);
    try {
      await _google.signOut().timeout(const Duration(seconds: 3));
    } on Exception {
      // Clearing the Google account picker is independent of local sign-out.
    }
    await _storage.clear();
    _saved = null;
  }

  Future<void> _revoke(String token) async {
    try {
      await _api.logout(token);
    } on Exception {
      // The app drops its copy of the credential even while offline.
    }
  }

  Future<void> _attach(String id) async {
    final database = await _openDatabase(id);
    try {
      await database.customSelect('SELECT 1').get();
    } catch (_) {
      await database.close();
      rethrow;
    }
    if (_disposed) {
      await database.close();
      return;
    }
    final dio = _api.client();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) async {
          try {
            final token = await _accessFor(request);
            request.headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
            handler.next(request);
          } on DioException catch (error) {
            handler.reject(error);
          } catch (error, stackTrace) {
            handler.reject(
              DioException(
                requestOptions: request,
                error: error,
                stackTrace: stackTrace,
              ),
            );
          }
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          final used = request.headers[HttpHeaders.authorizationHeader];
          if (error.response?.statusCode != 401 || used is! String) {
            handler.next(error);
            return;
          }
          try {
            final rejected = used.substring('Bearer '.length);
            if (request.extra['retriedAfterRefresh'] == true) {
              await _rejectRetriedToken(rejected);
              handler.next(error);
              return;
            }
            await _accessFor(request, rejected: rejected);
            final retry = request.copyWith(
              extra: {...request.extra, 'retriedAfterRefresh': true},
            );
            handler.resolve(await dio.fetch<Object?>(retry));
          } on DioException catch (error) {
            handler.reject(error);
          } catch (error, stackTrace) {
            handler.reject(
              DioException(
                requestOptions: request,
                error: error,
                stackTrace: stackTrace,
              ),
            );
          }
        },
      ),
    );
    _account = _LocalAccount(database, dio, _appVersion);
  }

  Future<String> _accessFor(RequestOptions request, {String? rejected}) async {
    if (!_signingOut && !_disposed) {
      final access = _access;
      if (access != null &&
          access.token != rejected &&
          _now().isBefore(access.expiresAt)) {
        return access.token;
      }
      final token = await (_refreshing ??= _renew().whenComplete(() {
        _refreshing = null;
      }));
      if (token != null && !_signingOut && !_disposed) return token;
    }
    throw DioException.badResponse(
      statusCode: 401,
      requestOptions: request,
      response: Response<void>(requestOptions: request, statusCode: 401),
    );
  }

  Future<String?> _renew() async {
    final saved = _saved;
    if (saved == null ||
        saved.origin != _api.origin ||
        saved.refreshToken == null) {
      return null;
    }

    final IssuedSession issued;
    try {
      issued = await _api.refresh(saved.refreshToken!);
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) rethrow;
      await _requireSignIn(saved);
      return null;
    }
    if (issued.session.userId.toLowerCase() != saved.accountId) {
      unawaited(_revoke(issued.refreshToken));
      await _requireSignIn(saved);
      return null;
    }
    await _remember(issued);
    return issued.session.accessToken;
  }

  Future<void> _rejectRetriedToken(String token) async {
    final saved = _saved;
    if (saved == null ||
        _signingOut ||
        _refreshing != null ||
        _access?.token != token) {
      return;
    }

    final invalidated = _requireSignIn(saved).then<String?>((_) => null);
    await (_refreshing = invalidated.whenComplete(() {
      _refreshing = null;
    }));
  }

  Future<void> _requireSignIn(SavedSession saved) async {
    _access = null;
    _saved = saved.withoutToken();
    try {
      await _storage.write(_saved!);
    } finally {
      _notify();
    }
  }

  Future<void> _remember(IssuedSession issued) async {
    final session = issued.session;
    final id = session.userId.toLowerCase();
    if (!MoneyDatabase.isUuidV7(id) ||
        session.accessToken.isEmpty ||
        session.expiresIn <= 0) {
      throw const FormatException('Invalid session response.');
    }
    final expiresAt = _now().add(Duration(seconds: session.expiresIn));
    final saved = SavedSession(
      accountId: id,
      email: session.email,
      origin: _api.origin,
      refreshToken: issued.refreshToken,
    );
    await _storage.write(saved);
    _saved = saved;
    _access = (token: session.accessToken, expiresAt: expiresAt);
    _notify();
  }

  void _start() {
    _busy = true;
    _problem = null;
    _notify();
  }

  void _finish() {
    _busy = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_account?.close());
    super.dispose();
  }
}

class _LocalAccount {
  _LocalAccount(this.database, this.dio, int version)
    : engine = SyncEngine(
        store: SyncStore(database),
        api: OurMoneyApi(dio),
        appVersion: version,
      );

  final MoneyDatabase database;
  final Dio dio;
  final SyncEngine engine;

  Future<void> close() async {
    final drained = engine.stop();
    dio.close(force: true);
    await drained;
    await database.close();
  }
}
