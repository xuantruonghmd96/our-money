import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/category_layout.dart';
import '../data/database.dart';
import '../l10n/app_localizations.dart';
import 'category_names.dart';
import 'category_tree.dart';
import 'design_tokens.g.dart';
import 'sync_controls.dart';

final categoryCatalogProvider = StreamProvider.autoDispose<CategoryCatalog?>((
  ref,
) {
  final engine = ref.watch(syncEngineProvider);
  return engine?.store.watchCategories().map(CategoryCatalog.new) ??
      Stream.value(null);
});

class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  String _type = 'expense';
  CategoryLayout? _original;
  CategoryLayout? _draft;
  bool _saving = false;
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    final copy = AppLocalizations.of(context)!;
    final colors = Theme.of(context).extension<MoneyTokens>()!;
    final catalog = ref.watch(categoryCatalogProvider);
    final data = catalog.asData?.value;
    final layout = _draft ?? data?.layout;

    return Scaffold(
      appBar: AppBar(
        title: Text(copy.categories),
        backgroundColor: colors.surface,
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SyncRejectionNotice(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.dividerStrong),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    for (final type in categoryTypes)
                      Expanded(
                        child: Semantics(
                          selected: type == _type,
                          child: InkWell(
                            onTap: _saving
                                ? null
                                : () => setState(() => _type = type),
                            child: ColoredBox(
                              color: type == _type
                                  ? Color.alphaBlend(
                                      colors.accent.withValues(alpha: .12),
                                      colors.surface,
                                    )
                                  : colors.surface,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                child: Center(
                                  child: Text(
                                    categoryTypeName(copy, type),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: type == _type
                                          ? colors.accent
                                          : colors.text,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_draft != null)
              ColoredBox(
                color: colors.surface,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        copy.reorderCategories,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        copy.categoryOrderHelp,
                        style: TextStyle(fontSize: 13, color: colors.muted),
                      ),
                      if (_type != 'debt')
                        Text(
                          copy.categoryParentHelp,
                          style: TextStyle(fontSize: 13, color: colors.muted),
                        ),
                      if (_failed)
                        Text(
                          copy.categoryOrderFailed,
                          style: TextStyle(color: colors.outflow),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: _saving ? null : _cancel,
                            child: Text(copy.cancel),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _saving ? null : _save,
                            child: Text(_saving ? copy.saving : copy.done),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )
            else if (layout != null && layout.branches(_type).isNotEmpty)
              Material(
                color: colors.surface,
                child: ListTile(
                  leading: Icon(Icons.swap_vert, color: colors.accent),
                  title: Text(
                    copy.reorderCategories,
                    style: TextStyle(
                      color: colors.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => setState(() {
                    _original = layout;
                    _draft = layout;
                  }),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: layout == null
                  ? Center(
                      child: catalog.isLoading
                          ? const CircularProgressIndicator()
                          : Text(
                              catalog.hasError
                                  ? copy.syncFailed
                                  : copy.categoryEmpty,
                            ),
                    )
                  : CategoryTree(
                      layout: layout,
                      type: _type,
                      hidden: data?.hidden,
                      onMove: _draft == null || _saving
                          ? null
                          : (move) =>
                                setState(() => _draft = _draft?.move(move)),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _cancel() {
    setState(() {
      _draft = null;
      _original = null;
      _failed = false;
    });
  }

  Future<void> _save() async {
    final engine = ref.read(syncEngineProvider);
    final original = _original;
    final draft = _draft;
    if (engine == null || original == null || draft == null || _saving) return;
    final request = draft.changesFrom(original);
    if (request.orderedIds.isEmpty) {
      _cancel();
      return;
    }
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await engine.store.saveCategoryArrangement(request);
      if (!mounted) return;
      _cancel();
      unawaited(runSync(context, engine, automatic: true));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

/// Opens wallet-filtered category choices using the same local tree as management.
Future<CategoryRow?> showTransactionCategoryPicker(
  BuildContext context, {
  required String type,
  required String walletId,
  String? selectedId,
}) => showModalBottomSheet<CategoryRow>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => FractionallySizedBox(
    heightFactor: .85,
    child: TransactionCategoryPicker(
      type: type,
      walletId: walletId,
      selectedId: selectedId,
    ),
  ),
);

class TransactionCategoryPicker extends ConsumerWidget {
  const TransactionCategoryPicker({
    required this.type,
    required this.walletId,
    this.selectedId,
    super.key,
  });

  final String type;
  final String walletId;
  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = AppLocalizations.of(context)!;
    final colors = Theme.of(context).extension<MoneyTokens>()!;
    final catalog = ref.watch(categoryCatalogProvider);
    final data = catalog.asData?.value;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 20, end: 8),
            child: SizedBox(
              height: 60,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.categoryChoose,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: colors.divider),
          Expanded(
            child: data == null
                ? Center(
                    child: catalog.isLoading
                        ? const CircularProgressIndicator()
                        : Text(
                            catalog.hasError
                                ? copy.syncFailed
                                : copy.categoryEmpty,
                          ),
                  )
                : CategoryTree(
                    layout: data.layout,
                    type: type,
                    selectedId: selectedId,
                    eligible: (category) => data.available(category, walletId),
                    onPick: (category) => Navigator.of(context).pop(category),
                  ),
          ),
        ],
      ),
    );
  }
}
