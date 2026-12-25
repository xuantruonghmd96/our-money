import 'dart:async';

import 'package:dio/dio.dart';

import '../api/client.g.dart';
import 'sync_store.dart';

enum SyncFailure { offline, busy, updateRequired, signInRequired, failed }

class SyncEngine {
  SyncEngine({
    required this.store,
    required this._api,
    required this._appVersion,
  });

  final SyncStore store;
  final OurMoneyApi _api;
  final int _appVersion;

  Completer<SyncFailure?>? _current;
  Completer<SyncFailure?>? _next;
  bool _nextFull = false;

  Future<SyncFailure?> sync({bool full = false}) => _request(full: full);

  /// Commits one local mutation, including linked rows, before scheduling sync.
  Future<void> saveEdits(List<SyncChange> changes) async {
    if (changes.isEmpty) return;
    await store.saveEdits(changes);
    scheduleSyncAfterEdit();
  }

  void scheduleSyncAfterEdit() => unawaited(_request(afterEdit: true));

  Future<SyncFailure?> _request({bool full = false, bool afterEdit = false}) {
    if (_current case final running?) {
      if (!full && !afterEdit) return running.future;
      _nextFull |= full;
      return (_next ??= Completer()).future;
    }
    final first = _current = Completer();
    unawaited(_drain(full));
    return first.future;
  }

  Future<void> _drain(bool full) async {
    for (var running = _current; running != null; running = _current) {
      final failure = await _run(full);
      _current = _next;
      full = _nextFull;
      _next = null;
      _nextFull = false;
      running.complete(failure);
    }
  }

  Future<SyncFailure?> _run(bool full) async {
    try {
      for (
        var push = await store.nextPush();
        push != null;
        push = await store.nextPush()
      ) {
        final result = await _api.pushSync(
          xAppVersion: _appVersion,
          idempotencyKey: push.key,
          body: push.body,
        );
        await store.completePush(push, result);
      }

      final pull = await store.beginPull(full: full);
      final snapshot = await _api.pullSync(
        xAppVersion: _appVersion,
        cursor: pull.cursor?.toIso8601String(),
      );
      final applied = await store.applySnapshot(snapshot, pull);
      return applied ? null : SyncFailure.busy;
    } on DioException catch (error) {
      final body = error.response?.data;
      final code = body is Map ? body['code'] : null;
      return switch (code) {
        'app_update_required' => SyncFailure.updateRequired,
        'sync_pull_busy' || 'sync_push_conflict' => SyncFailure.busy,
        _ when error.response?.statusCode == 401 => SyncFailure.signInRequired,
        _
            when error.type == DioExceptionType.connectionError ||
                error.type == DioExceptionType.connectionTimeout ||
                error.type == DioExceptionType.receiveTimeout ||
                error.type == DioExceptionType.sendTimeout =>
          SyncFailure.offline,
        _ => SyncFailure.failed,
      };
    } catch (_) {
      // A malformed response or a failed local write leaves the batch and
      // cursor as they were at the start of the failed operation.
      return SyncFailure.failed;
    }
  }
}
