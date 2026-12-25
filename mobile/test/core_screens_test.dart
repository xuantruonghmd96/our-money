import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/api/client.g.dart';
import 'package:our_money/app/activity_page.dart';
import 'package:our_money/app/contacts.dart';
import 'package:our_money/app/device_settings.dart';
import 'package:our_money/app/ledger_ui.dart';
import 'package:our_money/app/report_view.dart';
import 'package:our_money/app/sync_controls.dart';
import 'package:our_money/data/database.dart';
import 'package:our_money/data/sync_store.dart';
import 'package:our_money/main.dart';

const _account = '01942abe-0000-7000-8000-000000000001';
const _cash = '01942abe-0000-7000-8000-000000000002';
const _category = '01942abe-0000-7000-8000-000000000003';
const _person = '01942abe-0000-7000-8000-000000000004';
const _stamp = '2026-01-02T03:00:00Z';

class _OfflineApi extends OurMoneyApi {
  _OfflineApi() : super(Dio());
  DioException _offline() => DioException.connectionError(
    requestOptions: RequestOptions(),
    reason: 'offline',
  );

  @override
  Future<SyncSnapshot> pullSync({
    required int xAppVersion,
    String? cursor,
  }) async => throw _offline();

  @override
  Future<SyncPushResult> pushSync({
    required int xAppVersion,
    required String idempotencyKey,
    required SyncPush body,
  }) async => throw _offline();
}

class _Contacts implements ContactsReader {
  int requests = 0;
  @override
  Future<List<String>?> names({bool request = false}) async {
    if (!request) return null;
    requests++;
    return requests == 1 ? null : ['Alex Chen', 'HÒA', 'Alyssa'];
  }
}

Future<SyncStore> _launch(
  WidgetTester tester,
  _Contacts contacts, {
  bool dark = false,
  Size screen = const Size(390, 844),
  double textScale = 1,
  List<(SyncChange, String?)> extra = const [],
}) async {
  tester.view.physicalSize = screen;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  final database = MoneyDatabase.forAccount(
    _account,
    executor: NativeDatabase.memory(),
  );
  final store = SyncStore(database);
  final rows = <(SyncChange, String?)>[
    ...extra,
    (
      const SyncPreferencesChange(
        id: _account,
        clientUpdatedAt: _stamp,
        isDeleted: false,
        data: SyncPreferences(
          baseCurrency: 'VND',
          weekStartsOn: 1,
          language: SyncPreferencesLanguage.en,
        ),
      ),
      null,
    ),
    (
      const SyncCategoryChange(
        id: _category,
        clientUpdatedAt: _stamp,
        isDeleted: false,
        data: SyncCategory(
          type: SyncCategoryType.expense,
          appliesToAllWallets: true,
          systemKey: 'expense.other',
        ),
      ),
      null,
    ),
    (
      const SyncWalletChange(
        id: _cash,
        clientUpdatedAt: _stamp,
        isDeleted: false,
        data: SyncWallet(
          name: 'Cash',
          type: SyncWalletType.regular,
          currency: 'VND',
          icon: 'basic.cash',
          isArchived: false,
          excludeFromTotal: false,
        ),
      ),
      _account,
    ),
    (
      const SyncParticipantChange(
        id: _person,
        clientUpdatedAt: _stamp,
        isDeleted: false,
        data: SyncParticipant(name: 'Hòa'),
      ),
      _account,
    ),
  ];
  await tester.runAsync(() async {
    final initial = await store.beginPull(full: true);
    final applied = await store.applySnapshot(
      SyncSnapshot(
        cursor: _stamp,
        rows: [
          for (final (change, owner) in rows)
            SyncRow.fromJson({
              ...change.toJson(),
              'updatedAt': _stamp,
              'ownerId': owner,
            }),
        ],
      ),
      initial,
    );
    expect(applied, isTrue);
  });
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    final close = database.close();
    await tester.pump(const Duration(seconds: 1));
    await close;
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        syncSessionProvider.overrideWithValue((
          database: database,
          api: _OfflineApi(),
          appVersion: 1,
        )),
        contactsProvider.overrideWithValue(contacts),
      ],
      child: const OurMoneyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'shows projected Future balance and prompts for the wallet action',
    (tester) async {
      final next = DateTime.now()
          .add(const Duration(days: 2))
          .toIso8601String()
          .substring(0, 10);
      await _launch(
        tester,
        _Contacts(),
        extra: [
          (
            SyncTransactionChange(
              id: '01942abe-0000-7000-8000-000000000005',
              clientUpdatedAt: _stamp,
              isDeleted: false,
              data: SyncTransaction(
                walletId: _cash,
                categoryId: _category,
                amountMinor: 32000,
                occurredAt: '${next}T12:00:00Z',
                localDate: next,
                includeInReports: true,
                reportFlagOverridden: false,
              ),
            ),
            _account,
          ),
        ],
      );
      final header = find.byKey(const ValueKey('activity-balance'));
      expect(tester.widget<Text>(header).data, '0 ₫');
      await _tap(tester, find.text('FUTURE'));
      expect(tester.widget<Text>(header).data, '−32,000 ₫');
      await _tap(tester, find.byTooltip('More options'));
      await _tap(tester, find.text('Edit balance'));
      expect(find.text('Choose a wallet'), findsOneWidget);
      await _tap(tester, find.text('Cash'));
      expect(find.byTooltip('Previous day'), findsOneWidget);
      expect(find.byTooltip('Next day'), findsOneWidget);
    },
  );

  testWidgets(
    'the trend keeps its keyboard selection safe when a year disappears',
    (tester) async {
      SyncTransactionChange activity(
        String suffix,
        String date,
        int amount, {
        bool deleted = false,
      }) => SyncTransactionChange(
        id: '01942abe-0000-7000-8000-0000000000$suffix',
        clientUpdatedAt: _stamp,
        isDeleted: deleted,
        data: SyncTransaction(
          walletId: _cash,
          categoryId: _category,
          amountMinor: amount,
          occurredAt: '${date}T12:00:00Z',
          localDate: date,
          includeInReports: true,
          reportFlagOverridden: false,
        ),
      );
      final oldest = activity('11', '2024-01-01', 9000);
      final newest = activity('13', '2026-11-01', 3000);
      final store = await _launch(
        tester,
        _Contacts(),
        extra: [(oldest, _account), (newest, _account)],
      );
      await _tap(tester, find.byTooltip('Select period'));
      await _tap(tester, find.text('All time'));
      await _tap(tester, find.text('View report'));
      final category = find.widgetWithText(LedgerRow, 'Other');
      await tester.ensureVisible(category);
      final focus = tester.widget<LedgerRow>(category).focusNode!;
      await _tap(tester, category);
      final bar = find.bySemanticsLabel(RegExp(r'^2024,'));
      await _tap(tester, bar);
      // Give the focused bar the arrow event, as with a hardware keyboard.
      final barInk = find.descendant(of: bar, matching: find.byType(InkWell));
      final focusContext = tester.element(barInk);
      final focusNode = Focus.maybeOf(focusContext);
      if (focusNode != null) focusNode.requestFocus();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      final lastBar = find.bySemanticsLabel(RegExp(r'^2026,'));
      await _tap(tester, lastBar);
      await tester.runAsync(
        () => store.saveEdits([
          activity('13', '2026-11-01', 3000, deleted: true),
        ]),
      );
      await tester.pumpAndSettle();
      expect(lastBar, findsNothing);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byType(BackButton).last);
      expect(focus.hasFocus, isTrue);
    },
  );

  testWidgets('uses major currency units for report grid labels', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: OurMoneyApp()));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold));
    expect(reportAxisLabel(context, BigInt.from(2000), 'USD'), '20');
    expect(reportAxisLabel(context, BigInt.from(2050), 'USD'), '20.50');
    expect(reportAxisLabel(context, BigInt.from(125000), 'USD'), '1.3K');
    expect(reportAxisLabel(context, BigInt.from(2000), 'VND'), '2K');
  });

  testWidgets(
    'wallet, transfer and report screens fit narrow portrait with large text',
    (tester) async {
      await _launch(
        tester,
        _Contacts(),
        screen: const Size(320, 640),
        textScale: 2,
        dark: true,
      );
      await _tap(tester, find.text('Account'));
      await _tap(tester, find.text('Wallets'));
      expect(find.text('Total balance'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.text('Transactions'));
      await _tap(tester, find.byTooltip('More options'));
      await _tap(tester, find.text('Transfer money'));
      await _tap(tester, find.text('Cash'));
      expect(find.text('Transfer money'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byType(CloseButton));
      await tester.ensureVisible(find.text('View report'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('View report'));
      expect(find.text('Opening balance'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Android contacts channel keeps permission checks separate from requests',
    () async {
      const channel = MethodChannel('our_money/contacts');
      final methods = <String>[];
      var granted = false;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        return granted ? ['Name only'] : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      const reader = AndroidContacts();
      expect(await reader.names(), isNull);
      expect(await reader.names(request: true), isNull);
      granted = true;
      expect(await reader.names(request: true), ['Name only']);
      granted = false;
      expect(await reader.names(), isNull);
      expect(methods, ['names', 'request', 'request', 'names']);
    },
  );

  testWidgets('a manual note matching a generated note remains verbatim', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialPreferencesProvider.overrideWithValue(
            const DevicePreferences(locale: Locale('vi')),
          ),
        ],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold));
    final row = TransactionRow(
      id: _person,
      ownerId: _account,
      clientUpdatedAt: DateTime.parse(_stamp),
      isDeleted: false,
      walletId: _cash,
      categoryId: _category,
      amountMinor: 12,
      occurredAt: DateTime.parse(_stamp),
      localDate: '2026-01-02',
      note: 'Opening balance',
      includeInReports: true,
      reportFlagOverridden: false,
    );
    expect(entryNote(context, row), 'Opening balance');
  });

  testWidgets('money validates grouping before removing separators', (
    tester,
  ) async {
    for (final locale in [const Locale('en'), const Locale('vi')]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(locale),
          overrides: [
            initialPreferencesProvider.overrideWithValue(
              DevicePreferences(locale: locale),
            ),
          ],
          child: const OurMoneyApp(),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(Scaffold));
      final vi = locale.languageCode == 'vi';
      expect(parseMoney(context, vi ? '1.25' : '1,25', 'USD'), isNull);
      expect(parseMoney(context, vi ? '1.234,56' : '1,234.56', 'USD'), 123456);
      expect(parseMoney(context, vi ? '12,34' : '12.34', 'RSD'), 1234);
      expect(parseMoney(context, '9223372036854775808', 'VND'), isNull);
    }
  });

  test(
    'offline icon choices only include packs available to every account',
    () {
      IconAsset item(String pack) => IconAsset({
        'pack': pack,
        'key': 'test.$pack',
        'label': pack,
        'file': 'wallet.svg',
      });
      expect(
        [
          'basic',
          'system',
          'banks',
          'ewallets',
        ].map((pack) => item(pack).availableOffline),
        everyElement(isTrue),
      );
      expect(
        [
          'travel',
          'celebrations',
          'culture',
          'lifestyle',
          'finance',
        ].map((pack) => item(pack).availableOffline),
        everyElement(isFalse),
      );
    },
  );

  testWidgets(
    'saves a transaction offline and opens the local report in portrait',
    (tester) async {
      await _launch(tester, _Contacts(), dark: true);
      await _tap(tester, find.bySemanticsLabel('Add transaction'));
      await tester.enterText(_field('Amount'), '12000');
      await _tap(tester, find.text('Choose category'));
      await _tap(tester, find.text('Other'));
      await tester.enterText(_field('Write note'), 'Lunch');
      await _tap(tester, find.text('Save'));
      expect(find.text('Lunch'), findsOneWidget);
      expect(find.text('12,000'), findsWidgets);

      await _tap(tester, find.text('View report'));
      expect(find.text('Opening balance'), findsOneWidget);
      expect(find.text('Ending balance'), findsOneWidget);
      expect(find.text('−12,000'), findsWidgets);
      expect(find.text('Other'), findsOneWidget);
      await _tap(tester, find.text('Other'));
      expect(find.text('Average'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'contacts request is optional and both lists filter while typing',
    (tester) async {
      final contacts = _Contacts();
      await _launch(tester, contacts);
      await _tap(tester, find.bySemanticsLabel('Add transaction'));
      await _tap(tester, find.text('With'));
      expect(find.text('Hòa'), findsOneWidget);
      expect(contacts.requests, 0);
      await _tap(tester, find.text('Allow access to contacts'));
      expect(contacts.requests, 1);
      expect(find.textContaining('Contacts access is off'), findsOneWidget);
      expect(_field('Type a name'), findsOneWidget);
      await _tap(tester, find.text('Allow access to contacts'));
      expect(contacts.requests, 2);
      expect(find.text('HÒA'), findsNothing);
      expect(find.text('Alex Chen'), findsOneWidget);
      await tester.enterText(_field('Type a name'), 'Ale');
      await tester.pumpAndSettle();
      expect(find.text('Hòa'), findsNothing);
      expect(find.text('Alyssa'), findsNothing);
      expect(find.text('Alex Chen'), findsOneWidget);
      expect(find.text('Add “Ale”'), findsOneWidget);
      await _tap(tester, find.text('Alex Chen'));
      expect(find.text('Alex Chen'), findsOneWidget);
    },
  );
}
