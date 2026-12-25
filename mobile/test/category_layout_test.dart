import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/api/client.g.dart';
import 'package:our_money/app/categories_page.dart';
import 'package:our_money/data/category_layout.dart';
import 'package:our_money/data/database.dart';
import 'package:our_money/data/sync_store.dart';
import 'package:our_money/main.dart';

const account = '00000000-0000-7000-8000-000000000001';
const food = '00000000-0000-7000-8000-000000000002';
const transport = '00000000-0000-7000-8000-000000000003';
const groceries = '00000000-0000-7000-8000-000000000004';
const lunch = '00000000-0000-7000-8000-000000000005';
const snacks = '00000000-0000-7000-8000-000000000006';
const parking = '00000000-0000-7000-8000-000000000007';
const wallet = '00000000-0000-7000-8000-000000000008';
const takeout = '00000000-0000-7000-8000-000000000009';

final timestamp = DateTime.utc(2026, 12, 24);

CategoryRow category(
  String id,
  String name, {
  String? parent,
  String? systemKey,
  bool allWallets = true,
}) => CategoryRow(
  id: id,
  ownerId: systemKey == null ? account : null,
  clientUpdatedAt: timestamp,
  isDeleted: false,
  type: 'expense',
  name: systemKey == null ? name : null,
  parentId: parent,
  appliesToAllWallets: allWallets,
  systemKey: systemKey,
);

final foods = [
  category(food, 'Food', allWallets: false),
  category(transport, 'Transport', systemKey: 'expense.transport'),
  category(groceries, 'Groceries', parent: food),
  category(lunch, 'Lunch', parent: food),
  category(snacks, 'Snacks', parent: food),
  category(parking, 'Parking', parent: food),
  category(takeout, 'Takeout', parent: food),
];

void main() {
  test(
    'a pending move keeps the category visible if its destination disappears',
    () {
      final catalog = CategoryCatalog((
        categories: foods.where((row) => row.id != transport).toList(),
        settings: [],
        assignments: [],
        preferences: AccountPreferencesRow(
          id: account,
          clientUpdatedAt: timestamp,
          isDeleted: false,
          baseCurrency: 'VND',
          weekStartsOn: 1,
          language: 'en',
          categoryArrangementJson: jsonEncode(
            const CategoryArrangementRequest(
              orderedIds: [transport, groceries],
              parentChanges: [
                CategoryParentChange(
                  categoryId: groceries,
                  parentId: transport,
                ),
              ],
            ).toJson(),
          ),
        ),
      ));
      expect(catalog.layout.byId[groceries]!.parentId, food);
      expect(
        catalog.layout.branches('expense').single.children.map((row) => row.id),
        contains(groceries),
      );
    },
  );

  test(
    'offline moves keep the pending tree and queue one atomic arrangement',
    () async {
      final db = MoneyDatabase.forAccount(
        account,
        executor: NativeDatabase.memory(),
      );
      addTearDown(db.close);
      final store = SyncStore(db);
      await db
          .into(db.accountPreferences)
          .insert(
            AccountPreferencesCompanion.insert(
              id: account,
              clientUpdatedAt: timestamp,
              baseCurrency: 'VND',
              weekStartsOn: 1,
              language: 'vi',
            ),
          );
      for (final row in foods) {
        await db
            .into(db.categories)
            .insert(
              CategoriesCompanion.insert(
                id: row.id,
                ownerId: Value(row.ownerId),
                clientUpdatedAt: timestamp,
                type: row.type,
                name: Value(row.name),
                parentId: Value(row.parentId),
                systemKey: Value(row.systemKey),
                appliesToAllWallets: row.appliesToAllWallets,
              ),
            );
      }
      final original = CategoryCatalog(await store.watchCategories().first)
          .layout;
      final moved = original.move((
        source: groceries,
        target: transport,
        position: DropPosition.inside,
      ));
      await store.saveCategoryArrangement(moved.changesFrom(original));
      final pending = CategoryCatalog(await store.watchCategories().first)
          .layout;
      expect(pending.byId[groceries]!.parentId, transport);
      expect(
        pending.canMove((
          source: transport,
          target: food,
          position: DropPosition.inside,
        )),
        isFalse,
      );

      final promoted = pending.move((
        source: groceries,
        target: food,
        position: DropPosition.before,
      ));
      await store.saveCategoryArrangement(promoted.changesFrom(pending));
      final after = CategoryCatalog(await store.watchCategories().first).layout;
      expect(after.byId[groceries]!.parentId, isNull);
      expect(after.branches('expense').first.parent.id, groceries);
      final push =
          (await store.nextPush())!.body.changes.single
              as SyncPreferencesChange;
      final submitted =
          push.toJson(forRequest: true)['data'] as Map<String, dynamic>;
      expect(submitted['categoryArrangement'], {
        'orderedIds': after.order,
        'parentChanges': [
          {'categoryId': groceries, 'parentId': null},
        ],
      });
      expect(submitted.containsKey('categoryOrder'), isFalse);
    },
  );

  testWidgets(
    'Android management and the wallet-filtered picker use expandable branches',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final catalog = CategoryCatalog((
        categories: foods,
        settings: [
          CategorySettingRow(
            id: 'hidden',
            ownerId: account,
            clientUpdatedAt: timestamp,
            isDeleted: false,
            categoryId: parking,
            hiddenFromCreation: true,
            restrictSystemWallets: false,
          ),
        ],
        assignments: [],
        preferences: null,
      ));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoryCatalogProvider.overrideWith(
              (ref) => Stream.value(catalog),
            ),
          ],
          child: const OurMoneyApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();
      expect(find.text('Show more...'), findsOneWidget);
      expect(find.text('Parking'), findsOneWidget);
      expect(find.text('Snacks'), findsNothing);
      await tester.tap(find.text('Show more...'));
      await tester.pumpAndSettle();
      expect(find.text('Snacks'), findsOneWidget);
      expect(find.text('Show more...'), findsNothing);
      expect(find.text('Show less'), findsNothing);

      await tester.tap(find.text('Reorder categories'));
      await tester.pumpAndSettle();
      final source = tester.getCenter(find.byTooltip('Move Groceries'));
      final target = tester.getCenter(find.text('Transport'));
      final gesture = await tester.startGesture(source);
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.moveTo(target);
      await tester.pump();
      expect(find.text('New parent'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Groceries')).dy,
        greaterThan(tester.getTopLeft(find.text('Transport')).dy),
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(Scaffold));
      final selection = showTransactionCategoryPicker(
        context,
        type: 'expense',
        walletId: wallet,
      );
      await tester.pumpAndSettle();
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Parking'), findsNothing);
      expect(find.text('Snacks'), findsOneWidget);
      expect(find.text('Takeout'), findsNothing);
      await tester.tap(find.text('Show more...'));
      await tester.pumpAndSettle();
      expect(find.text('Takeout'), findsOneWidget);
      expect(find.text('Show more...'), findsNothing);
      expect(find.text('Show less'), findsNothing);
      await tester.tap(find.text('Takeout'));
      await tester.pumpAndSettle();
      expect((await selection)?.id, takeout);
    },
  );
}
