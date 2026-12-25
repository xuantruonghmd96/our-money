import 'database.dart';
import 'sync_store.dart';

enum LedgerPeriod { day, week, month, quarter, year, custom, all, future }

String dateKey(DateTime date) => date.toIso8601String().substring(0, 10);

DateTime calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

class DateBounds {
  const DateBounds(this.from, this.to);

  final String? from;
  final String? to;

  bool includes(String date) =>
      (from == null || date.compareTo(from!) >= 0) &&
      (to == null || date.compareTo(to!) < 0);

  static DateBounds resolve(
    LedgerPeriod period,
    DateTime anchor,
    DateTime today, {
    required int weekStartsOn,
    DateBounds? custom,
  }) {
    if (period == LedgerPeriod.all) return const DateBounds(null, null);
    if (period == LedgerPeriod.custom) return custom!;
    final day = calendarDay(anchor);
    final tomorrow = calendarDay(today).add(const Duration(days: 1));
    if (period == LedgerPeriod.future) {
      return DateBounds(dateKey(tomorrow), null);
    }
    final week = day.subtract(Duration(days: (day.weekday - weekStartsOn) % 7));
    final quarter = ((day.month - 1) ~/ 3) * 3 + 1;
    final (first, after) = switch (period) {
      LedgerPeriod.day => (day, day.add(const Duration(days: 1))),
      LedgerPeriod.week => (week, week.add(const Duration(days: 7))),
      LedgerPeriod.month => (
        DateTime.utc(day.year, day.month),
        DateTime.utc(day.year, day.month + 1),
      ),
      LedgerPeriod.quarter => (
        DateTime.utc(day.year, quarter),
        DateTime.utc(day.year, quarter + 3),
      ),
      _ => (DateTime.utc(day.year), DateTime.utc(day.year + 1)),
    };
    final end = tomorrow.isAfter(first) && tomorrow.isBefore(after)
        ? tomorrow
        : after;
    return DateBounds(dateKey(first), dateKey(end));
  }

  static DateTime step(LedgerPeriod period, DateTime date, int direction) {
    final day = calendarDay(date);
    return switch (period) {
      LedgerPeriod.day => day.add(Duration(days: direction)),
      LedgerPeriod.week => day.add(Duration(days: direction * 7)),
      LedgerPeriod.month => DateTime.utc(day.year, day.month + direction),
      LedgerPeriod.quarter => DateTime.utc(day.year, day.month + 3 * direction),
      LedgerPeriod.year => DateTime.utc(day.year + direction),
      _ => day,
    };
  }
}

bool flowsIn(CategoryRow category) =>
    category.type == 'income' || category.debtDirection == 'inflow';

BigInt walletMovement(TransactionRow entry, CategoryRow category) {
  final amount = BigInt.from(entry.amountMinor);
  return flowsIn(category) ? amount : -amount;
}

class LedgerReport {
  LedgerReport(
    this.ledger,
    this.range, {
    this.walletId,
    this.selectedCurrency,
  }) {
    for (final entry in ledger.visibleTransactions) {
      final wallet = ledger.wallets[entry.walletId]!;
      if (walletId == null ? wallet.excludeFromTotal : wallet.id != walletId) {
        continue;
      }
      final before =
          range.from != null && entry.localDate.compareTo(range.from!) < 0;
      if (!before && !range.includes(entry.localDate)) continue;
      if (wallet.currency != currency) {
        omittedCurrencies.add(wallet.currency);
        continue;
      }
      final category = ledger.categories[entry.categoryId];
      if (category == null) continue;
      final movement = walletMovement(entry, category);
      if (before) {
        opening += movement;
        continue;
      }
      entries.add(entry);
      if (movement.isNegative) {
        totalOutflow -= movement;
      } else {
        totalInflow += movement;
      }
      if (category.type == 'debt') {
        _group(
          debt,
          ledger.liveParticipantId(entry.participantId),
          entry,
          movement,
        );
      } else if (entry.includeInReports) {
        categories.update(
          category.id,
          (amount) => amount + movement.abs(),
          ifAbsent: () => movement.abs(),
        );
        if (movement.isNegative) {
          outflow -= movement;
        } else {
          inflow += movement;
        }
      } else {
        _group(other, category.id, entry, movement);
      }
    }
  }

  final LedgerSnapshot ledger;
  final DateBounds range;
  final String? walletId;
  final String? selectedCurrency;
  String get currency => selectedCurrency ?? ledger.baseCurrency;
  BigInt opening = BigInt.zero;
  BigInt totalInflow = BigInt.zero;
  BigInt totalOutflow = BigInt.zero;
  BigInt inflow = BigInt.zero;
  BigInt outflow = BigInt.zero;
  BigInt get ending => opening + totalInflow - totalOutflow;
  final omittedCurrencies = <String>{};
  final entries = <TransactionRow>[];
  final categories = <String, BigInt>{};
  final debt = <String?, LedgerGroup>{};
  final other = <String?, LedgerGroup>{};
}

class LedgerGroup {
  BigInt movement = BigInt.zero;
  final entries = <TransactionRow>[];
}

void _group(
  Map<String?, LedgerGroup> groups,
  String? id,
  TransactionRow entry,
  BigInt movement,
) {
  final group = groups.putIfAbsent(id, LedgerGroup.new);
  group.movement += movement;
  group.entries.add(entry);
}

class LedgerDebt {
  LedgerDebt(LedgerSnapshot ledger) {
    for (final entry in ledger.visibleTransactions) {
      final category = ledger.categories[entry.categoryId];
      if (category?.type != 'debt') continue;
      final currency = ledger.wallets[entry.walletId]!.currency;
      if (currency != ledger.baseCurrency) {
        omittedCurrencies.add(currency);
        continue;
      }
      _group(
        people,
        ledger.liveParticipantId(entry.participantId),
        entry,
        -walletMovement(entry, category!),
      );
    }
  }

  final people = <String?, LedgerGroup>{};
  final omittedCurrencies = <String>{};
  BigInt get receivable => people.values
      .where((group) => !group.movement.isNegative)
      .fold(BigInt.zero, (sum, group) => sum + group.movement);
  BigInt get payable => people.values
      .where((group) => group.movement.isNegative)
      .fold(BigInt.zero, (sum, group) => sum - group.movement);
}

BigInt walletBalance(
  LedgerSnapshot ledger,
  String walletId, {
  String? through,
}) {
  var balance = BigInt.zero;
  for (final entry in ledger.visibleTransactions) {
    if (entry.walletId != walletId ||
        (through != null && entry.localDate.compareTo(through) > 0)) {
      continue;
    }
    final category = ledger.categories[entry.categoryId];
    if (category != null) balance += walletMovement(entry, category);
  }
  return balance;
}

Map<String, BigInt> walletTotals(LedgerSnapshot ledger, {String? through}) {
  final balances = <String, BigInt>{};
  for (final wallet in ledger.wallets.values) {
    if (!wallet.isDeleted && !wallet.excludeFromTotal) {
      balances.putIfAbsent(wallet.currency, () => BigInt.zero);
    }
  }
  for (final row in ledger.visibleTransactions) {
    final wallet = ledger.wallets[row.walletId]!;
    final category = ledger.categories[row.categoryId];
    if (wallet.excludeFromTotal ||
        category == null ||
        through != null && row.localDate.compareTo(through) > 0) {
      continue;
    }
    balances[wallet.currency] =
        balances[wallet.currency]! + walletMovement(row, category);
  }
  return balances;
}
