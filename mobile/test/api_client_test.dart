import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/api/client.g.dart';

const _id = '01942abe-0000-7000-8000-000000000001';
const _wallet = '01942abe-0000-7000-8000-000000000002';
const _category = '01942abe-0000-7000-8000-000000000003';
const _key = '01942abe-0000-7000-8000-000000000004';
const _instant = '2026-12-24T17:05:01.678901Z';
const _amount = 9223372036854775807;
const _rate = '123456789012.1234567890123456';
const _transaction = {
  'walletId': _wallet,
  'categoryId': _category,
  'amountMinor': _amount,
  'occurredAt': _instant,
  'localDate': '2026-12-25',
  'includeInReports': false,
  'reportFlagOverridden': true,
};

void main() {
  test(
    'pull uses the version and cursor and keeps the typed snapshot intact',
    () async {
      final api = _api((request, _) {
        expect(request.method, 'GET');
        expect(request.path, '/api/v1/sync/pull');
        expect(request.headers['X-App-Version'], 1);
        expect(request.headers['Authorization'], 'Bearer test');
        expect(request.uri.queryParameters['cursor'], _instant);
        return (
          200,
          {
            'cursor': _instant,
            'rows': [
              {
                'entity': 'transaction',
                'id': _id,
                'clientUpdatedAt': _instant,
                'updatedAt': _instant,
                'ownerId': _id,
                'isDeleted': true,
                'data': {
                  ..._transaction,
                  'transferRate': _rate,
                  'createdBy': _id,
                  'lastEditedBy': _id,
                },
              },
              {
                'entity': 'category',
                'id': _category,
                'clientUpdatedAt': _instant,
                'updatedAt': _instant,
                'ownerId': null,
                'isDeleted': false,
                'data': {
                  'type': 'expense',
                  'appliesToAllWallets': true,
                  'systemKey': 'expense.other',
                },
              },
            ],
          },
        );
      });

      final snapshot = await api.pullSync(xAppVersion: 1, cursor: _instant);
      expect(snapshot.cursor, _instant);
      final [transaction, category] = snapshot.rows;
      expect(transaction.ownerId, _id);
      expect(transaction.updatedAt, _instant);
      final change = transaction.change as SyncTransactionChange;
      expect(change.isDeleted, isTrue);
      expect(change.data.amountMinor, _amount);
      expect(change.data.localDate, '2026-12-25');
      expect(change.data.occurredAt, _instant);
      expect(change.data.transferRate, _rate);
      expect(change.data.createdBy, _id);
      expect(category.ownerId, isNull);
      expect(
        (category.change as SyncCategoryChange).data.systemKey,
        'expense.other',
      );
    },
  );

  test(
    'push preserves order, excludes server fields and decodes rejection data',
    () async {
      final api = _api((request, body) {
        expect(request.method, 'POST');
        expect(request.path, '/api/v1/sync/push');
        expect(request.headers['X-App-Version'], 1);
        expect(request.headers['Idempotency-Key'], _key);

        expect(body, {
          'changes': [
            {
              'entity': 'transaction',
              'id': _id,
              'clientUpdatedAt': _instant,
              'isDeleted': false,
              'data': {..._transaction, 'origin': 'openingBalance'},
            },
            {
              'entity': 'preferences',
              'id': _id,
              'clientUpdatedAt': _instant,
              'isDeleted': false,
              'data': {
                'baseCurrency': 'VND',
                'weekStartsOn': 1,
                'language': 'vi',
              },
            },
          ],
        });

        return (
          200,
          {
            'results': [
              {
                'index': 0,
                'id': _id,
                'status': 'rejected',
                'reason': 'invalid_transaction',
                'walletId': _wallet,
                'localDate': '2026-12-25',
                'amountMinor': _amount,
              },
              {'index': 1, 'id': _id, 'status': 'accepted'},
            ],
          },
        );
      });

      final result = await api.pushSync(
        xAppVersion: 1,
        idempotencyKey: _key,
        body: SyncPush(
          changes: [
            SyncTransactionChange(
              id: _id,
              clientUpdatedAt: _instant,
              isDeleted: false,
              data: SyncTransaction.fromJson({
                ..._transaction,
                'origin': 'openingBalance',
                'transferRate': _rate,
                'createdBy': _id,
                'lastEditedBy': _id,
              }),
            ),
            const SyncPreferencesChange(
              id: _id,
              clientUpdatedAt: _instant,
              isDeleted: false,
              data: SyncPreferences(
                baseCurrency: 'VND',
                weekStartsOn: 1,
                language: SyncPreferencesLanguage.vi,
              ),
            ),
          ],
        ),
      );
      expect(result.results[0].reason, SyncResultReason.invalidTransaction);
      expect(result.results[0].amountMinor, _amount);
      expect(result.results[0].localDate, '2026-12-25');
      expect(result.results[0].walletId, _wallet);
      expect(result.results[1].status, SyncResultStatus.accepted);
    },
  );

  test('an omitted update field differs from an explicit null', () {
    expect(const UpdateCategoryRequest(hiddenFromCreation: true).toJson(), {
      'hiddenFromCreation': true,
    });
    expect(
      const UpdateCategoryRequest(walletIds: NullableField(null)).toJson(),
      {'walletIds': null},
    );
  });
}

OurMoneyApi _api((int, Object) Function(RequestOptions, Object?) respond) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example.test',
      headers: {'Authorization': 'Bearer test'},
    ),
  );
  dio.httpClientAdapter = _Adapter(respond);
  addTearDown(() => dio.close(force: true));
  return OurMoneyApi(dio);
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final (int, Object) Function(RequestOptions, Object?) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = requestStream == null
        ? null
        : jsonDecode(await utf8.decoder.bind(requestStream).join());
    final (status, response) = respond(options, body);
    return ResponseBody.fromString(
      jsonEncode(response),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
