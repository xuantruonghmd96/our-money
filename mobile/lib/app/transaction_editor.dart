import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/category_layout.dart';
import '../data/database.dart';
import '../data/ledger_report.dart';
import '../data/ledger_service.dart';
import '../data/sync_store.dart';
import 'activity_page.dart' show entryNote;
import 'categories_page.dart';
import 'category_names.dart';
import 'ledger_ui.dart';
import 'people_pages.dart';
import 'wallets_page.dart';

enum TransactionEditorMode { entry, transfer, adjustment }

class TransactionEditor extends ConsumerStatefulWidget {
  const TransactionEditor({
    super.key,
    this.mode = TransactionEditorMode.entry,
    this.entry,
    this.walletId,
    this.categoryId,
    this.participantId,
    this.amount,
  });

  final TransactionEditorMode mode;
  final TransactionRow? entry;
  final String? walletId;
  final String? categoryId;
  final String? participantId;
  final BigInt? amount;

  @override
  ConsumerState<TransactionEditor> createState() => _TransactionEditorState();
}

class _TransactionEditorState extends ConsumerState<TransactionEditor> {
  final _amount = TextEditingController();
  final _received = TextEditingController();
  final _fee = TextEditingController();
  final _notes = TextEditingController();
  var _noteEdited = false;
  late var _walletId = widget.entry?.walletId ?? widget.walletId;
  late var _categoryId = widget.entry?.categoryId ?? widget.categoryId;
  late var _participantId = widget.entry?.participantId ?? widget.participantId;
  late var _eventId = widget.entry?.eventId;
  String? _participantName;
  String? _destinationId;
  late var _date = widget.entry == null
      ? DateTime.now()
      : DateTime.parse(widget.entry!.localDate);
  late var _include =
      widget.entry?.includeInReports ??
      widget.mode == TransactionEditorMode.entry;
  bool? _manualFlag;
  var _type = 'expense';
  var _addFee = false;
  var _saving = false;
  var _initialized = false;

  bool get _transfer => widget.mode == TransactionEditorMode.transfer;
  bool get _adjust => widget.mode == TransactionEditorMode.adjustment;

  @override
  void dispose() {
    for (final controller in [_amount, _received, _fee, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _initialize(LedgerSnapshot data) {
    if (_initialized && _walletId != null) return;
    _initialized = true;
    final active = data.wallets.values.where(
      (row) => !row.isDeleted && !row.isArchived,
    );
    if (widget.entry == null && !active.any((row) => row.id == _walletId)) {
      final recent =
          (data.visibleTransactions
                .where(
                  (row) =>
                      data.wallets[row.walletId]?.isArchived == false &&
                      row.createdBy ==
                          ref.read(ledgerServiceProvider)?.store.accountId,
                )
                .toList())
            ..sort((a, b) => b.id.compareTo(a.id));
      _walletId = recent.firstOrNull?.walletId ?? active.firstOrNull?.id;
    }
    final wallet = data.wallets[_walletId];
    if (widget.entry case final row?) {
      _notes.text = entryNote(context, row) ?? '';
    }
    final amount = widget.entry == null
        ? widget.amount
        : BigInt.from(widget.entry!.amountMinor);
    if (amount != null && wallet != null) {
      _amount.text = money(
        context,
        amount,
        wallet.currency,
        unit: false,
        grouped: false,
      );
    }
    _type = data.categories[_categoryId]?.type ?? _type;
    if (widget.entry == null && _type == 'debt') _include = false;
    if (_adjust && wallet != null) {
      _amount.text = money(
        context,
        walletBalance(data, wallet.id, through: dateKey(_date)),
        wallet.currency,
        unit: false,
        grouped: false,
      );
    }
  }

  List<String> _recentCategories(LedgerSnapshot data, String walletId) {
    final catalog = CategoryCatalog(data.categorySnapshot);
    final rows =
        data.visibleTransactions
            .where(
              (row) =>
                  row.walletId == walletId &&
                  row.generatedNote == null &&
                  data.categories[row.categoryId]?.type == _type,
            )
            .toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    return {
      for (final row in rows)
        if (catalog.layout.byId[row.categoryId] case final category?)
          if (catalog.available(category, walletId)) category.id,
    }.take(3).toList();
  }

  void _setCategory(CategoryRow? category) {
    _categoryId = category?.id;
    if (_manualFlag == null && widget.entry?.reportFlagOverridden != true) {
      _include = (category?.type ?? _type) != 'debt';
    }
  }

  void _changeType(LedgerSnapshot data, String type) {
    final catalog = CategoryCatalog(data.categorySnapshot);
    setState(() {
      _type = type;
      _setCategory(
        type == 'debt'
            ? catalog.layout.rows
                  .where(
                    (row) =>
                        row.systemKey == 'debt.lend' &&
                        _walletId != null &&
                        catalog.available(row, _walletId!),
                  )
                  .firstOrNull
            : null,
      );
    });
  }

  Future<void> _chooseWallet(
    LedgerSnapshot data, {
    bool destination = false,
  }) async {
    final options = data.wallets.values.where(
      (row) =>
          !row.isDeleted &&
          !row.isArchived &&
          (!destination || row.id != _walletId),
    );
    final selected = await chooseItem(
      context,
      destination ? context.copy.to : context.copy.wallet,
      options.map((row) => (value: row.id, label: row.name)),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (destination) {
        if (data.wallets[_destinationId]?.currency !=
            data.wallets[selected]?.currency) {
          _received.clear();
        }
        _destinationId = selected;
      } else {
        if (data.wallets[_walletId]?.currency !=
            data.wallets[selected]?.currency) {
          _amount.clear();
          _fee.clear();
        }
        _walletId = selected;
        if (_destinationId == selected) _destinationId = null;
        final catalog = CategoryCatalog(data.categorySnapshot);
        final category = catalog.layout.byId[_categoryId];
        if (category != null && !catalog.available(category, selected)) {
          _setCategory(null);
        }
      }
    });
  }

  DateTime _entryDate() {
    final clock = widget.entry?.occurredAt.toLocal() ?? DateTime.now();
    return DateTime(
      _date.year,
      _date.month,
      _date.day,
      clock.hour,
      clock.minute,
      clock.second,
      clock.millisecond,
      clock.microsecond,
    );
  }

  Future<void> _save(LedgerSnapshot data, WalletRow wallet) async {
    if (_saving) return;
    final service = ref.read(ledgerServiceProvider);
    if (service == null) return;
    final amount = parseMoney(
      context,
      _amount.text,
      wallet.currency,
      signed: _adjust,
    );
    final destination = data.wallets[_destinationId];
    final received =
        destination == null || destination.currency == wallet.currency
        ? amount
        : parseMoney(context, _received.text, destination.currency);
    final fee = _addFee
        ? parseMoney(context, _fee.text, wallet.currency)
        : null;
    if (amount == null ||
        !_adjust && amount <= 0 ||
        _transfer &&
            (destination == null ||
                (received ?? 0) <= 0 ||
                _addFee && (fee ?? 0) <= 0) ||
        !_transfer && !_adjust && _categoryId == null) {
      return showInvalid(context);
    }
    final entry = widget.entry;
    final peer = entry == null ? null : livePair(data, entry);
    final peerWallet = data.wallets[peer?.walletId];
    (bool, int?)? choice;
    if (peer != null && peerWallet != null) {
      choice = await _pairChoice(
        data,
        entry!,
        peer,
        peerWallet,
        editing: true,
        crossCurrency: wallet.currency != peerWallet.currency,
      );
      if (choice == null || !mounted) return;
    }
    setState(() => _saving = true);
    final saved = await performEdit(context, () {
      if (_adjust) {
        return service.adjustBalance(wallet.id, amount, _entryDate());
      }
      if (_transfer) {
        return service.transfer(
          fromId: wallet.id,
          toId: destination!.id,
          amount: amount,
          receivedAmount: received,
          fee: fee,
          date: _entryDate(),
          note: _notes.text,
          include: _manualFlag,
        );
      }
      return service.saveEntry(
        id: entry?.id,
        walletId: wallet.id,
        categoryId: _categoryId!,
        amount: amount,
        date: _entryDate(),
        note: _noteEdited ? _notes.text : entry?.note ?? _notes.text,
        include: _manualFlag,
        participantId: _participantId,
        eventId: _eventId,
        applyToPair: choice?.$1,
        pairAmount: choice?.$2,
      );
    });
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  Future<(bool, int?)?> _pairChoice(
    LedgerSnapshot data,
    TransactionRow entry,
    TransactionRow peer,
    WalletRow peerWallet, {
    required bool editing,
    bool crossCurrency = false,
  }) => showDialog<(bool, int?)>(
    context: context,
    builder: (_) => _PairDialog(
      data: data,
      entry: entry,
      peer: peer,
      peerWallet: peerWallet,
      editing: editing,
      crossCurrency: crossCurrency,
    ),
  );

  Future<void> _delete(LedgerSnapshot data, TransactionRow entry) async {
    final service = ref.read(ledgerServiceProvider);
    if (service == null) return;
    final copy = context.copy;
    final peer = livePair(data, entry);
    bool? paired;
    if (peer != null) {
      final selected = await _pairChoice(
        data,
        entry,
        peer,
        data.wallets[peer.walletId]!,
        editing: false,
      );
      if (selected == null || !mounted) return;
      paired = selected.$1;
    }
    final fee = feeForTransferDeletion(data, entry, paired);
    final impacted = [entry, if (paired == true && peer != null) peer, ?fee];
    if (!await confirmLedger(
          context,
          copy.deleteTransaction,
          recordImpact(
            context,
            data,
            impacted.map((row) => row.walletId),
            impacted.length,
          ),
        ) ||
        !mounted) {
      return;
    }
    if (await performEdit(
          context,
          () => service.deleteEntry(entry.id, applyToPair: paired),
        ) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final snapshot = ref.watch(ledgerProvider);
    final data = snapshot.asData?.value;
    final entry = widget.entry;
    final title = _transfer
        ? copy.transferMoney
        : _adjust
        ? copy.editBalance
        : entry == null
        ? copy.addTransaction
        : copy.editTransaction;
    if (data == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    _initialize(data);
    final wallet = data.wallets[_walletId];
    final destination = data.wallets[_destinationId];
    final category = data.categories[_categoryId];
    final pair = entry == null ? null : linkedPeer(data, entry);
    final person = data.participants[_participantId];
    final event = data.events[_eventId];
    if (wallet == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(copy.walletRequired),
              FilledButton(
                onPressed: () async {
                  await openPage<void>(context, const WalletEditor());
                  if (mounted) setState(() => _initialized = false);
                },
                child: Text(copy.addWallet),
              ),
            ],
          ),
        ),
      );
    }
    final current = _adjust
        ? walletBalance(data, wallet.id, through: dateKey(_date))
        : BigInt.zero;
    final target = _adjust
        ? parseMoney(context, _amount.text, wallet.currency, signed: true)
        : null;
    final difference = target == null
        ? BigInt.zero
        : BigInt.from(target) - current;
    return LedgerForm(
      title: title,
      save: () => _save(data, wallet),
      busy: _saving,
      sections: [
        if (!_transfer && !_adjust && pair == null)
          LedgerTabs(
            items: {
              for (final type in categoryTypes)
                type: categoryTypeName(copy, type),
            },
            value: _type,
            select: (type) => _changeType(data, type),
          ),
        LedgerSection(
          children: [
            LedgerRow(
              title: _transfer ? copy.from : wallet.name,
              subtitle: _transfer ? wallet.name : null,
              leading: LedgerAvatar(asset: wallet.icon ?? 'basic.wallet'),
              trailing: Text(wallet.currency),
              onTap: pair != null ? null : () => _chooseWallet(data),
            ),
            if (_transfer)
              LedgerRow(
                title: copy.to,
                subtitle: destination?.name,
                leading: LedgerAvatar(
                  asset: destination?.icon ?? 'basic.wallet',
                ),
                onTap: () => _chooseWallet(data, destination: true),
              ),
            LedgerField(
              controller: _amount,
              label: _adjust ? copy.newBalance : copy.amount,
              large: true,
              currency: wallet.currency,
              signed: _adjust,
              onChanged: _adjust ? (_) => setState(() {}) : null,
            ),
            if (_transfer &&
                destination != null &&
                destination.currency != wallet.currency)
              LedgerField(
                controller: _received,
                label: copy.receivedAmount,
                currency: destination.currency,
              ),
            if (_adjust) ...[
              LedgerRow(
                title: copy.currentBalance,
                trailing: Text(money(context, current, wallet.currency)),
              ),
              LedgerRow(
                title: copy.difference,
                subtitle: difference == BigInt.zero
                    ? null
                    : difference.isNegative
                    ? copy.lossAdjustment
                    : copy.gainAdjustment,
                trailing: Text(
                  money(context, difference, wallet.currency, signed: true),
                  style: TextStyle(
                    color: difference == BigInt.zero
                        ? context.tokens.text
                        : difference.isNegative
                        ? context.tokens.outflow
                        : context.tokens.inflow,
                  ),
                ),
              ),
            ],
          ],
        ),
        LedgerSection(
          children: [
            if (!_transfer && !_adjust)
              LedgerRow(
                title: category == null
                    ? copy.categoryChoose
                    : categoryName(copy, category),
                leading: LedgerAvatar(
                  asset: category?.icon ?? category?.systemKey,
                ),
                onTap: pair != null
                    ? null
                    : () async {
                        final picked = await showTransactionCategoryPicker(
                          context,
                          type: _type,
                          walletId: wallet.id,
                          selectedId: _categoryId,
                          editing: entry != null,
                          recent: _recentCategories(data, wallet.id),
                        );
                        if (picked != null && mounted) {
                          setState(() => _setCategory(picked));
                        }
                      },
              ),
            _EntryDateRow(
              date: _date,
              onChanged: (date) => setState(() => _date = date),
            ),
            if (!_adjust)
              LedgerField(
                controller: _notes,
                onChanged: (_) => _noteEdited = true,
                label: copy.writeNote,
                icon: Icons.notes_outlined,
              ),
            if (!_transfer && !_adjust) ...[
              LedgerRow(
                title: copy.withPerson,
                subtitle: person?.isDeleted == false
                    ? person!.name
                    : _participantName,
                leading: LedgerAvatar(
                  asset: person?.avatar,
                  initial: person?.name,
                  identity: person?.id,
                  fallback: Icons.person_outline,
                ),
                onTap: () async {
                  final selected = await openPage<ParticipantChoice>(
                    context,
                    ParticipantPicker(allowClear: _participantId != null),
                  );
                  if (selected != null && mounted) {
                    setState(() {
                      _participantId = selected.id;
                      _participantName = selected.name;
                    });
                  }
                },
              ),
              LedgerRow(
                title: event?.isDeleted == false
                    ? event!.name
                    : copy.selectEvent,
                leading: LedgerAvatar(
                  asset: event?.icon,
                  fallback: Icons.event_outlined,
                ),
                onTap: () async {
                  final selected = await chooseItem(context, copy.selectEvent, [
                    (value: '', label: copy.noEvent),
                    for (final row in data.events.values)
                      if (!row.isDeleted) (value: row.id, label: row.name),
                  ]);
                  if (selected != null && mounted) {
                    setState(
                      () => _eventId = selected.isEmpty ? null : selected,
                    );
                  }
                },
              ),
            ],
          ],
        ),
        if (_transfer)
          LedgerSection(
            children: [
              LedgerSwitch(
                text: copy.addTransferFee,
                value: _addFee,
                onChanged: (value) => setState(() => _addFee = value),
              ),
              if (_addFee)
                LedgerField(
                  controller: _fee,
                  label: copy.transferFee,
                  currency: wallet.currency,
                ),
            ],
          ),
        LedgerSection(
          children: [
            LedgerCheckbox(
              text: copy.excludeReports,
              subtitle: copy.excludeReportsHelp,
              value: _adjust || !_include,
              onChanged: _adjust
                  ? null
                  : (value) => setState(() {
                      _include = value != true;
                      _manualFlag = _include;
                    }),
            ),
          ],
        ),
        if (entry != null)
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.deleteTransaction,
                leading: Icon(
                  Icons.delete_outline,
                  color: context.tokens.outflow,
                ),
                onTap: _saving ? null : () => _delete(data, entry),
              ),
            ],
          ),
      ],
    );
  }
}

class _EntryDateRow extends StatelessWidget {
  const _EntryDateRow({required this.date, required this.onChanged});
  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final label = DateFormat.yMMMEd(context.languageTag).format(date);
    DateTime step(int days) => DateTime(date.year, date.month, date.day + days);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(Icons.calendar_today_outlined, color: context.tokens.muted),
          IconButton(
            tooltip: copy.previousDay,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onChanged(step(-1)),
          ),
          Expanded(
            child: TextButton(
              onPressed: () async {
                final picked = await ledgerDate(context, date);
                if (context.mounted && picked != null) onChanged(picked);
              },
              child: Text(
                dateKey(date) == dateKey(DateTime.now())
                    ? '${copy.today}, $label'
                    : label,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          IconButton(
            tooltip: copy.nextDay,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onChanged(step(1)),
          ),
        ],
      ),
    );
  }
}

class _PairDialog extends StatefulWidget {
  const _PairDialog({
    required this.data,
    required this.entry,
    required this.peer,
    required this.peerWallet,
    required this.editing,
    required this.crossCurrency,
  });
  final LedgerSnapshot data;
  final TransactionRow entry;
  final TransactionRow peer;
  final WalletRow peerWallet;
  final bool editing;
  final bool crossCurrency;
  @override
  State<_PairDialog> createState() => _PairDialogState();
}

class _PairDialogState extends State<_PairDialog> {
  final _amount = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_amount.text.isEmpty) {
      _amount.text = money(
        context,
        BigInt.from(widget.peer.amountMinor),
        widget.peerWallet.currency,
        unit: false,
        grouped: false,
      );
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    return AlertDialog(
      title: Text(copy.pairPrompt),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            recordImpact(context, widget.data, [
              widget.entry.walletId,
              widget.peer.walletId,
            ], 2),
          ),
          if (widget.editing && widget.crossCurrency)
            LedgerField(
              controller: _amount,
              label: copy.pairedAmount,
              currency: widget.peerWallet.currency,
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(copy.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, (false, null as int?)),
          child: Text(copy.onlyThis),
        ),
        FilledButton(
          onPressed: () {
            final amount = widget.crossCurrency
                ? parseMoney(context, _amount.text, widget.peerWallet.currency)
                : null;
            if (widget.crossCurrency && (amount ?? 0) <= 0) {
              return showInvalid(context);
            }
            Navigator.pop(context, (true, amount));
          },
          child: Text(copy.bothTransactions),
        ),
      ],
    );
  }
}
