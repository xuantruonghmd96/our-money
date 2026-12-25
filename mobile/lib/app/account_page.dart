import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ledger_report.dart';
import 'categories_page.dart';
import 'ledger_ui.dart';
import 'people_pages.dart';
import 'settings_page.dart';
import 'wallets_page.dart';

class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = context.copy;
    final data = ref.watch(ledgerProvider).asData?.value;
    final amounts = data == null
        ? const <String, BigInt>{}
        : walletTotals(data, through: dateKey(DateTime.now()));
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        if (data != null) ...[
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.wallets,
                height: 64,
                leading: const LedgerAvatar(asset: 'basic.wallet'),
                trailing: amounts.isEmpty
                    ? null
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final amount in amounts.entries)
                            Text(
                              money(context, amount.value, amount.key),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                        ],
                      ),
                onTap: () => openPage<void>(context, const WalletsPage()),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        LedgerSection(
          children: [
            for (final (icon, label, page) in [
              (
                Icons.category_outlined,
                copy.categories,
                const CategoriesPage(),
              ),
              if (data != null)
                (
                  Icons.event_outlined,
                  copy.events,
                  const PeoplePage(events: true),
                ),
              if (data != null)
                (Icons.people_outline, copy.participants, const PeoplePage()),
              (Icons.settings_outlined, copy.settings, const SettingsPage()),
            ])
              LedgerRow(
                title: label,
                leading: Icon(icon, color: context.tokens.muted),
                onTap: () => openPage<void>(context, page),
              ),
          ],
        ),
      ],
    );
  }
}
