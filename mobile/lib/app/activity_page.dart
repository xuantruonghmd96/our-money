import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/ledger_report.dart';
import '../data/sync_store.dart';
import 'category_names.dart';
import 'ledger_ui.dart';
import 'report_view.dart';
import 'sync_controls.dart';
import 'transaction_editor.dart';
import 'wallets_page.dart';

class LedgerView {
  LedgerView() : anchor = DateTime.now();
  DateTime anchor;
  LedgerPeriod period = LedgerPeriod.month;
  bool future = false;
  DateBounds? custom;
  WalletSelection? selection;

  DateBounds bounds(DateTime today, int startOfWeek) => DateBounds.resolve(
    future ? LedgerPeriod.future : period,
    anchor,
    today,
    weekStartsOn: startOfWeek,
    custom: custom,
  );

  bool current(DateTime today, int startOfWeek) =>
      !future &&
      period != LedgerPeriod.all &&
      period != LedgerPeriod.custom &&
      bounds(today, startOfWeek).includes(dateKey(today));

  void step(int count, DateTime today, int startOfWeek) {
    if (period == LedgerPeriod.all || period == LedgerPeriod.custom) return;
    if (future) {
      if (count < 0) goToCurrent(today);
    } else if (count > 0 && current(today, startOfWeek)) {
      future = true;
    } else {
      anchor = DateBounds.step(period, anchor, count);
    }
  }

  void goToCurrent(DateTime today) {
    anchor = today;
    future = false;
  }
}

class ActivityPage extends ConsumerStatefulWidget {
  const ActivityPage({super.key, required this.view, this.report = false});
  final LedgerView view;
  final bool report;

  @override
  ConsumerState<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<ActivityPage> {
  final _search = TextEditingController();
  var _searching = false;
  var _drag = 0.0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  LedgerView get _view => widget.view;

  String _periodOption(BuildContext context, LedgerPeriod period) =>
      switch (period) {
        LedgerPeriod.day => context.copy.day,
        LedgerPeriod.week => context.copy.week,
        LedgerPeriod.month => context.copy.month,
        LedgerPeriod.quarter => context.copy.quarter,
        LedgerPeriod.year => context.copy.year,
        LedgerPeriod.custom => context.copy.dateRange,
        LedgerPeriod.all => context.copy.allTime,
        LedgerPeriod.future => context.copy.future,
      };

  String _periodLabel(DateTime date, DateTime today, int weekStartsOn) {
    final copy = context.copy;
    if (_view.period == LedgerPeriod.all) return copy.allTime;
    if (_view.period == LedgerPeriod.custom) {
      final format = DateFormat.yMd(context.languageTag);
      final bounds = _view.custom!;
      return '${format.format(DateTime.parse(bounds.from!))} – ${format.format(_lastDate(bounds.to!))}';
    }
    final range = DateBounds.resolve(
      _view.period,
      date,
      today,
      weekStartsOn: weekStartsOn,
    );
    final current = range.includes(dateKey(today));
    final last =
        !current &&
        range.to ==
            DateBounds.resolve(
              _view.period,
              today,
              today,
              weekStartsOn: weekStartsOn,
            ).from;
    return switch (_view.period) {
      LedgerPeriod.day =>
        current ? copy.today : DateFormat.Md(context.languageTag).format(date),
      LedgerPeriod.week =>
        current
            ? copy.thisWeek
            : last
            ? copy.lastWeek
            : DateFormat.Md(context.languageTag)
                  .format(DateTime.parse(range.from!)),
      LedgerPeriod.month =>
        current
            ? copy.thisMonth
            : last
            ? copy.lastMonth
            : DateFormat.yM(context.languageTag).format(date),
      LedgerPeriod.quarter =>
        current
            ? copy.thisQuarter
            : last
            ? copy.lastQuarter
            : copy.quarterNamed('${(date.month - 1) ~/ 3 + 1}', '${date.year}'),
      LedgerPeriod.year =>
        current
            ? copy.thisYear
            : last
            ? copy.lastYear
            : '${date.year}',
      _ => _periodOption(context, _view.period),
    };
  }

  DateTime _lastDate(String exclusiveEnd) {
    final end = DateTime.parse(exclusiveEnd);
    return DateTime(end.year, end.month, end.day - 1);
  }

  Future<void> _selectPeriod(LedgerPeriod period, DateTime today) async {
    DateBounds? custom;
    if (period == LedgerPeriod.custom) {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200),
        initialDateRange: _view.custom == null
            ? null
            : DateTimeRange(
                start: DateTime.parse(_view.custom!.from!),
                end: _lastDate(_view.custom!.to!),
              ),
      );
      if (range == null || !mounted) return;
      custom = DateBounds(
        dateKey(range.start),
        dateKey(calendarDay(range.end).add(const Duration(days: 1))),
      );
    }
    if (mounted) {
      setState(() {
        _view.period = period;
        if (custom != null) _view.custom = custom;
        _view.goToCurrent(today);
      });
    }
  }

  bool _matches(TransactionRow row, LedgerSnapshot ledger) {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return true;
    final category = ledger.categories[row.categoryId];
    return [
      row.note,
      ledger.participants[ledger.liveParticipantId(row.participantId)]?.name,
      ledger.wallets[row.walletId]?.name,
      row.localDate,
      '${row.amountMinor}',
      if (category != null) categoryName(context.copy, category),
    ].whereType<String>().any((value) => value.toLowerCase().contains(query));
  }

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final async = ref.watch(ledgerProvider);
    final data = async.asData?.value;
    final engine = ref.watch(syncEngineProvider);
    if (data == null) {
      if (!widget.report && engine != null && !async.hasError) {
        return RefreshIndicator(
          semanticsLabel: copy.syncRefresh,
          onRefresh: () => runSync(context, engine),
          child: ListView(physics: const AlwaysScrollableScrollPhysics()),
        );
      }
      final empty = Center(
        child: async.isLoading
            ? const CircularProgressIndicator()
            : Text(async.hasError ? copy.syncFailed : copy.emptyTransactions),
      );
      return widget.report
          ? Scaffold(
              appBar: AppBar(title: Text(copy.report)),
              body: empty,
            )
          : empty;
    }
    final today = DateTime.now();
    final view = _view;
    final bounds = view.bounds(today, data.weekStartsOn);
    final selectedWallet = data.wallets[view.selection?.walletId];
    final wallet =
        selectedWallet?.isDeleted == false &&
            selectedWallet?.isArchived == false
        ? selectedWallet
        : null;
    final through = view.future ? null : dateKey(today);
    final totals = walletTotals(data, through: through);
    final code =
        wallet?.currency ??
        (totals.containsKey(view.selection?.currency)
            ? view.selection?.currency
            : null) ??
        (totals.containsKey(data.baseCurrency)
            ? data.baseCurrency
            : totals.keys.firstOrNull ?? data.baseCurrency);
    final balance = wallet == null
        ? totals[code] ?? BigInt.zero
        : walletBalance(data, wallet.id, through: through);
    final report = LedgerReport(
      data,
      bounds,
      walletId: wallet?.id,
      selectedCurrency: widget.report ? null : code,
    );
    final active = view.current(today, data.weekStartsOn);
    final paged =
        view.period != LedgerPeriod.all && view.period != LedgerPeriod.custom;
    final entries = [
      for (final row in report.entries)
        if (_matches(row, data)) row,
    ]..sort(newestFirst);

    final scrolling = ListView(
      key: PageStorageKey(widget.report ? 'report' : 'transactions'),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: widget.report
          ? [
              ReportView(
                key: ValueKey((bounds.from, bounds.to, wallet?.id, code)),
                report: report,
                period: view.future ? LedgerPeriod.future : view.period,
                anchor: view.anchor,
              ),
            ]
          : [
              LedgerSection(
                children: [
                  AmountLine(
                    label: copy.inflow,
                    amount: report.totalInflow,
                    currency: code,
                    tone: context.tokens.inflow,
                  ),
                  AmountLine(
                    label: copy.outflow,
                    amount: report.totalOutflow,
                    currency: code,
                    tone: context.tokens.outflow,
                  ),
                  InkWell(
                    onTap: () async {
                      await openPage<void>(
                        context,
                        ActivityPage(view: view, report: true),
                      );
                      if (mounted) setState(() {});
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              copy.viewReport,
                              style: TextStyle(
                                color: context.tokens.accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            money(
                              context,
                              report.totalInflow - report.totalOutflow,
                              code,
                              signed: true,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(child: Text(copy.emptyTransactions)),
                )
              else
                ...transactionDays(context, data, entries, code),
            ],
    );
    final content = Column(
      children: [
        Material(
          color: context.tokens.surface,
          child: Column(
            children: [
              SizedBox(
                height: 54,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      if (widget.report)
                        const BackButton()
                      else
                        const SizedBox(width: 48),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!widget.report)
                              IconButton(
                                tooltip: copy.search,
                                onPressed: () => setState(() {
                                  _searching = !_searching;
                                  if (!_searching) _search.clear();
                                }),
                                icon: const Icon(Icons.search),
                              ),
                            Flexible(
                              child: OutlinedButton(
                                onPressed: () async {
                                  final picked =
                                      await openPage<WalletSelection>(
                                        context,
                                        const WalletsPage(selection: true),
                                      );
                                  if (picked != null && mounted) {
                                    setState(() => view.selection = picked);
                                  }
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.account_balance_wallet_outlined,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        wallet?.name ?? copy.allWallets,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const Icon(Icons.expand_more, size: 16),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<LedgerPeriod>(
                        tooltip: copy.selectPeriod,
                        icon: const Icon(Icons.calendar_today_outlined),
                        position: PopupMenuPosition.under,
                        onSelected: (item) => _selectPeriod(item, today),
                        itemBuilder: (_) => [
                          for (final period in LedgerPeriod.values)
                            if (period != LedgerPeriod.future)
                              PopupMenuItem(
                                value: period,
                                child: Text(_periodOption(context, period)),
                              ),
                        ],
                      ),
                      PopupMenuButton<TransactionEditorMode>(
                        tooltip: copy.moreOptions,
                        position: PopupMenuPosition.under,
                        onSelected: (mode) async {
                          final id =
                              wallet?.id ??
                              await chooseItem(
                                context,
                                copy.chooseWallet,
                                data.wallets.values
                                    .where(
                                      (row) =>
                                          !row.isDeleted && !row.isArchived,
                                    )
                                    .map(
                                      (row) => (value: row.id, label: row.name),
                                    ),
                              );
                          if (id == null || !context.mounted) return;
                          await openPage<void>(
                            context,
                            TransactionEditor(mode: mode, walletId: id),
                          );
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: TransactionEditorMode.adjustment,
                            child: Text(copy.editBalance),
                          ),
                          PopupMenuItem(
                            value: TransactionEditorMode.transfer,
                            child: Text(copy.transferMoney),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_searching && !widget.report)
                LedgerField(
                  controller: _search,
                  label: copy.search,
                  icon: Icons.search,
                  onChanged: (_) => setState(() {}),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                child: Column(
                  children: [
                    Text(
                      copy.balance,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.tokens.muted,
                      ),
                    ),
                    Text(
                      money(context, balance, code),
                      key: const ValueKey('activity-balance'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    if (paged)
                      _tab(
                        view.future
                            ? _periodLabel(today, today, data.weekStartsOn)
                            : _periodLabel(
                                DateBounds.step(view.period, view.anchor, -1),
                                today,
                                data.weekStartsOn,
                              ),
                        action: () => setState(
                          () => view.step(-1, today, data.weekStartsOn),
                        ),
                      ),
                    _tab(
                      view.future
                          ? copy.future
                          : _periodLabel(view.anchor, today, data.weekStartsOn),
                      selected: true,
                    ),
                    if (paged)
                      view.future
                          ? const Expanded(child: SizedBox.shrink())
                          : _tab(
                              active
                                  ? copy.future
                                  : _periodLabel(
                                      DateBounds.step(
                                        view.period,
                                        view.anchor,
                                        1,
                                      ),
                                      today,
                                      data.weekStartsOn,
                                    ),
                              action: () => setState(
                                () => view.step(1, today, data.weekStartsOn),
                              ),
                            ),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => _drag = 0,
                onHorizontalDragUpdate: (details) => _drag += details.delta.dx,
                onHorizontalDragEnd: (_) {
                  if (_drag.abs() > 45) {
                    setState(
                      () => view.step(
                        _drag < 0 ? 1 : -1,
                        today,
                        data.weekStartsOn,
                      ),
                    );
                  }
                },
                child: !widget.report && engine != null
                    ? RefreshIndicator(
                        semanticsLabel: copy.syncRefresh,
                        onRefresh: () => runSync(context, engine),
                        child: scrolling,
                      )
                    : scrolling,
              ),
              if (paged &&
                  !active &&
                  !view.future &&
                  !DateBounds.resolve(
                    view.period,
                    DateBounds.step(view.period, view.anchor, 1),
                    today,
                    weekStartsOn: data.weekStartsOn,
                  ).includes(dateKey(today)))
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton.small(
                    tooltip: copy.jumpToCurrent,
                    onPressed: () => setState(() => view.goToCurrent(today)),
                    heroTag: null,
                    child: const Icon(Icons.today_outlined),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return widget.report ? Scaffold(body: SafeArea(child: content)) : content;
  }

  Widget _tab(String label, {bool selected = false, VoidCallback? action}) =>
      Expanded(
        child: Semantics(
          selected: selected,
          child: InkWell(
            onTap: action,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected
                        ? context.tokens.accent
                        : context.tokens.surface,
                    width: 3,
                  ),
                ),
              ),
              child: Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? context.tokens.text : context.tokens.muted,
                  fontSize: 13,
                  letterSpacing: .4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
}

int newestFirst(TransactionRow a, TransactionRow b) {
  final date = b.localDate.compareTo(a.localDate);
  if (date != 0) return date;
  final instant = b.occurredAt.compareTo(a.occurredAt);
  return instant != 0 ? instant : b.id.compareTo(a.id);
}

String? entryNote(BuildContext context, TransactionRow row) {
  final note = row.note;
  if (note == null) return null;
  final copy = context.copy;
  return switch (row.generatedNote) {
    'openingBalance' => copy.openingBalanceNote,
    'balanceAdjustment' => copy.balanceAdjustmentNote,
    'transferTo' when note.startsWith('Transfer to ') => copy.transferTo(
      note.substring('Transfer to '.length),
    ),
    'transferFrom' when note.startsWith('Transfer from ') => copy.transferFrom(
      note.substring('Transfer from '.length),
    ),
    'transferFee' => () {
      final fee = RegExp(r'^Transfer fee from (.+) to (.+)$').firstMatch(note);
      return fee == null ? note : copy.transferFeeNote(fee[1]!, fee[2]!);
    }(),
    _ => note,
  };
}

Iterable<Widget> transactionDays(
  BuildContext context,
  LedgerSnapshot data,
  List<TransactionRow> entries,
  String currency,
) sync* {
  final grouped = <String, List<TransactionRow>>{};
  for (final row in entries) {
    (grouped[row.localDate] ??= []).add(row);
  }
  for (final day in grouped.entries) {
    final date = DateTime.parse(day.key);
    final current = day.key == dateKey(DateTime.now());
    var net = BigInt.zero;
    for (final row in day.value) {
      final category = data.categories[row.categoryId];
      if (category != null) net += walletMovement(row, category);
    }
    yield const SizedBox(height: 8);
    yield LedgerSection(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: [
              Text(
                DateFormat.d(context.languageTag).format(date),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      current
                          ? context.copy.today
                          : DateFormat.EEEE(context.languageTag).format(date),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      DateFormat.yMMMM(context.languageTag).format(date),
                      style: TextStyle(
                        fontSize: 13,
                        color: context.tokens.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                money(context, net, currency, signed: true, unit: false),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        for (final row in day.value) TransactionLine(data: data, entry: row),
      ],
    );
  }
}

class AmountLine extends StatelessWidget {
  const AmountLine({
    super.key,
    required this.label,
    required this.amount,
    required this.currency,
    this.signed = false,
    this.tone,
    this.unit = false,
  });
  final String label;
  final BigInt amount;
  final String currency;
  final bool signed;
  final Color? tone;
  final bool unit;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          money(context, amount, currency, signed: signed, unit: unit),
          style: TextStyle(
            color: tone,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class TransactionLine extends StatelessWidget {
  const TransactionLine({
    super.key,
    required this.data,
    required this.entry,
    this.details = false,
  });
  final LedgerSnapshot data;
  final TransactionRow entry;
  final bool details;

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final category = data.categories[entry.categoryId];
    final wallet = data.wallets[entry.walletId];
    if (category == null || wallet == null) return const SizedBox.shrink();
    final incoming = flowsIn(category);
    final name = categoryName(copy, category);
    final person =
        data.participants[data.liveParticipantId(entry.participantId)]?.name;
    final note = entryNote(context, entry);
    final detail = [
      if (details)
        DateFormat.MMMd(context.languageTag)
            .format(DateTime.parse(entry.localDate)),
      if (details) wallet.name,
      if (note != null && note.isNotEmpty) note,
      if (person != null)
        person
      else if (category.type == 'debt' && !details)
        copy.someone,
      if (!details && !entry.includeInReports) copy.excludedReports,
    ].join(' · ');
    return LedgerRow(
      title: name,
      subtitle: detail.isEmpty ? null : detail,
      leading: SizedBox.square(
        dimension: 40,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            LedgerAvatar(asset: category.icon ?? category.systemKey),
            if (!details)
              Positioned(
                bottom: -2,
                right: -3,
                child: Semantics(
                  label: wallet.name,
                  image: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.tokens.surface,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(1),
                      child: LedgerAvatar(
                        asset: wallet.icon ?? 'basic.wallet',
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      trailing: Semantics(
        label: incoming ? copy.inflow : copy.outflow,
        child: Text(
          money(
            context,
            BigInt.from(
              details && !incoming ? -entry.amountMinor : entry.amountMinor,
            ),
            wallet.currency,
            signed: details,
            unit: details,
          ),
          style: TextStyle(
            color: incoming ? context.tokens.inflow : context.tokens.outflow,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      onTap: () => openPage<void>(context, TransactionEditor(entry: entry)),
    );
  }
}
