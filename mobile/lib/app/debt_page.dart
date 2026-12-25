import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/category_layout.dart';
import '../data/ledger_report.dart';
import '../data/sync_store.dart';
import 'activity_page.dart';
import 'category_names.dart';
import 'ledger_ui.dart';
import 'transaction_editor.dart';

class DebtPage extends ConsumerWidget {
  const DebtPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(ledgerProvider);
    final data = snapshot.asData?.value;
    final copy = context.copy;
    if (data == null) {
      return Center(
        child: snapshot.isLoading
            ? const CircularProgressIndicator()
            : Text(copy.emptyDebt),
      );
    }
    final debt = LedgerDebt(data);
    final code = data.baseCurrency;
    final people = debt.people.entries.toList();
    for (final person in people) {
      person.value.entries.sort(newestFirst);
    }
    people.sort(
      (first, second) =>
          newestFirst(first.value.entries.first, second.value.entries.first),
    );
    final settled = people.where(
      (person) => person.value.movement == BigInt.zero,
    );
    final net = debt.receivable - debt.payable;
    return ListView(
      children: [
        LedgerSection(
          children: [
            AmountLine(
              label: copy.theyOweYou,
              amount: debt.receivable,
              currency: code,
              tone: context.tokens.inflow,
              unit: true,
            ),
            AmountLine(
              label: copy.youOwe,
              amount: debt.payable,
              currency: code,
              tone: context.tokens.outflow,
              unit: true,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(
                money(context, net, code, signed: true),
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (debt.omittedCurrencies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(
              copy.missingCurrencies(
                (debt.omittedCurrencies.toList()..sort()).join(', '),
              ),
              style: TextStyle(fontSize: 13, color: context.tokens.muted),
            ),
          ),
        if (people.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(copy.emptyDebt)),
          ),
        LedgerSection(
          children: [
            for (final person in people)
              if (person.value.movement != BigInt.zero)
                _DebtRow(data: data, id: person.key, group: person.value),
            if (settled.isNotEmpty)
              ExpansionTile(
                title: Text(copy.settled),
                trailing: Text('${settled.length}'),
                tilePadding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final person in settled)
                    _DebtRow(data: data, id: person.key, group: person.value),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _DebtRow extends StatelessWidget {
  const _DebtRow({required this.data, required this.id, required this.group});
  final LedgerSnapshot data;
  final String? id;
  final LedgerGroup group;

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final person = data.participants[id];
    final last = group.entries.first;
    final category = data.categories[last.categoryId];
    final amount = group.movement;
    return LedgerRow(
      title: person?.name ?? copy.someone,
      height: 64,
      subtitle: [
        if (category != null) categoryName(copy, category),
        DateFormat.MMMd(context.languageTag)
            .format(DateTime.parse(last.localDate)),
      ].join(' · '),
      leading: LedgerAvatar(
        asset: person?.avatar,
        initial: person?.name,
        identity: id,
        fallback: Icons.person_outline,
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            money(context, amount.abs(), data.baseCurrency),
            style: TextStyle(
              color: amount == BigInt.zero
                  ? context.tokens.text
                  : amount.isNegative
                  ? context.tokens.outflow
                  : context.tokens.inflow,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            amount == BigInt.zero
                ? copy.settled
                : amount.isNegative
                ? copy.youOwe.toLowerCase()
                : copy.owesYou,
            style: TextStyle(fontSize: 13, color: context.tokens.muted),
          ),
        ],
      ),
      onTap: () => openPage<void>(context, _DebtPerson(id: id)),
    );
  }
}

class _DebtPerson extends ConsumerWidget {
  const _DebtPerson({required this.id});
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(ledgerProvider).asData?.value;
    final copy = context.copy;
    final person = data?.participants[id];
    final name = person?.name ?? copy.someone;
    final group = data == null ? null : LedgerDebt(data).people[id];
    final amount = group?.movement ?? BigInt.zero;
    final code = data?.baseCurrency ?? 'VND';
    final actions = amount.isNegative
        ? ['debt.borrow', 'debt.repay']
        : ['debt.lend', 'debt.collect'];
    final catalog = data == null
        ? null
        : CategoryCatalog(data.categorySnapshot);
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: SafeArea(
        child: ListView(
          children: [
            const SizedBox(height: 8),
            LedgerSection(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      LedgerAvatar(
                        asset: person?.avatar,
                        initial: person?.name,
                        identity: id,
                        size: 56,
                        fallback: Icons.person_outline,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        amount == BigInt.zero
                            ? copy.settled
                            : amount.isNegative
                            ? copy.youOwe
                            : '$name ${copy.owesYou}',
                      ),
                      Text(
                        money(context, amount.abs(), code),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                if (data != null && catalog != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Row(
                      children: [
                        for (final key in actions)
                          if (catalog.layout.rows
                                  .where((row) => row.systemKey == key)
                                  .firstOrNull
                              case final category?)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: OutlinedButton(
                                  onPressed: () async {
                                    final wallets = data.wallets.values.where(
                                      (row) =>
                                          row.currency == code &&
                                          !row.isDeleted &&
                                          !row.isArchived &&
                                          catalog.available(category, row.id),
                                    );
                                    final wallet = wallets.length == 1
                                        ? wallets.single
                                        : await chooseItem(
                                            context,
                                            copy.wallet,
                                            wallets.map(
                                              (row) =>
                                                  (value: row, label: row.name),
                                            ),
                                          );
                                    if (wallet == null || !context.mounted) {
                                      return;
                                    }
                                    await openPage<void>(
                                      context,
                                      TransactionEditor(
                                        walletId: wallet.id,
                                        participantId: id,
                                        categoryId: category.id,
                                        amount:
                                            key == 'debt.collect' ||
                                                key == 'debt.repay'
                                            ? amount.abs()
                                            : null,
                                      ),
                                    );
                                  },
                                  child: Text(categoryName(copy, category)),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (group != null && data != null)
              LedgerSection(
                children: [
                  for (final row in group.entries..sort(newestFirst))
                    TransactionLine(data: data, entry: row, details: true),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
