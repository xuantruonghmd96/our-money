import 'package:drift/drift.dart';

import '../api/client.g.dart';
import 'database.dart';
import 'sync_store.dart';

const categoryTypes = ['expense', 'income', 'debt'];
const _debtKeys = ['debt.lend', 'debt.collect', 'debt.borrow', 'debt.repay'];

enum DropPosition { before, after, inside }

typedef CategoryMove = ({String source, String target, DropPosition position});
typedef CategoryBranch = ({
  CategoryRow parent,
  bool selectable,
  List<CategoryRow> children,
});

class CategoryCatalog {
  CategoryCatalog(CategorySnapshot snapshot)
    : settings = {for (final row in snapshot.settings) row.categoryId: row},
      wallets = _groupWallets(snapshot.assignments),
      layout = _readLayout(snapshot);

  final Map<String, CategorySettingRow> settings;
  final Map<String, Set<String>> wallets;
  final CategoryLayout layout;

  bool hidden(CategoryRow row) => settings[row.id]?.hiddenFromCreation ?? false;

  bool available(CategoryRow row, String walletId) =>
      !hidden(row) && coversWallet(row, walletId);

  bool coversWallet(CategoryRow row, String walletId) =>
      (row.appliesToAllWallets &&
          settings[row.id]?.restrictSystemWallets != true) ||
      (wallets[row.id]?.contains(walletId) ?? false);

  static Map<String, Set<String>> _groupWallets(List<CategoryWalletRow> rows) {
    final grouped = <String, Set<String>>{};
    for (final row in rows) {
      (grouped[row.categoryId] ??= {}).add(row.walletId);
    }
    return grouped;
  }

  static CategoryLayout _readLayout(CategorySnapshot snapshot) {
    final confirmedOrder = snapshot.preferences?.categoryOrder ?? [];
    final arrangement = snapshot.preferences?.categoryArrangement;
    if (arrangement == null) {
      return CategoryLayout(snapshot.categories, confirmedOrder);
    }
    final overrides = {
      for (final change in arrangement.parentChanges)
        change.categoryId: change.parentId,
    };
    final layout = CategoryLayout([
      for (final row in snapshot.categories)
        if (overrides.containsKey(row.id))
          row.copyWith(parentId: Value(overrides[row.id]))
        else
          row,
    ], {...arrangement.orderedIds, ...confirmedOrder}.toList());

    // A pull can make a pending destination unavailable before its push is settled.
    final valid = layout.rows.every((row) {
      final parent = layout.byId[row.parentId];
      return row.parentId == null ||
          (parent != null &&
              parent.parentId == null &&
              parent.type == row.type);
    });
    return valid ? layout : CategoryLayout(snapshot.categories, confirmedOrder);
  }
}

class CategoryLayout {
  CategoryLayout(this.rows, this.order)
    : byId = {for (final row in rows) row.id: row},
      _rank = {for (var i = 0; i < order.length; i++) order[i]: i};

  final List<CategoryRow> rows;
  final List<String> order;
  final Map<String, CategoryRow> byId;
  final Map<String, int> _rank;

  List<CategoryBranch> branches(
    String type, {
    bool Function(CategoryRow)? eligible,
  }) {
    final matches = eligible ?? (_) => true;
    final groups = <String?, List<CategoryRow>>{};
    for (final row in rows.where((row) => row.type == type)) {
      (groups[row.parentId] ??= []).add(row);
    }
    int compare(CategoryRow a, CategoryRow b) {
      final rank = (_rank[a.id] ?? order.length).compareTo(
        _rank[b.id] ?? order.length,
      );
      if (rank != 0) return rank;
      if (type == 'debt') {
        int debtRank(CategoryRow row) {
          final index = _debtKeys.indexOf(row.systemKey ?? '');
          return index < 0 ? _debtKeys.length : index;
        }

        return debtRank(a).compareTo(debtRank(b));
      }
      if ((a.systemKey == null) != (b.systemKey == null)) {
        final privateFirst = a.parentId == null;
        return (a.systemKey == null) == privateFirst ? -1 : 1;
      }
      final systemOrder = (a.systemKey ?? '').compareTo(b.systemKey ?? '');
      if (systemOrder != 0) return systemOrder;
      final nameOrder = (a.name ?? '').compareTo(b.name ?? '');
      return nameOrder == 0 ? a.id.compareTo(b.id) : nameOrder;
    }

    final roots = (groups[null] ?? [])..sort(compare);
    return [
          for (final root in roots)
            (
              parent: root,
              selectable: matches(root),
              children: (groups[root.id] ?? []).where(matches).toList()
                ..sort(compare),
            ),
        ]
        .where((branch) => branch.selectable || branch.children.isNotEmpty)
        .toList();
  }

  List<CategoryRow> _ordered(String type) => [
    for (final branch in branches(type)) ...[branch.parent, ...branch.children],
  ];

  bool canMove(CategoryMove move) {
    final source = byId[move.source];
    final target = byId[move.target];
    if (source == null ||
        target == null ||
        source == target ||
        source.type != target.type) {
      return false;
    }
    if (move.position == DropPosition.inside && target.parentId != null) {
      return false;
    }
    final parent = move.position == DropPosition.inside
        ? target.id
        : target.parentId;
    if (parent == source.parentId) return true;
    return source.systemKey == null &&
        source.type != 'debt' &&
        parent != source.id &&
        !rows.any((row) => row.parentId == source.id);
  }

  CategoryLayout move(CategoryMove move) {
    if (!canMove(move)) return this;
    final source = byId[move.source]!;
    final target = byId[move.target]!;
    final parentId = move.position == DropPosition.inside
        ? target.id
        : target.parentId;
    final ordered = _ordered(source.type)..remove(source);
    var index = ordered.indexOf(target);
    if (move.position != DropPosition.before) {
      index++;
      if (move.position == DropPosition.inside || target.parentId == null) {
        while (index < ordered.length && ordered[index].parentId == target.id) {
          index++;
        }
      }
    }
    ordered.insert(index, source.copyWith(parentId: Value(parentId)));
    return CategoryLayout(
      [...rows.where((row) => row.type != source.type), ...ordered],
      [
        ...ordered.map((row) => row.id),
        ...order.where((id) => byId[id]?.type != source.type),
      ],
    );
  }

  CategoryArrangementRequest changesFrom(CategoryLayout original) {
    final orderedIds = <String>[];
    for (final type in categoryTypes) {
      final before = original._ordered(type);
      final after = _ordered(type);
      for (var i = 0; i < after.length; i++) {
        if (after[i].id != before[i].id ||
            after[i].parentId != before[i].parentId) {
          orderedIds.addAll(after.map((row) => row.id));
          break;
        }
      }
    }
    return CategoryArrangementRequest(
      orderedIds: orderedIds,
      parentChanges: [
        for (final row in rows)
          if (row.parentId != original.byId[row.id]?.parentId)
            CategoryParentChange(categoryId: row.id, parentId: row.parentId),
      ],
    );
  }
}
