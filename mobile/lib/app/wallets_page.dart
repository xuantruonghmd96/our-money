import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/client.g.dart';
import '../data/database.dart';
import '../data/ledger_report.dart';
import '../data/sync_store.dart';
import 'ledger_ui.dart';

typedef WalletSelection = ({String? walletId, String currency});

class WalletsPage extends ConsumerWidget {
  const WalletsPage({super.key, this.selection = false});
  final bool selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = context.copy;
    final snapshot = ref.watch(ledgerProvider);
    final data = snapshot.asData?.value;
    final today = dateKey(DateTime.now());
    final wallets =
        data?.wallets.values.where((row) => !row.isDeleted).toList() ?? [];
    final totals = data == null
        ? <String, BigInt>{}
        : walletTotals(data, through: today);
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.wallets),
        actions: [
          if (data != null)
            HeaderAdd(
              tooltip: copy.addWallet,
              action: () => openPage<void>(context, const WalletEditor()),
            ),
        ],
      ),
      body: SafeArea(
        child: data == null
            ? Center(
                child: snapshot.isLoading
                    ? const CircularProgressIndicator()
                    : Text(
                        snapshot.hasError ? copy.syncFailed : copy.emptyWallets,
                      ),
              )
            : ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  if (selection)
                    LedgerSection(
                      children: [
                        for (final total
                            in (totals.isEmpty
                                    ? {data.baseCurrency: BigInt.zero}
                                    : totals)
                                .entries)
                          LedgerRow(
                            title: copy.allWallets,
                            height: 64,
                            leading: const LedgerAvatar(
                              fallback: Icons.account_balance_wallet_outlined,
                            ),
                            subtitle: total.key,
                            trailing: Text(
                              money(context, total.value, total.key),
                            ),
                            onTap: () => Navigator.pop(context, (
                              walletId: null as String?,
                              currency: total.key,
                            )),
                          ),
                      ],
                    )
                  else if (wallets.isNotEmpty)
                    LedgerSection(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                copy.totalBalance,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.tokens.muted,
                                ),
                              ),
                              for (final total
                                  in (totals.isEmpty
                                          ? {data.baseCurrency: BigInt.zero}
                                          : totals)
                                      .entries)
                                Text(
                                  money(context, total.value, total.key),
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  for (final excluded in [false, true])
                    if (wallets
                        .where(
                          (row) =>
                              row.excludeFromTotal == excluded &&
                              (!selection || !row.isArchived),
                        )
                        .isNotEmpty)
                      _walletGroup(
                        context,
                        data,
                        wallets.where(
                          (row) => row.excludeFromTotal == excluded,
                        ),
                        excluded,
                        today,
                      ),
                  if (wallets.isEmpty && !selection)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(child: Text(copy.emptyWallets)),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _walletGroup(
    BuildContext context,
    LedgerSnapshot data,
    Iterable<WalletRow> wallets,
    bool excluded,
    String today,
  ) {
    final copy = context.copy;
    final archived = wallets.where((row) => row.isArchived).toList();
    void edit(WalletRow row) =>
        openPage<void>(context, WalletEditor(wallet: row));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Text(
            excluded ? copy.excludeTotal : copy.includeTotal,
            style: TextStyle(fontSize: 13, color: context.tokens.muted),
          ),
        ),
        LedgerSection(
          children: [
            for (final row in wallets.where((row) => !row.isArchived))
              _WalletRow(
                wallet: row,
                balance: walletBalance(data, row.id, through: today),
                onTap: selection
                    ? () => Navigator.pop(context, (
                        walletId: row.id as String?,
                        currency: row.currency,
                      ))
                    : () => edit(row),
                edit: () => edit(row),
              ),
            if (!selection && archived.isNotEmpty)
              ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Row(
                  children: [
                    Expanded(child: Text(copy.archivedWallets)),
                    Text(
                      '${archived.length}',
                      style: TextStyle(color: context.tokens.muted),
                    ),
                  ],
                ),
                children: [
                  for (final row in archived)
                    _WalletRow(
                      wallet: row,
                      balance: walletBalance(data, row.id, through: today),
                      onTap: () => edit(row),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _WalletRow extends StatelessWidget {
  const _WalletRow({
    required this.wallet,
    required this.balance,
    required this.onTap,
    this.edit,
  });
  final WalletRow wallet;
  final BigInt balance;
  final VoidCallback onTap;
  final VoidCallback? edit;

  @override
  Widget build(BuildContext context) {
    final credit = wallet.type == 'credit';
    final copy = context.copy;
    final owed = balance.isNegative ? -balance : BigInt.zero;
    final limit = wallet.creditLimitMinor;
    return LedgerRow(
      height: 64,
      title: wallet.name,
      subtitle: '${credit ? copy.credit : copy.regular} · ${wallet.currency}',
      leading: LedgerAvatar(asset: wallet.icon ?? 'basic.wallet'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                money(context, balance, wallet.currency),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (credit)
                Text(
                  '${money(context, owed, wallet.currency, unit: false)} ${copy.amountOwed.toLowerCase()}',
                  style: TextStyle(fontSize: 13, color: context.tokens.muted),
                ),
              if (credit && limit != null)
                Text(
                  '${money(context, BigInt.from(limit) + balance, wallet.currency, unit: false)} ${copy.availableCredit.toLowerCase()}',
                  style: TextStyle(fontSize: 13, color: context.tokens.muted),
                ),
            ],
          ),
          if (edit != null)
            IconButton(
              tooltip: copy.editWallet,
              icon: const Icon(Icons.more_horiz),
              onPressed: edit,
            ),
        ],
      ),
      onTap: onTap,
    );
  }
}

class WalletEditor extends ConsumerStatefulWidget {
  const WalletEditor({super.key, this.wallet});
  final WalletRow? wallet;

  @override
  ConsumerState<WalletEditor> createState() => _WalletEditorState();
}

class _WalletEditorState extends ConsumerState<WalletEditor> {
  late final _name = TextEditingController(text: widget.wallet?.name);
  final _limit = TextEditingController();
  final _opening = TextEditingController();
  late var _type = widget.wallet?.type == 'credit'
      ? SyncWalletType.credit
      : SyncWalletType.regular;
  late String _currency;
  late var _icon = widget.wallet?.icon ?? 'basic.wallet';
  late var _excluded = widget.wallet?.excludeFromTotal ?? false;
  var _saving = false;
  var _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _currency =
        widget.wallet?.currency ??
        ref.read(ledgerProvider).asData?.value?.baseCurrency ??
        'VND';
    if (widget.wallet?.creditLimitMinor case final limit?) {
      _limit.text = money(
        context,
        BigInt.from(limit),
        _currency,
        unit: false,
        grouped: false,
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _limit.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save({bool? archived}) async {
    final service = ref.read(ledgerServiceProvider);
    if (service == null || _saving) return;
    final limit = _type != SyncWalletType.credit || _limit.text.trim().isEmpty
        ? null
        : parseMoney(context, _limit.text, _currency);
    final opening = _opening.text.trim().isEmpty
        ? 0
        : parseMoney(
            context,
            _opening.text,
            _currency,
            signed: _type == SyncWalletType.regular,
          );
    if ((_type == SyncWalletType.credit &&
            _limit.text.trim().isNotEmpty &&
            limit == null) ||
        opening == null) {
      return showInvalid(context);
    }
    setState(() => _saving = true);
    final saved = await performEdit(
      context,
      () => service.saveWallet(
        id: widget.wallet?.id,
        openingMinor: _type == SyncWalletType.credit ? -opening : opening,
        wallet: SyncWallet(
          name: _name.text,
          type: _type,
          currency: _currency,
          icon: _icon,
          creditLimitMinor: limit,
          isArchived: archived ?? widget.wallet?.isArchived ?? false,
          excludeFromTotal: _excluded,
        ),
        date: DateTime.now(),
      ),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  Future<void> _delete(LedgerSnapshot data, WalletRow wallet) async {
    final copy = context.copy;
    final entries = data.visibleTransactions.where(
      (entry) => entry.walletId == wallet.id,
    );
    final confirmed = await confirmLedger(
      context,
      copy.deleteWallet,
      recordImpact(context, data, [wallet.id], entries.length),
    );
    if (!confirmed || !mounted) return;
    final service = ref.read(ledgerServiceProvider);
    if (service != null &&
        await performEdit(context, () => service.deleteWallet(wallet.id)) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final current = widget.wallet;
    final data = ref.watch(ledgerProvider).asData?.value;
    final credit = _type == SyncWalletType.credit;
    return LedgerForm(
      title: current == null ? copy.addWallet : copy.editWallet,
      busy: _saving,
      save: _save,
      sections: [
        LedgerSection(
          children: [
            LedgerRow(
              title: copy.icon,
              leading: LedgerAvatar(asset: _icon),
              onTap: () async {
                final icon = await chooseIcon(context, ref);
                if (icon != null && mounted) setState(() => _icon = icon);
              },
            ),
            LedgerField(controller: _name, label: copy.enterWalletName),
          ],
        ),
        if (current == null)
          LedgerTabs(
            items: {
              SyncWalletType.regular: copy.regular,
              SyncWalletType.credit: copy.credit,
            },
            value: _type,
            select: (value) => setState(() => _type = value),
          ),
        LedgerSection(
          children: [
            if (current != null)
              LedgerRow(
                title: copy.type,
                trailing: Text(credit ? copy.credit : copy.regular),
              ),
            LedgerRow(
              title: copy.currency,
              trailing: Text(_currency),
              onTap: current != null
                  ? null
                  : () async {
                      final next = await chooseItem(
                        context,
                        copy.currency,
                        commonCurrencies.map(
                          (code) => (value: code, label: code),
                        ),
                      );
                      if (next != null && mounted) {
                        setState(() => _currency = next);
                      }
                    },
            ),
            if (credit)
              LedgerField(
                controller: _limit,
                label: copy.creditLimit,
                currency: _currency,
              ),
            if (current == null)
              LedgerField(
                controller: _opening,
                label: credit ? copy.amountOwedNow : copy.openingBalance,
                currency: _currency,
                signed: !credit,
              ),
          ],
        ),
        LedgerSection(
          children: [
            LedgerSwitch(
              text: copy.excludeTotal,
              value: _excluded,
              subtitle: copy.excludeTotalHelp,
              onChanged: (value) => setState(() => _excluded = value),
            ),
          ],
        ),
        if (current != null && data != null)
          LedgerSection(
            children: [
              LedgerRow(
                title: current.isArchived
                    ? copy.restoreWallet
                    : copy.archiveWallet,
                leading: const Icon(Icons.archive_outlined),
                onTap: _saving
                    ? null
                    : () => _save(archived: !current.isArchived),
              ),
              LedgerRow(
                title: copy.deleteWallet,
                leading: Icon(
                  Icons.delete_outline,
                  color: context.tokens.outflow,
                ),
                onTap: _saving ? null : () => _delete(data, current),
              ),
            ],
          ),
      ],
    );
  }
}
