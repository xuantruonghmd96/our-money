import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/session_controller.dart';
import '../data/ledger_report.dart';
import 'categories_page.dart';
import 'ledger_ui.dart';
import 'people_pages.dart';
import 'settings_page.dart';
import 'sign_in_page.dart';
import 'wallets_page.dart';

class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = context.copy;
    final colors = context.tokens;
    final session = ref.watch(sessionControllerProvider);
    final email = session?.email;
    final problem = session?.problem;
    final data = ref.watch(ledgerProvider).asData?.value;
    final amounts = data == null
        ? const <String, BigInt>{}
        : walletTotals(data, through: dateKey(DateTime.now()));
    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        if (session != null && email != null) ...[
          LedgerSection(
            children: [
              LedgerRow(
                title: email,
                height: 88,
                leadingGap: 16,
                titleWeight: FontWeight.w600,
                leading: ExcludeSemantics(
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: colors.selected,
                    foregroundColor: colors.onSelected,
                    child: Text(
                      email.characters.firstOrNull?.toUpperCase() ?? '',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              if (session.needsSignIn || problem != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          problem == null
                              ? copy.syncSignInRequired
                              : sessionProblemMessage(copy, problem),
                        ),
                      ),
                      if (session.needsSignIn)
                        GoogleSignInButton(
                          onPressed: session.busy ? null : session.signIn,
                        ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        LedgerSection(
          dividerInset: 0,
          children: [
            if (data != null)
              LedgerRow(
                title: copy.wallets,
                leadingGap: 16,
                leading: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: colors.muted,
                ),
                trailing: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width / 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (amounts.isNotEmpty) ...[
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final amount in amounts.entries)
                                Text(
                                  money(context, amount.value, amount.key),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Icon(Icons.chevron_right, size: 18, color: colors.muted),
                    ],
                  ),
                ),
                onTap: () => openPage<void>(context, const WalletsPage()),
              ),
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
            ])
              LedgerRow(
                title: label,
                leadingGap: 16,
                leading: Icon(icon, color: colors.muted),
                onTap: () => openPage<void>(context, page),
              ),
          ],
        ),
        const SizedBox(height: 8),
        LedgerSection(
          children: [
            LedgerRow(
              title: copy.settings,
              leadingGap: 16,
              leading: Icon(Icons.tune, color: colors.muted),
              onTap: () => openPage<void>(context, const SettingsPage()),
            ),
          ],
        ),
        if (session != null && session.engine != null) ...[
          const SizedBox(height: 8),
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.signOut,
                leadingGap: 16,
                showChevron: false,
                leading: Icon(Icons.logout, color: colors.muted),
                onTap: session.busy
                    ? null
                    : () => _confirmSignOut(context, session),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    SessionController session,
  ) => session.signOut(
    confirm: (pending) async {
      if (!context.mounted) return false;
      final copy = context.copy;
      final wallets = pending.walletNames
          .map((name) => name ?? copy.hiddenWallet)
          .toSet();
      final message = [
        copy.signOutWipe,
        if (pending.count > 0) copy.signOutUnsynced(pending.count),
        if (wallets.isNotEmpty)
          '${copy.affectedWallets}\n${wallets.join(', ')}',
      ].join('\n\n');
      return confirmLedger(
        context,
        copy.signOut,
        message,
        action: copy.signOut,
      );
    },
  );
}
