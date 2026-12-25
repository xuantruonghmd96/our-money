import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/client.g.dart';
import '../auth/session_controller.dart';
import '../data/currency_minor_units.g.dart';
import '../data/database.dart';
import '../data/sync_engine.dart';
import '../data/sync_store.dart';
import '../l10n/app_localizations.dart';

/// The session supplies an account database and its authenticated API client.
final syncSessionProvider =
    Provider<({MoneyDatabase database, OurMoneyApi api, int appVersion})?>(
      (ref) => null,
    );

final syncEngineProvider = Provider<SyncEngine?>((ref) {
  final account = ref.watch(
    sessionControllerProvider.select((controller) => controller?.engine),
  );
  if (account != null) return account;
  final session = ref.watch(syncSessionProvider);
  return session == null
      ? null
      : SyncEngine(
          store: SyncStore(session.database),
          api: session.api,
          appVersion: session.appVersion,
        );
});

final _rejectionProvider = StreamProvider<SyncRejection?>((ref) {
  final engine = ref.watch(syncEngineProvider);
  return engine?.store.watchRejection() ?? Stream.value(null);
});

Future<void> runSync(
  BuildContext context,
  SyncEngine engine, {
  bool full = false,
  bool automatic = false,
}) async {
  final failure = await engine.sync(full: full);
  if (!context.mounted) return;
  if (automatic && failure != SyncFailure.updateRequired) return;

  final copy = AppLocalizations.of(context)!;
  final message = switch (failure) {
    SyncFailure.offline => copy.syncOffline,
    SyncFailure.busy => copy.syncBusy,
    SyncFailure.updateRequired => copy.syncUpdateRequired,
    SyncFailure.signInRequired => copy.syncSignInRequired,
    SyncFailure.failed => copy.syncFailed,
    null => full ? copy.fullResyncComplete : null,
  };
  if (message != null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class SyncRejectionNotice extends ConsumerWidget {
  const SyncRejectionNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(syncEngineProvider);
    final rejection = ref.watch(_rejectionProvider).asData?.value;
    if (engine == null || rejection == null) return const SizedBox.shrink();

    final copy = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateTime.tryParse(rejection.localDate ?? '');
    final reason = _reason(copy, rejection.reason);
    final details = [
      if (rejection.amountMinor case final amount?)
        rejection.currency == null
            ? copy.syncRejectedAmountMinor(_formatAmount(amount, null, locale))
            : copy.syncRejectedAmount(
                _formatAmount(amount, rejection.currency, locale),
              ),
      if (date != null)
        copy.syncRejectedDate(DateFormat.yMMMd(locale).format(date)),
      if (rejection.wallet case final wallet?) copy.syncRejectedWallet(wallet),
      copy.syncRejectedReason(reason),
    ];
    final theme = Theme.of(context);
    return MaterialBanner(
      backgroundColor: theme.colorScheme.surface,
      dividerColor: theme.dividerColor,
      forceActionsBelow: true,
      content: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(copy.syncRejectedTitle, style: theme.textTheme.titleMedium),
            for (final detail in details) Text(detail),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => engine.store.dismissRejection(rejection.id),
          child: Text(copy.syncDismiss),
        ),
      ],
    );
  }
}

String _reason(AppLocalizations copy, String? code) {
  final reason = SyncResultReason.values
      .where((value) => value.wireValue == code)
      .firstOrNull;
  return switch (reason) {
    SyncResultReason.categoryInUse => copy.syncReasonCategoryInUse,
    SyncResultReason.categoryLocked => copy.syncReasonCategoryLocked,
    SyncResultReason.categoryUnavailable => copy.syncReasonCategoryUnavailable,
    SyncResultReason.dependencyRejected => copy.syncReasonDependencyRejected,
    SyncResultReason.duplicateRecord => copy.syncReasonDuplicate,
    SyncResultReason.iconUnavailable => copy.syncReasonIcon,
    SyncResultReason.immutableAssignment ||
    SyncResultReason.invalidAssignment ||
    SyncResultReason.invalidWalletScope => copy.syncReasonAssignment,
    SyncResultReason.immutableAvatar => copy.syncReasonAvatar,
    SyncResultReason.immutableCategoryReference ||
    SyncResultReason.invalidCategoryParent => copy.syncReasonCategoryParent,
    SyncResultReason.immutableCategoryType => copy.syncReasonCategoryType,
    SyncResultReason.immutableWalletFields => copy.syncReasonWalletFields,
    SyncResultReason.invalidAutomaticEntry => copy.syncReasonAutomaticEntry,
    SyncResultReason.invalidCategory => copy.syncReasonCategory,
    SyncResultReason.invalidDependency ||
    SyncResultReason.referenceUnavailable => copy.syncReasonReference,
    SyncResultReason.invalidEvent => copy.syncReasonEvent,
    SyncResultReason.invalidParticipant => copy.syncReasonParticipant,
    SyncResultReason.invalidPreferences => copy.syncReasonPreferences,
    SyncResultReason.invalidRecord || null => copy.syncReasonRecord,
    SyncResultReason.invalidTransaction => copy.syncReasonTransaction,
    SyncResultReason.invalidTransfer => copy.syncReasonTransfer,
    SyncResultReason.invalidWallet => copy.syncReasonWallet,
    SyncResultReason.recordConflict => copy.syncReasonConflict,
  };
}

/// Group the integer digits without converting a minor-unit amount to a double.
String _formatAmount(int minor, String? currency, String locale) {
  final format = NumberFormat.decimalPattern(locale);
  final minorDigits = currency == null ? 0 : currencyDigits(currency);
  final raw = minor
      .toString()
      .replaceFirst('-', '')
      .padLeft(minorDigits + 1, '0');
  final split = raw.length - minorDigits;
  final whole = raw
      .substring(0, split)
      .replaceAllMapped(
        RegExp(r'\d(?=(\d{3})+$)'),
        (digit) => '${digit[0]}${format.symbols.GROUP_SEP}',
      );
  final sign = minor < 0 ? format.symbols.MINUS_SIGN : '';
  final fraction = minorDigits == 0
      ? ''
      : '${format.symbols.DECIMAL_SEP}${raw.substring(split)}';
  final unit = currency == null ? '' : ' $currency';
  return '$sign$whole$fraction$unit';
}
