import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/currency_minor_units.g.dart';
import '../data/database.dart';
import '../data/ledger_report.dart';
import 'activity_page.dart';
import 'category_names.dart';
import 'design_tokens.g.dart';
import 'ledger_ui.dart';

Color _movementColor(BuildContext context, BigInt amount) =>
    amount == BigInt.zero
    ? context.tokens.text
    : amount.isNegative
    ? context.tokens.outflow
    : context.tokens.inflow;

/// Convert a bounded chart coordinate after doing the monetary arithmetic in integers.
double _ratio(BigInt part, BigInt total) => total == BigInt.zero
    ? 0
    : ((part * BigInt.from(10000)) ~/ total).toInt() / 10000;

String reportAxisLabel(BuildContext context, BigInt minor, String currency) {
  final scale = BigInt.from(10).pow(currencyDigits(currency));
  final major = minor ~/ scale;
  for (final (size, suffix) in [
    (1000000000000, context.copy.compactTrillion),
    (1000000000, context.copy.compactBillion),
    (1000000, context.copy.compactMillion),
    (1000, context.copy.compactThousand),
  ]) {
    final threshold = BigInt.from(size);
    if (major < threshold) continue;
    final divisor = threshold * scale;
    final tenths = (minor * BigInt.from(10) + divisor ~/ BigInt.two) ~/ divisor;
    final decimal = NumberFormat.decimalPattern(context.languageTag)
        .symbols
        .DECIMAL_SEP;
    final fraction = tenths % BigInt.from(10);
    final whole = tenths ~/ BigInt.from(10);
    return '$whole${fraction == BigInt.zero ? '' : '$decimal$fraction'}$suffix';
  }
  final exact = money(context, minor, currency, unit: false);
  final decimal = RegExp.escape(
    NumberFormat.decimalPattern(context.languageTag).symbols.DECIMAL_SEP,
  );
  return exact.replaceFirst(RegExp('${decimal}0+\$'), '');
}

class ReportView extends StatefulWidget {
  const ReportView({
    super.key,
    required this.report,
    required this.period,
    required this.anchor,
  });
  final LedgerReport report;
  final LedgerPeriod period;
  final DateTime anchor;

  @override
  State<ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportView> {
  var _type = 'expense';
  final _drill = <(String, bool, bool)>[];
  final _targets = <(int, String, bool), FocusNode>{};

  FocusNode _target(String id, {bool chart = false}) =>
      _targets.putIfAbsent((_drill.length, id, chart), FocusNode.new);

  void _back() {
    late (String, bool, bool) previous;
    setState(() => previous = _drill.removeLast());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focus = _targets[(_drill.length, previous.$1, previous.$3)];
      if (focus?.context != null) {
        focus!.requestFocus();
        Scrollable.ensureVisible(focus.context!);
      }
    });
  }

  @override
  void dispose() {
    for (final target in _targets.values) {
      target.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final report = widget.report;
    final currency = report.currency;
    final data = report.ledger;
    final selected = _drill.isEmpty ? null : data.categories[_drill.last.$1];
    final trend =
        selected?.isDeleted == false && (_drill.lastOrNull?.$2 ?? false);
    final amounts = <String, BigInt>{};
    if (!trend) {
      for (final entry in report.categories.entries) {
        final row = data.categories[entry.key];
        if (row == null || row.type != _type) continue;
        if (selected != null &&
            row.id != selected.id &&
            row.parentId != selected.id) {
          continue;
        }
        final id = selected == null ? row.parentId ?? row.id : row.id;
        amounts.update(
          id,
          (amount) => amount + entry.value,
          ifAbsent: () => entry.value,
        );
      }
    }
    final ranked = amounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final colors = [
      for (final key in [
        'cat-orange',
        'cat-teal',
        'cat-purple',
        'cat-blue',
        'cat-red',
        'cat-gray',
      ])
        iconPalette[key]!,
    ];
    final slices = [
      for (final (index, row) in ranked.indexed)
        if (data.categories[row.key] case final category?)
          _Slice(category, row.value, colors[index % colors.length]),
    ];
    final total = slices.fold(BigInt.zero, (sum, slice) => sum + slice.amount);
    final tone = _type == 'expense'
        ? context.tokens.outflow
        : context.tokens.inflow;
    void drill(CategoryRow row, {bool chart = false}) {
      final childActivity = data.categories.values.any(
        (child) =>
            child.parentId == row.id && report.categories.containsKey(child.id),
      );
      setState(
        () => _drill.add((
          row.id,
          selected?.id == row.id || !childActivity,
          chart,
        )),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LedgerSection(
          children: [
            for (final (label, value) in [
              (copy.openingBalance, report.opening),
              (copy.endingBalance, report.ending),
              (copy.netIncome, report.ending - report.opening),
            ])
              AmountLine(
                label: label,
                amount: value,
                currency: currency,
                signed: true,
                tone: _movementColor(context, value),
              ),
          ],
        ),
        if (report.omittedCurrencies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(
              copy.missingCurrencies(
                (report.omittedCurrencies.toList()..sort()).join(', '),
              ),
              style: TextStyle(fontSize: 13, color: context.tokens.muted),
            ),
          ),
        const SizedBox(height: 8),
        Material(
          color: context.tokens.surface,
          child: Column(
            children: [
              LedgerTabs(
                items: {'expense': copy.expense, 'income': copy.income},
                value: _type,
                select: (type) => setState(() {
                  _type = type;
                  _drill.clear();
                }),
              ),
              if (selected != null)
                Row(
                  children: [
                    BackButton(onPressed: _back),
                    Expanded(
                      child: Text(
                        categoryName(copy, selected),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (trend)
                      Padding(
                        padding: const EdgeInsets.only(right: 20),
                        child: Text(
                          money(
                            context,
                            report.categories[selected.id] ?? BigInt.zero,
                            currency,
                          ),
                          style: TextStyle(
                            color: tone,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              if (trend && selected != null)
                _TrendChart(
                  key: ValueKey(selected.id),
                  report: report,
                  category: selected,
                  period: widget.period,
                  anchor: widget.anchor,
                  tone: tone,
                )
              else
                _DonutChart(
                  slices: slices,
                  total: total,
                  currency: currency,
                  tone: tone,
                  select: (row) => drill(row, chart: true),
                  focusFor: (id) => _target(id, chart: true),
                ),
            ],
          ),
        ),
        if (!trend) ...[
          const SizedBox(height: 8),
          LedgerSection(
            children: [
              if (slices.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(copy.emptyBreakdown),
                ),
              for (final slice in slices)
                LedgerRow(
                  title: selected?.id == slice.category.id
                      ? copy.reportDirectCategory(
                          categoryName(copy, slice.category),
                        )
                      : categoryName(copy, slice.category),
                  leading: LedgerAvatar(
                    asset: slice.category.icon ?? slice.category.systemKey,
                    size: 32,
                  ),
                  trailing: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        money(context, slice.amount, currency),
                        style: TextStyle(
                          color: tone,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        _percent(slice.amount, total),
                        style: TextStyle(
                          fontSize: 13,
                          color: context.tokens.muted,
                        ),
                      ),
                    ],
                  ),
                  onTap: () => drill(slice.category),
                  focusNode: _target(slice.category.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        _ReportDisclosure(
          title: copy.debt,
          groups: report.debt,
          report: report,
          people: true,
        ),
        if (report.other.isNotEmpty) ...[
          const SizedBox(height: 8),
          _ReportDisclosure(
            title: copy.other,
            groups: report.other,
            report: report,
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

String _percent(BigInt amount, BigInt total) => total == BigInt.zero
    ? '0%'
    : '${(amount * BigInt.from(100) + total ~/ BigInt.two) ~/ total}%';

class _Slice {
  const _Slice(this.category, this.amount, this.color);
  final CategoryRow category;
  final BigInt amount;
  final Color color;
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({
    required this.slices,
    required this.total,
    required this.currency,
    required this.tone,
    required this.select,
    required this.focusFor,
  });
  final List<_Slice> slices;
  final BigInt total;
  final String currency;
  final Color tone;
  final ValueChanged<CategoryRow> select;
  final FocusNode Function(String) focusFor;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 218,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, 218);
        final center = size.center(Offset.zero);
        final radius = math.min(64.0, size.width * .18);
        var angle = -math.pi / 2;
        final arcs = <(double, double, Color)>[];
        final labels = <(Offset, _Slice)>[];
        for (final slice in slices) {
          final sweep = _ratio(slice.amount, total) * math.pi * 2;
          final middle = angle + sweep / 2;
          arcs.add((angle, sweep, slice.color));
          labels.add((
            center + Offset(math.cos(middle), math.sin(middle)) * radius,
            slice,
          ));
          angle += sweep;
        }
        final callouts = <(Offset, Offset, bool, _Slice)>[];
        for (final right in [false, true]) {
          final side =
              labels
                  .where((label) => (label.$1.dx >= center.dx) == right)
                  .take(3)
                  .toList()
                ..sort((a, b) => a.$1.dy.compareTo(b.$1.dy));
          for (final (index, label) in side.indexed) {
            final y = side.length == 1
                ? label.$1.dy.clamp(31.0, 188.0)
                : 29.0 + 160 * index / (side.length - 1);
            final end = Offset(right ? size.width - 76 : 76, y);
            callouts.add((label.$1, end, right, label.$2));
          }
        }
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RingPainter(radius, arcs, [
                  for (final callout in callouts) (callout.$1, callout.$2),
                ], context.tokens.dividerStrong),
              ),
            ),
            Center(
              child: SizedBox(
                width: radius * 1.50,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    money(context, total, currency, unit: false),
                    style: TextStyle(
                      fontSize: 24,
                      color: tone,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            for (final (_, end, right, slice) in callouts)
              Positioned(
                left: right ? null : 4,
                right: right ? 4 : null,
                top: end.dy - 22,
                child: Semantics(
                  button: true,
                  label:
                      '${categoryName(context.copy, slice.category)}, ${_percent(slice.amount, total)}',
                  child: InkWell(
                    onTap: () => select(slice.category),
                    focusNode: focusFor(slice.category.id),
                    child: SizedBox(
                      width: 72,
                      height: 44,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          LedgerAvatar(
                            asset:
                                slice.category.icon ?? slice.category.systemKey,
                            size: 26,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _percent(slice.amount, total),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.radius, this.arcs, this.labels, this.grid);
  final double radius;
  final List<(double, double, Color)> arcs;
  final List<(Offset, Offset)> labels;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15
      ..color = grid;
    canvas.drawCircle(center, radius, ring);
    final bounds = Rect.fromCircle(center: center, radius: radius);
    for (final (start, length, color) in arcs) {
      ring.color = color;
      canvas.drawArc(bounds, start, length, false, ring);
    }
    final connector = Paint()
      ..color = grid
      ..strokeWidth = 1.4;
    for (final (from, end) in labels) {
      final middle = Offset((from.dx + end.dx) / 2, end.dy);
      canvas.drawLine(from, middle, connector);
      canvas.drawLine(middle, end, connector);
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      radius != oldDelegate.radius ||
      arcs != oldDelegate.arcs ||
      labels != oldDelegate.labels ||
      grid != oldDelegate.grid;
}

class _ReportDisclosure extends StatelessWidget {
  const _ReportDisclosure({
    required this.title,
    required this.groups,
    required this.report,
    this.people = false,
  });
  final String title;
  final Map<String?, LedgerGroup> groups;
  final LedgerReport report;
  final bool people;

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final data = report.ledger;
    final currency = report.currency;
    final ordered = groups.entries.toList();
    for (final group in ordered) {
      group.value.entries.sort(newestFirst);
    }
    ordered.sort(
      (a, b) => newestFirst(a.value.entries.first, b.value.entries.first),
    );
    final net = groups.values.fold(
      BigInt.zero,
      (sum, group) => sum + group.movement,
    );
    return Material(
      color: context.tokens.surface,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 20),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              money(context, net, currency, signed: true, unit: false),
              style: TextStyle(
                color: _movementColor(context, net),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        children: [
          for (final row in ordered)
            ExpansionTile(
              tilePadding: const EdgeInsets.fromLTRB(24, 0, 20, 0),
              leading: people
                  ? LedgerAvatar(
                      asset: data.participants[row.key]?.avatar,
                      initial: data.participants[row.key]?.name,
                      identity: row.key,
                      fallback: Icons.person_outline,
                    )
                  : LedgerAvatar(
                      asset:
                          data.categories[row.key]?.icon ??
                          data.categories[row.key]?.systemKey,
                      size: 32,
                    ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      people
                          ? data.participants[row.key]?.name ?? copy.someone
                          : data.categories[row.key] == null
                          ? copy.other
                          : categoryName(copy, data.categories[row.key]!),
                    ),
                  ),
                  Text(
                    money(
                      context,
                      row.value.movement,
                      currency,
                      unit: false,
                      signed: true,
                    ),
                  ),
                ],
              ),
              children: [
                for (final entry in row.value.entries)
                  TransactionLine(data: data, entry: entry, details: true),
              ],
            ),
          if (ordered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(copy.emptyBreakdown),
            ),
        ],
      ),
    );
  }
}

enum _BucketUnit { day, week, month, year }

class _Bar {
  _Bar(this.start, this.end, this.unit);
  final DateTime start;
  final DateTime end;
  final _BucketUnit unit;
  BigInt amount = BigInt.zero;

  bool includes(String key) =>
      key.compareTo(dateKey(start)) >= 0 && key.compareTo(dateKey(end)) < 0;

  String label(String locale, {bool compact = false}) => switch (unit) {
    _BucketUnit.day =>
      compact
          ? DateFormat.d(locale).format(start)
          : DateFormat.yMMMEd(locale).format(start),
    _BucketUnit.week =>
      compact
          ? DateFormat.Md(locale).format(start)
          : '${DateFormat.MMMd(locale).format(start)} – ${DateFormat.MMMd(locale).format(end.subtract(const Duration(days: 1)))}',
    _BucketUnit.month =>
      compact
          ? DateFormat.M(locale).format(start)
          : DateFormat.MMMM(locale).format(start),
    _BucketUnit.year => DateFormat.y(locale).format(start),
  };
}

class _TrendChart extends StatefulWidget {
  const _TrendChart({
    super.key,
    required this.report,
    required this.category,
    required this.period,
    required this.anchor,
    required this.tone,
  });
  final LedgerReport report;
  final CategoryRow category;
  final LedgerPeriod period;
  final DateTime anchor;
  final Color tone;
  @override
  State<_TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<_TrendChart> {
  String? _selection;

  List<_Bar> _bars() {
    final report = widget.report;
    final period = widget.period;
    final dates = report.entries.map((row) => row.localDate).toList()..sort();
    DateTime utcDate(String value) => calendarDay(DateTime.parse(value));
    final from = utcDate(
      report.range.from ?? dates.firstOrNull ?? dateKey(widget.anchor),
    );
    final end = report.range.to == null
        ? utcDate(dates.lastOrNull ?? dateKey(widget.anchor))
              .add(const Duration(days: 1))
        : utcDate(report.range.to!);
    final span = end.difference(from).inDays;
    final months = (end.year - from.year) * 12 + end.month - from.month;
    final unit = switch (period) {
      LedgerPeriod.day || LedgerPeriod.week => _BucketUnit.day,
      LedgerPeriod.month => _BucketUnit.week,
      LedgerPeriod.quarter || LedgerPeriod.year => _BucketUnit.month,
      _ when span <= 12 => _BucketUnit.day,
      _ when span <= 77 => _BucketUnit.week,
      _ when months < 12 => _BucketUnit.month,
      _ => _BucketUnit.year,
    };
    final limit = switch (period) {
      LedgerPeriod.quarter => DateTime.utc(from.year, from.month + 3),
      LedgerPeriod.year => DateTime.utc(from.year + 1),
      _ => end,
    };
    final stride = unit == _BucketUnit.year
        ? ((end.year - from.year + 12) ~/ 12).clamp(1, 1000)
        : 1;
    final bars = <_Bar>[];
    for (var day = from; day.isBefore(limit);) {
      final step = switch (unit) {
        _BucketUnit.day => day.add(const Duration(days: 1)),
        _BucketUnit.week => day.add(
          Duration(days: 7 - (day.weekday - report.ledger.weekStartsOn) % 7),
        ),
        _BucketUnit.month => DateTime.utc(day.year, day.month + 1),
        _BucketUnit.year => DateTime.utc(day.year + stride),
      };
      final next = step.isAfter(limit) ? limit : step;
      bars.add(_Bar(day, next, unit));
      day = next;
    }
    for (final row in report.entries) {
      if (row.categoryId != widget.category.id || !row.includeInReports) {
        continue;
      }
      final bucket = bars
          .where((bar) => bar.includes(row.localDate))
          .firstOrNull;
      if (bucket != null) bucket.amount += BigInt.from(row.amountMinor);
    }
    return bars;
  }

  @override
  Widget build(BuildContext context) {
    final bars = _bars();
    if (bars.isEmpty) return const SizedBox(height: 100);
    final report = widget.report;
    final code = report.currency;
    final copy = context.copy;
    final maximum = bars.fold(
      BigInt.zero,
      (highest, bar) => bar.amount > highest ? bar.amount : highest,
    );
    final preferred = bars.indexWhere(
      (bar) => dateKey(bar.start) == _selection,
    );
    final chosen = preferred < 0
        ? bars.indexWhere((bar) => bar.amount == maximum)
        : preferred;
    void select(int index) => setState(
      () => _selection = dateKey(bars[index.clamp(0, bars.length - 1)].start),
    );
    final selected = bars[chosen];
    final average =
        (bars.fold(BigInt.zero, (sum, bar) => sum + bar.amount) +
            BigInt.from(bars.length ~/ 2)) ~/
        BigInt.from(bars.length);
    final rawStep = maximum == BigInt.zero
        ? BigInt.one
        : (maximum + BigInt.from(3)) ~/ BigInt.from(4);
    final magnitude = BigInt.from(10).pow(rawStep.toString().length - 1);
    final step = ((rawStep + magnitude - BigInt.one) ~/ magnitude) * magnitude;
    final ceiling = step * BigInt.from(4);
    final locale = context.languageTag;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                bars.first.unit == _BucketUnit.month
                    ? copy.monthlyAverage
                    : copy.average,
              ),
              const SizedBox(width: 6),
              Text(
                money(context, average, code),
                style: TextStyle(
                  color: widget.tone,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 150,
            child: Stack(
              children: [
                for (var tick = 0; tick <= 4; tick++)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 21 + tick * 28.5,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 45,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              reportAxisLabel(
                                context,
                                step * BigInt.from(tick),
                                code,
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                color: context.tokens.muted,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            height: 1,
                            color: context.tokens.dividerStrong,
                          ),
                        ),
                      ],
                    ),
                  ),
                Positioned.fill(
                  left: 45,
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                          select(chosen - 1),
                      const SingleActivator(
                        LogicalKeyboardKey.arrowRight,
                      ): () =>
                          select(chosen + 1),
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (index, bar) in bars.indexed)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: index == chosen,
                              label:
                                  '${bar.label(locale)}, ${money(context, bar.amount, code)}',
                              child: InkWell(
                                onTap: () => select(index),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      height: 114 * _ratio(bar.amount, ceiling),
                                      width: bars.length > 7 ? 10 : 19,
                                      decoration: BoxDecoration(
                                        color: index == chosen
                                            ? widget.tone
                                            : widget.tone.withValues(
                                                alpha: .48,
                                              ),
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(3),
                                            ),
                                      ),
                                    ),
                                    SizedBox(
                                      height: 25,
                                      child: Center(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            bar.label(locale, compact: true),
                                            style: const TextStyle(
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text(selected.label(locale))),
              Text(
                money(context, selected.amount, code),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
