import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/api/client.g.dart';
import 'package:our_money/app/design_tokens.g.dart';
import 'package:our_money/app/device_settings.dart';
import 'package:our_money/app/sync_controls.dart';
import 'package:our_money/data/database.dart';
import 'package:our_money/data/sync_engine.dart';
import 'package:our_money/data/sync_store.dart';
import 'package:our_money/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('main tab navigation and system theme follow the design', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: OurMoneyApp()));
    await tester.pumpAndSettle();

    final app = find.byType(Scaffold);
    expect(Theme.of(tester.element(app)).extension<MoneyTokens>(), lightTokens);
    expect(
      tester.getSize(find.bySemanticsLabel('Add transaction')),
      const Size.square(navAddSize),
    );
    await tester.tap(find.text('Debt'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Debt'), findsWidgets);

    await tester.tap(find.text('Budget'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Debt'), findsWidgets);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Transactions'), findsOneWidget);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(app)).extension<MoneyTokens>(), darkTokens);
  });

  testWidgets('theme and Vietnamese selection persist across app launches', (
    tester,
  ) async {
    final storage = _MemoryPreferences();
    Future<void> launch() async {
      final restored = await DevicePreferences.load(storage);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesStorageProvider.overrideWithValue(storage),
            initialPreferencesProvider.overrideWithValue(restored),
          ],
          child: const OurMoneyApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    await launch();
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếng Việt'));
    await tester.pumpAndSettle();
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Tối'), findsOneWidget);
    final settingsContext = tester.element(find.text('Cài đặt'));
    expect(
      MaterialLocalizations.of(settingsContext).backButtonTooltip,
      'Quay lại',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await launch();

    expect(find.text('Giao dịch'), findsOneWidget);
    final theme = Theme.of(tester.element(find.byType(Scaffold)));
    expect(theme.extension<MoneyTokens>(), darkTokens);
  });

  testWidgets('Vietnamese navigation fits a narrow portrait screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
    expect(find.text('Ngân sách'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('open, Transactions pull and Settings full resync start sync', (
    tester,
  ) async {
    final engine = _SyncEngine();
    addTearDown(engine.store.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [syncEngineProvider.overrideWithValue(engine)],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(engine.fullRequests, [false]);

    await tester.drag(find.byType(ListView), const Offset(0, 360));
    await tester.pumpAndSettle();
    expect(engine.fullRequests, [false, false]);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full resync'));
    await tester.pumpAndSettle();
    expect(engine.fullRequests, [false, false, true]);
    expect(find.text('Full resync complete.'), findsOneWidget);
  });

  testWidgets('rejection notice displays exact money and can be dismissed', (
    tester,
  ) async {
    final engine = _SyncEngine();
    addTearDown(engine.store.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [syncEngineProvider.overrideWithValue(engine)],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();

    engine.store.rejections.add(
      const SyncRejection(
        id: 12,
        amountMinor: 9223372036854775807,
        currency: 'VND',
        localDate: '2026-12-25',
        wallet: 'Cash',
        reason: 'invalid_transaction',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('A change could not be synced'), findsOneWidget);
    expect(find.text('Amount: 9,223,372,036,854,775,807 VND'), findsOneWidget);
    expect(find.text('Date: Dec 25, 2026'), findsOneWidget);
    expect(find.text('Wallet: Cash'), findsOneWidget);
    expect(find.text('Reason: The transaction is invalid.'), findsOneWidget);

    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(engine.store.dismissed, [12]);
    expect(find.text('A change could not be synced'), findsNothing);
  });
}

class _SyncEngine implements SyncEngine {
  @override
  final _NoticeStore store = _NoticeStore();

  final fullRequests = <bool>[];

  @override
  Future<SyncFailure?> sync({bool full = false}) async {
    fullRequests.add(full);
    return null;
  }

  @override
  Future<void> saveEdits(List<SyncChange> changes) =>
      throw UnsupportedError('The shell has no ledger editor');
}

class _NoticeStore implements SyncStore {
  final rejections = StreamController<SyncRejection?>.broadcast();
  final dismissed = <int>[];

  @override
  Stream<SyncRejection?> watchRejection() => rejections.stream;

  @override
  Future<void> dismissRejection(int id) async {
    dismissed.add(id);
    rejections.add(null);
  }

  Future<void> close() => rejections.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryPreferences implements SharedPreferencesAsync {
  final _values = <String, String>{};

  @override
  Future<String?> getString(String key) async => _values[key];

  @override
  Future<void> setString(String key, String value) async =>
      _values[key] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
