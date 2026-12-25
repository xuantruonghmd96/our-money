import 'package:drift/drift.dart' show Value;
import 'package:unorm_dart/unorm_dart.dart' as unicode;
import 'package:uuid/uuid.dart';

import '../api/client.g.dart';
import 'category_layout.dart';
import 'database.dart';
import 'ledger_report.dart';
import 'sync_store.dart';
import 'transfer_rate.dart';

enum LedgerProblem {
  invalid,
  unavailable,
  categoryInUse,
  pairChanged,
  noDifference,
}

class LedgerException implements Exception {
  const LedgerException(this.problem);
  final LedgerProblem problem;
}

const _invalid = LedgerException(LedgerProblem.invalid);
const _unavailable = LedgerException(LedgerProblem.unavailable);
const _pairChanged = LedgerException(LedgerProblem.pairChanged);

final _maxMinor = BigInt.from(9223372036854775807);

String personKey(String name) => unicode.nfc(name.trim()).toLowerCase();

typedef TransferMembers = ({
  TransactionRow source,
  TransactionRow destination,
  TransactionRow? fee,
});

TransferMembers? transferMembers(LedgerSnapshot data, TransactionRow entry) {
  final source = entry.transferDestinationId != null
      ? entry
      : data.transactions.values
            .where((row) => row.transferDestinationId == entry.id)
            .firstOrNull;
  final destination = data.transactions[source?.transferDestinationId];
  if (source == null || destination == null) return null;
  return (
    source: source,
    destination: destination,
    fee: data.transactions[source.transferFeeId],
  );
}

TransactionRow? linkedPeer(LedgerSnapshot data, TransactionRow entry) {
  final members = transferMembers(data, entry);
  if (members == null) return null;
  final peer = members.source.id == entry.id
      ? members.destination
      : members.source;
  return peer.isDeleted ? null : peer;
}

TransactionRow? livePair(LedgerSnapshot data, TransactionRow entry) {
  final peer = linkedPeer(data, entry);
  return data.wallets[peer?.walletId]?.isDeleted == false ? peer : null;
}

/// A wallet tombstone hides its side and leaves the linked fee intact.
TransactionRow? feeForTransferDeletion(
  LedgerSnapshot data,
  TransactionRow entry,
  bool? applyToPair,
) {
  final fee = transferMembers(data, entry)?.fee;
  if (fee == null || fee.isDeleted) return null;
  return applyToPair == true || linkedPeer(data, entry) == null ? fee : null;
}

class LedgerService {
  LedgerService(this.store, this.afterEdit, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now;

  final SyncStore store;
  final void Function() afterEdit;
  final DateTime Function() clock;
  final _uuid = const Uuid();

  Future<T> _write<T>(
    Future<(T, List<SyncChange>)> Function(LedgerSnapshot, String) prepare,
  ) async {
    var edited = false;
    final result = await store.writeLedger((data) async {
      var time = clock().toUtc();
      final timestamps = [
        ...data.wallets.values.map((row) => row.clientUpdatedAt),
        ...data.transactions.values.map((row) => row.clientUpdatedAt),
        ...data.categories.values
            .where((row) => row.ownerId != null)
            .map((row) => row.clientUpdatedAt),
        ...data.settings.map((row) => row.clientUpdatedAt),
        ...data.assignments.map((row) => row.clientUpdatedAt),
        ...data.events.values.map((row) => row.clientUpdatedAt),
        ...data.participants.values.map((row) => row.clientUpdatedAt),
      ];
      for (final timestamp in timestamps) {
        if (!time.isAfter(timestamp)) {
          time = timestamp.add(const Duration(microseconds: 1));
        }
      }
      final result = await prepare(data, time.toIso8601String());
      edited = result.$2.isNotEmpty;
      return result;
    });
    if (edited) afterEdit();
    return result;
  }

  static String _name(String value) {
    final name = value.trim();
    if (name.isEmpty || name.contains('\u0000')) throw _invalid;
    return name;
  }

  static String? _text(String? value) {
    final text = value?.trim();
    if (text?.contains('\u0000') == true) throw _invalid;
    return text == null || text.isEmpty ? null : text;
  }

  Future<void> saveReportingPreferences({
    String? currency,
    int? weekStartsOn,
  }) => _write((data, timestamp) async {
    final existing = data.preferences;
    if (existing == null) throw _unavailable;
    final base = currency ?? existing.baseCurrency;
    final start = weekStartsOn ?? existing.weekStartsOn;
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(base) || start < 0 || start > 6) {
      throw _invalid;
    }
    final updated = DateTime.parse(timestamp);
    final time = updated.isAfter(existing.clientUpdatedAt)
        ? timestamp
        : existing.clientUpdatedAt
              .add(const Duration(microseconds: 1))
              .toIso8601String();
    return (
      null,
      [
        SyncPreferencesChange(
          id: existing.id,
          clientUpdatedAt: time,
          isDeleted: false,
          data: SyncPreferences(
            baseCurrency: base,
            weekStartsOn: start,
            language: SyncPreferencesLanguage.fromJson(existing.language),
            categoryOrder: existing.categoryOrder,
            categoryArrangement: existing.categoryArrangement,
            applyReportingSettings: true,
          ),
        ),
      ],
    );
  });

  WalletRow _wallet(LedgerSnapshot data, String id, {bool active = false}) {
    final wallet = data.wallets[id];
    if (wallet == null || wallet.isDeleted || active && wallet.isArchived) {
      throw _unavailable;
    }
    return wallet;
  }

  CategoryRow _category(LedgerSnapshot data, String id) {
    final category = CategoryCatalog(data.categorySnapshot).layout.byId[id];
    if (category == null) throw _unavailable;
    return category;
  }

  CategoryRow _system(LedgerSnapshot data, String key) =>
      data.categories.values
          .where((row) => !row.isDeleted && row.systemKey == key)
          .firstOrNull ??
      (throw _unavailable);

  SyncWallet _walletFields(WalletRow wallet) => SyncWallet(
    name: wallet.name,
    type: SyncWalletType.fromJson(wallet.type),
    currency: wallet.currency,
    isArchived: wallet.isArchived,
    excludeFromTotal: wallet.excludeFromTotal,
    icon: wallet.icon,
    creditLimitMinor: wallet.creditLimitMinor,
  );

  Future<String> saveWallet({
    String? id,
    required SyncWallet wallet,
    int openingMinor = 0,
    required DateTime date,
  }) => _write((data, timestamp) async {
    final existing = id == null ? null : _wallet(data, id);
    if (existing != null &&
        (existing.type != wallet.type.wireValue ||
            existing.currency != wallet.currency ||
            openingMinor != 0)) {
      throw _invalid;
    }
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(wallet.currency) ||
        (wallet.creditLimitMinor ?? 0) < 0 ||
        wallet.type == SyncWalletType.regular &&
            wallet.creditLimitMinor != null ||
        wallet.type == SyncWalletType.credit && openingMinor > 0) {
      throw _invalid;
    }
    final key = id ?? _uuid.v7();
    return (
      key,
      [
        SyncWalletChange(
          id: key,
          clientUpdatedAt: timestamp,
          isDeleted: false,
          data: SyncWallet(
            name: _name(wallet.name),
            type: wallet.type,
            currency: wallet.currency,
            icon: wallet.icon,
            creditLimitMinor: wallet.creditLimitMinor,
            isArchived: wallet.isArchived,
            excludeFromTotal: wallet.excludeFromTotal,
          ),
        ),
        if (openingMinor != 0)
          _automatic(
            data,
            timestamp,
            key,
            BigInt.from(openingMinor),
            date,
            SyncTransactionOrigin.openingBalance,
          ),
      ],
    );
  });

  Future<void> deleteWallet(String id) => _write(
    (data, timestamp) async => (
      null,
      [
        SyncWalletChange(
          id: id,
          clientUpdatedAt: timestamp,
          isDeleted: true,
          data: _walletFields(_wallet(data, id)),
        ),
      ],
    ),
  );

  Future<void> adjustBalance(String walletId, int newBalance, DateTime date) =>
      _write((data, timestamp) async {
        _wallet(data, walletId, active: true);
        final difference =
            BigInt.from(newBalance) -
            walletBalance(data, walletId, through: dateKey(date));
        if (difference == BigInt.zero) {
          throw const LedgerException(LedgerProblem.noDifference);
        }
        return (
          null,
          [
            _automatic(
              data,
              timestamp,
              walletId,
              difference,
              date,
              SyncTransactionOrigin.balanceAdjustment,
            ),
          ],
        );
      });

  SyncTransactionChange _automatic(
    LedgerSnapshot data,
    String timestamp,
    String walletId,
    BigInt difference,
    DateTime date,
    SyncTransactionOrigin origin,
  ) {
    if (difference.abs() > _maxMinor) throw _invalid;
    final category = _system(
      data,
      difference.isNegative ? 'expense.other' : 'income.other',
    );
    return _newEntry(
      id: _uuid.v7(),
      timestamp: timestamp,
      walletId: walletId,
      categoryId: category.id,
      amount: difference.abs().toInt(),
      date: date,
      note: origin == SyncTransactionOrigin.openingBalance
          ? 'Opening balance'
          : 'Balance adjustment',
      include: false,
      origin: origin,
    );
  }

  SyncTransactionChange _newEntry({
    required String id,
    required String timestamp,
    required String walletId,
    required String categoryId,
    required int amount,
    required DateTime date,
    required String? note,
    required bool include,
    bool overridden = false,
    String? participantId,
    String? eventId,
    String? destinationId,
    String? feeId,
    String? rate,
    SyncTransactionOrigin? origin,
    SyncTransactionGeneratedNote? generatedNote,
  }) => SyncTransactionChange(
    id: id,
    clientUpdatedAt: timestamp,
    isDeleted: false,
    data: SyncTransaction(
      walletId: walletId,
      categoryId: categoryId,
      amountMinor: amount,
      occurredAt: date.toUtc().toIso8601String(),
      localDate: dateKey(date),
      note: note,
      includeInReports: include,
      reportFlagOverridden: overridden,
      participantId: participantId,
      eventId: eventId,
      transferDestinationId: destinationId,
      transferFeeId: feeId,
      transferRate: rate,
      origin: origin,
      generatedNote:
          generatedNote ??
          (origin == null
              ? null
              : SyncTransactionGeneratedNote.fromJson(origin.wireValue)),
      createdBy: store.accountId,
      lastEditedBy: store.accountId,
    ),
  );

  Future<void> transfer({
    required String fromId,
    required String toId,
    required int amount,
    int? receivedAmount,
    int? fee,
    required DateTime date,
    String? note,
    bool? include,
  }) => _write((data, timestamp) async {
    final from = _wallet(data, fromId, active: true);
    final to = _wallet(data, toId, active: true);
    final received = from.currency == to.currency
        ? amount
        : receivedAmount ?? 0;
    if (from == to ||
        amount <= 0 ||
        received <= 0 ||
        (fee != null && fee <= 0)) {
      throw _invalid;
    }
    final rate = transferRate(from, amount, to, received);
    if (rate == null) throw _invalid;
    final sourceId = _uuid.v7();
    final targetId = _uuid.v7();
    final feeId = fee == null ? null : _uuid.v7();
    return (
      null,
      [
        _newEntry(
          id: sourceId,
          timestamp: timestamp,
          walletId: fromId,
          categoryId: _system(data, 'expense.sent_money').id,
          amount: amount,
          date: date,
          note: _text(note) ?? 'Transfer to ${to.name}',
          generatedNote: _text(note) == null
              ? SyncTransactionGeneratedNote.transferTo
              : null,
          include: include ?? false,
          overridden: include != null,
          destinationId: targetId,
          feeId: feeId,
          rate: rate,
        ),
        _newEntry(
          id: targetId,
          timestamp: timestamp,
          walletId: toId,
          categoryId: _system(data, 'income.received_money').id,
          amount: received,
          date: date,
          note: 'Transfer from ${from.name}',
          generatedNote: SyncTransactionGeneratedNote.transferFrom,
          include: include ?? false,
          overridden: include != null,
        ),
        if (fee != null)
          _newEntry(
            id: feeId!,
            timestamp: timestamp,
            walletId: fromId,
            categoryId: _system(data, 'expense.other').id,
            amount: fee,
            date: date,
            note: 'Transfer fee from ${from.name} to ${to.name}',
            generatedNote: SyncTransactionGeneratedNote.transferFee,
            include: true,
          ),
      ],
    );
  });

  Future<SyncTransactionChange> _snapshotEntry(
    TransactionRow row,
    String timestamp, {
    bool deleted = false,
    String? mergedFrom,
    bool keepOrigin = true,
    bool keepMergeIntent = true,
  }) async {
    final pending = await store.pendingTransaction(row.id);
    final mergeSource = keepMergeIntent
        ? pending?.categoryMergeFromId ?? mergedFrom
        : null;
    return SyncTransactionChange(
      id: row.id,
      clientUpdatedAt: timestamp,
      isDeleted: deleted || row.isDeleted,
      data: SyncTransaction(
        walletId: row.walletId,
        categoryId: row.categoryId,
        amountMinor: row.amountMinor,
        occurredAt: row.occurredAt.toIso8601String(),
        localDate: row.localDate,
        note: row.note,
        generatedNote: row.generatedNote == null
            ? null
            : SyncTransactionGeneratedNote.fromJson(row.generatedNote),
        includeInReports: row.includeInReports,
        reportFlagOverridden: row.reportFlagOverridden,
        participantId: row.participantId,
        eventId: row.eventId,
        transferDestinationId: row.transferDestinationId,
        transferFeeId: row.transferFeeId,
        transferRate: row.transferRate,
        createdBy: row.createdBy,
        lastEditedBy: store.accountId,
        origin: keepOrigin ? pending?.origin : null,
        categoryMergeFromId: mergeSource == row.categoryId ? null : mergeSource,
      ),
    );
  }

  Future<void> saveEntry({
    String? id,
    required String walletId,
    required String categoryId,
    required int amount,
    required DateTime date,
    String? note,
    String? participantId,
    String? eventId,
    bool? include,
    bool? applyToPair,
    int? pairAmount,
  }) => _write((data, timestamp) async {
    final existing = data.transactions[id];
    final wallet = _wallet(
      data,
      walletId,
      active: existing?.walletId != walletId,
    );
    final category = _category(data, categoryId);
    final catalog = CategoryCatalog(data.categorySnapshot);
    final cleanNote = _text(note);
    if (amount <= 0) throw _invalid;
    if (id != null && (existing == null || existing.isDeleted)) {
      throw _unavailable;
    }
    if ((existing?.categoryId != categoryId ||
            existing?.walletId != walletId) &&
        !(existing == null
            ? catalog.available(category, walletId)
            : catalog.coversWallet(category, walletId))) {
      throw _unavailable;
    }
    if (participantId != null &&
        participantId != existing?.participantId &&
        data.liveParticipantId(participantId) == null) {
      throw _unavailable;
    }
    if (eventId != null &&
        eventId != existing?.eventId &&
        data.events[eventId]?.isDeleted != false) {
      throw _unavailable;
    }
    if (existing == null) {
      return (
        null,
        [
          _newEntry(
            id: _uuid.v7(),
            timestamp: timestamp,
            walletId: walletId,
            categoryId: categoryId,
            amount: amount,
            date: date,
            note: cleanNote,
            include: include ?? category.type != 'debt',
            overridden: include != null,
            participantId: participantId,
            eventId: eventId,
          ),
        ],
      );
    }

    final pair = linkedPeer(data, existing);
    final visible = data.wallets[pair?.walletId]?.isDeleted == false;
    if (visible && applyToPair == null || !visible && applyToPair == true) {
      throw _pairChanged;
    }
    if (pair != null &&
        (existing.walletId != walletId || existing.categoryId != categoryId)) {
      throw _invalid;
    }
    final updated = existing.copyWith(
      walletId: walletId,
      categoryId: categoryId,
      amountMinor: amount,
      occurredAt: existing.localDate == dateKey(date)
          ? existing.occurredAt
          : date.toUtc(),
      localDate: dateKey(date),
      note: Value(cleanNote),
      generatedNote: Value(
        cleanNote == existing.note ? existing.generatedNote : null,
      ),
      participantId: Value(participantId),
      eventId: Value(eventId),
      includeInReports:
          include ??
          (existing.categoryId != categoryId && !existing.reportFlagOverridden
              ? category.type != 'debt'
              : existing.includeInReports),
      reportFlagOverridden: existing.reportFlagOverridden || include != null,
    );
    final changes = <SyncChange>[];
    var main = updated;
    if (pair != null) {
      final peerWallet = data.wallets[pair.walletId];
      if (peerWallet == null) throw _unavailable;
      final peerAmount = applyToPair != true
          ? pair.amountMinor
          : wallet.currency == peerWallet.currency
          ? amount == existing.amountMinor
                ? pair.amountMinor
                : amount
          : pairAmount ?? pair.amountMinor;
      if (peerAmount <= 0) throw _invalid;
      final members = transferMembers(data, existing)!;
      final outgoing = members.source.id == existing.id;
      final rateChanged =
          amount != existing.amountMinor || peerAmount != pair.amountMinor;
      final rate = rateChanged
          ? (outgoing
                ? transferRate(wallet, amount, peerWallet, peerAmount)
                : transferRate(peerWallet, peerAmount, wallet, amount))
          : members.source.transferRate;
      if (rateChanged && rate == null) throw _invalid;
      final timingChanged = updated.localDate != existing.localDate;
      final peer = pair.copyWith(
        amountMinor: peerAmount,
        localDate: applyToPair == true && timingChanged
            ? updated.localDate
            : pair.localDate,
        occurredAt: applyToPair == true && timingChanged
            ? updated.occurredAt
            : pair.occurredAt,
        note: Value(
          applyToPair == true && updated.note != existing.note
              ? updated.note
              : pair.note,
        ),
        generatedNote: Value(
          applyToPair == true && updated.note != existing.note
              ? null
              : pair.generatedNote,
        ),
        includeInReports: applyToPair == true
            ? include ?? pair.includeInReports
            : pair.includeInReports,
        reportFlagOverridden:
            pair.reportFlagOverridden || applyToPair == true && include != null,
        transferRate: Value(outgoing ? pair.transferRate : rate),
      );
      if (outgoing) main = main.copyWith(transferRate: Value(rate));
      if (applyToPair == true) {
        changes.add(await _snapshotEntry(peer, timestamp));
      }
    }
    final pendingOrigin = (await store.pendingTransaction(main.id))?.origin;
    final retainOrigin =
        pendingOrigin != null &&
        main.note == existing.note &&
        main.walletId == existing.walletId &&
        main.categoryId == existing.categoryId &&
        main.eventId == null &&
        main.participantId == null &&
        !main.reportFlagOverridden;
    if (pendingOrigin != null &&
        !retainOrigin &&
        !main.includeInReports &&
        !main.reportFlagOverridden &&
        category.type != 'debt') {
      main = main.copyWith(reportFlagOverridden: true);
    }
    changes.add(
      await _snapshotEntry(
        main,
        timestamp,
        keepOrigin: retainOrigin,
        keepMergeIntent: main.categoryId == existing.categoryId,
      ),
    );
    return (null, changes);
  });

  Future<void> deleteEntry(String id, {bool? applyToPair}) => _write((
    data,
    timestamp,
  ) async {
    final row = data.transactions[id];
    if (row == null || row.isDeleted) throw _unavailable;
    final pair = livePair(data, row);
    if (pair != null && applyToPair == null ||
        pair == null && applyToPair == true) {
      throw _pairChanged;
    }
    final fee = feeForTransferDeletion(data, row, applyToPair);
    return (
      null,
      [
        await _snapshotEntry(row, timestamp, deleted: true),
        if (pair != null && applyToPair == true)
          await _snapshotEntry(pair, timestamp, deleted: true),
        if (fee != null) await _snapshotEntry(fee, timestamp, deleted: true),
      ],
    );
  });

  Future<void> saveEvent({
    String? id,
    required SyncEvent event,
    bool deleted = false,
  }) => _write((data, timestamp) async {
    if (id != null && data.events[id]?.isDeleted != false) throw _unavailable;
    if (event.startDate != null &&
        event.endDate != null &&
        event.startDate!.compareTo(event.endDate!) > 0) {
      throw _invalid;
    }
    return (
      null,
      [
        SyncEventChange(
          id: id ?? _uuid.v7(),
          clientUpdatedAt: timestamp,
          isDeleted: deleted,
          data: SyncEvent(
            name: _name(event.name),
            icon: event.icon,
            startDate: event.startDate,
            endDate: event.endDate,
            note: _text(event.note),
          ),
        ),
      ],
    );
  });

  Future<String> saveParticipant(
    String name, {
    String? id,
    String? avatar,
    bool deleted = false,
  }) => _write((data, timestamp) async {
    if (id != null && data.participants[id]?.isDeleted != false) {
      throw _unavailable;
    }
    final clean = _name(name);
    final duplicate = data.participants.values
        .where(
          (row) => !row.isDeleted && personKey(row.name) == personKey(clean),
        )
        .firstOrNull;
    if (id == null && duplicate != null) return (duplicate.id, <SyncChange>[]);
    final key = id ?? _uuid.v7();
    return (
      key,
      [
        SyncParticipantChange(
          id: key,
          clientUpdatedAt: timestamp,
          isDeleted: deleted,
          data: SyncParticipant(
            name: clean,
            avatar: id == null ? avatar : data.participants[id]?.avatar,
          ),
        ),
      ],
    );
  });

  Future<void> saveCategory({
    String? id,
    required String type,
    required String name,
    String? icon,
    String? parentId,
    required bool hidden,
    Set<String>? walletIds,
  }) => _write((data, timestamp) async {
    final existing = id == null ? null : _category(data, id);
    final catalog = CategoryCatalog(data.categorySnapshot);
    final system = existing?.systemKey != null;
    if (!system &&
        (type == 'debt' || existing != null && type != existing.type)) {
      throw _invalid;
    }
    if (!system && parentId != null) {
      final parent = catalog.layout.byId[parentId];
      if (parent == null ||
          parent.parentId != null ||
          parent.type != type ||
          parentId == id ||
          catalog.layout.rows.any((row) => id != null && row.parentId == id)) {
        throw _invalid;
      }
    }
    if (walletIds?.isEmpty == true) throw _invalid;
    final key = id ?? _uuid.v7();
    final selected = walletIds ?? <String>{};
    final assignments = data.assignments
        .where((row) => row.categoryId == key)
        .toList();
    for (final walletId in selected) {
      if (!assignments.any(
        (row) => !row.isDeleted && row.walletId == walletId,
      )) {
        _wallet(data, walletId, active: true);
      }
    }
    final setting = data.settings
        .where((row) => row.categoryId == key)
        .firstOrNull;
    return (
      null,
      [
        if (!system)
          SyncCategoryChange(
            id: key,
            clientUpdatedAt: timestamp,
            isDeleted: false,
            data: SyncCategory(
              type: SyncCategoryType.fromJson(type),
              name: _name(name),
              icon: icon,
              parentId: parentId,
              appliesToAllWallets: walletIds == null,
            ),
          ),
        if (setting != null || hidden || system && walletIds != null)
          SyncCategorySettingChange(
            id: setting?.id ?? _uuid.v7(),
            clientUpdatedAt: timestamp,
            isDeleted: false,
            data: SyncCategorySetting(
              categoryId: key,
              hiddenFromCreation: hidden,
              restrictSystemWallets: system && walletIds != null,
            ),
          ),
        for (final assignment in assignments)
          if (!assignment.isDeleted && !selected.contains(assignment.walletId))
            _assignment(
              assignment.id,
              key,
              assignment.walletId,
              timestamp,
              deleted: true,
            ),
        for (final walletId in selected)
          if (!assignments.any(
            (row) => !row.isDeleted && row.walletId == walletId,
          ))
            _assignment(_uuid.v7(), key, walletId, timestamp),
      ],
    );
  });

  SyncCategoryWalletChange _assignment(
    String id,
    String categoryId,
    String walletId,
    String timestamp, {
    bool deleted = false,
  }) => SyncCategoryWalletChange(
    id: id,
    clientUpdatedAt: timestamp,
    isDeleted: deleted,
    data: SyncCategoryWallet(categoryId: categoryId, walletId: walletId),
  );

  SyncCategoryChange _categoryChange(
    CategoryRow row,
    String timestamp, {
    bool deleted = false,
  }) => SyncCategoryChange(
    id: row.id,
    clientUpdatedAt: timestamp,
    isDeleted: deleted,
    data: SyncCategory(
      type: SyncCategoryType.fromJson(row.type),
      name: row.name,
      icon: row.icon,
      parentId: deleted ? row.parentId : null,
      appliesToAllWallets: row.appliesToAllWallets,
    ),
  );

  Future<void> deleteCategory(String id) => _write((data, timestamp) async {
    final source = _category(data, id);
    if (source.systemKey != null) throw _unavailable;
    if (data.transactions.values.any(
      (row) => !row.isDeleted && row.categoryId == id,
    )) {
      throw const LedgerException(LedgerProblem.categoryInUse);
    }
    return (
      null,
      [
        _categoryChange(source, timestamp, deleted: true),
        for (final child in CategoryCatalog(data.categorySnapshot).layout.rows)
          if (child.parentId == id) _categoryChange(child, timestamp),
      ],
    );
  });

  Future<void> mergeCategories(String fromId, String toId) => _write((
    data,
    timestamp,
  ) async {
    final source = _category(data, fromId);
    final target = _category(data, toId);
    final catalog = CategoryCatalog(data.categorySnapshot);
    final affected = data.transactions.values.where(
      (row) => !row.isDeleted && row.categoryId == fromId,
    );
    if (fromId == toId ||
        source.type == 'debt' ||
        source.type != target.type ||
        affected.any((row) => !catalog.coversWallet(target, row.walletId))) {
      throw _invalid;
    }
    return (
      null,
      [
        for (final row in affected)
          await _snapshotEntry(
            row.copyWith(categoryId: toId),
            timestamp,
            mergedFrom: fromId,
          ),
      ],
    );
  });
}
