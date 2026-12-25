import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/category_layout.dart';
import '../data/database.dart';
import '../data/sync_store.dart';
import 'category_names.dart';
import 'ledger_ui.dart';

class CategoryEditor extends ConsumerStatefulWidget {
  const CategoryEditor({super.key, this.category, this.type = 'expense'});
  final CategoryRow? category;
  final String type;

  @override
  ConsumerState<CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<CategoryEditor> {
  late final _name = TextEditingController(text: widget.category?.name);
  late var _type = widget.category?.type ?? widget.type;
  late var _icon =
      widget.category?.icon ?? widget.category?.systemKey ?? 'basic.star';
  late var _parent = widget.category?.parentId;
  var _hidden = false;
  var _allWallets = true;
  var _saving = false;
  var _initialized = false;
  final _walletIds = <String>{};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _initialize(CategoryCatalog catalog) {
    if (_initialized) return;
    _initialized = true;
    final category = widget.category;
    if (category == null) return;
    _hidden = catalog.hidden(category);
    _allWallets =
        category.appliesToAllWallets &&
        catalog.settings[category.id]?.restrictSystemWallets != true;
    _walletIds.addAll(catalog.wallets[category.id] ?? const {});
  }

  Future<void> _save() async {
    final service = ref.read(ledgerServiceProvider);
    if (service == null || _saving) return;
    setState(() => _saving = true);
    final saved = await performEdit(
      context,
      () => service.saveCategory(
        id: widget.category?.id,
        type: _type,
        name: _name.text,
        icon: _icon,
        parentId: _parent,
        hidden: _hidden,
        walletIds: _allWallets ? null : _walletIds,
      ),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  Future<void> _merge(
    LedgerSnapshot data,
    CategoryCatalog catalog,
    CategoryRow category,
  ) async {
    final copy = context.copy;
    final service = ref.read(ledgerServiceProvider);
    if (service == null) return;
    final rows = data.transactions.values.where(
      (row) => !row.isDeleted && row.categoryId == category.id,
    );
    final wallets = rows.map((row) => row.walletId).toSet();
    final targets = catalog.layout.rows.where(
      (row) =>
          row.id != category.id &&
          row.type == category.type &&
          (row.appliesToAllWallets &&
                  catalog.settings[row.id]?.restrictSystemWallets != true ||
              wallets.every(
                (id) => catalog.wallets[row.id]?.contains(id) == true,
              )),
    );
    final target = await chooseItem(
      context,
      copy.mergeCategory,
      targets.map((row) => (value: row, label: categoryName(copy, row))),
    );
    if (target == null || !mounted) return;
    if (!await confirmLedger(
          context,
          copy.mergeCategory,
          '${categoryName(copy, category)} → ${categoryName(copy, target)}\n${recordImpact(context, data, wallets, rows.length)}',
          action: copy.merge,
        ) ||
        !mounted) {
      return;
    }
    if (await performEdit(
          context,
          () => service.mergeCategories(category.id, target.id),
        ) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _delete(
    LedgerSnapshot data,
    CategoryCatalog catalog,
    CategoryRow category,
  ) async {
    final copy = context.copy;
    final entries = data.transactions.values.where(
      (row) => !row.isDeleted && row.categoryId == category.id,
    );
    if (entries.isNotEmpty) {
      final canMerge = await confirmLedger(
        context,
        copy.deleteCategory,
        '${copy.syncReasonCategoryInUse}\n${recordImpact(context, data, entries.map((row) => row.walletId), entries.length)}',
        action: copy.merge,
      );
      if (canMerge && mounted) await _merge(data, catalog, category);
      return;
    }
    final promotes = catalog.layout.rows.any(
      (row) => row.parentId == category.id,
    );
    if (!await confirmLedger(
          context,
          copy.deleteCategory,
          '${recordImpact(context, data, const [], 0)}${promotes ? '\n${copy.childPromotion}' : ''}',
        ) ||
        !mounted) {
      return;
    }
    final service = ref.read(ledgerServiceProvider);
    if (service != null &&
        await performEdit(context, () => service.deleteCategory(category.id)) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(ledgerProvider).asData?.value;
    final copy = context.copy;
    final category = widget.category;
    final system = category?.systemKey != null;
    final catalog = data == null
        ? null
        : CategoryCatalog(data.categorySnapshot);
    if (catalog != null) _initialize(catalog);
    final parents = catalog?.layout.rows.where(
      (row) =>
          row.parentId == null && row.type == _type && row.id != category?.id,
    );
    final currentParent = catalog?.layout.byId[_parent];
    final changeParent =
        catalog?.layout.rows.any(
          (row) => category != null && row.parentId == category.id,
        ) ==
        false;
    return LedgerForm(
      title: category == null ? copy.addCategory : copy.editCategory,
      busy: _saving,
      save: data == null ? null : _save,
      sections: [
        LedgerSection(
          children: [
            LedgerRow(
              title: system ? categoryName(copy, category!) : copy.icon,
              leading: LedgerAvatar(asset: _icon),
              onTap: system
                  ? null
                  : () async {
                      final next = await chooseIcon(context, ref);
                      if (next != null && mounted) setState(() => _icon = next);
                    },
            ),
            if (!system)
              LedgerField(controller: _name, label: copy.enterCategoryName),
          ],
        ),
        if (category == null)
          LedgerTabs(
            items: {'expense': copy.expense, 'income': copy.income},
            value: _type,
            select: (type) => setState(() {
              _type = type;
              _parent = null;
            }),
          )
        else
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.type,
                trailing: Text(categoryTypeName(copy, _type)),
              ),
            ],
          ),
        if (_type != 'debt')
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.parentCategory,
                subtitle: currentParent == null
                    ? copy.noParent
                    : categoryName(copy, currentParent),
                onTap: system || parents == null || !changeParent
                    ? null
                    : () async {
                        final picked = await chooseItem(
                          context,
                          copy.parentCategory,
                          [
                            (value: '', label: copy.noParent),
                            for (final row in parents)
                              (value: row.id, label: categoryName(copy, row)),
                          ],
                        );
                        if (picked != null && mounted) {
                          setState(
                            () => _parent = picked.isEmpty ? null : picked,
                          );
                        }
                      },
              ),
            ],
          ),
        LedgerSection(
          children: [
            LedgerSwitch(
              text: copy.applyAllWallets,
              value: _allWallets,
              onChanged: (value) => setState(() => _allWallets = value),
            ),
            if (!_allWallets && data != null)
              for (final wallet in data.wallets.values)
                if (!wallet.isDeleted &&
                    (!wallet.isArchived || _walletIds.contains(wallet.id)))
                  CheckboxListTile(
                    value: _walletIds.contains(wallet.id),
                    title: Text(wallet.name),
                    secondary: LedgerAvatar(
                      asset: wallet.icon ?? 'basic.wallet',
                    ),
                    onChanged: (selected) => setState(() {
                      if (selected == true) {
                        _walletIds.add(wallet.id);
                      } else {
                        _walletIds.remove(wallet.id);
                      }
                    }),
                  ),
            if (category != null)
              LedgerSwitch(
                text: copy.hideCreation,
                value: _hidden,
                onChanged: (value) => setState(() => _hidden = value),
              ),
          ],
        ),
        if (category != null &&
            _type != 'debt' &&
            catalog != null &&
            data != null)
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.mergeCategory,
                leading: const Icon(Icons.merge_type),
                onTap: () => _merge(data, catalog, category),
              ),
              if (!system)
                LedgerRow(
                  title: copy.deleteCategory,
                  leading: Icon(
                    Icons.delete_outline,
                    color: context.tokens.outflow,
                  ),
                  subtitle: copy.entryCount(
                    data.transactions.values
                        .where(
                          (row) =>
                              !row.isDeleted && row.categoryId == category.id,
                        )
                        .length,
                  ),
                  onTap: () => _delete(data, catalog, category),
                ),
            ],
          ),
      ],
    );
  }
}
