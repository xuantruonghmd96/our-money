import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/currency_minor_units.g.dart';
import '../data/ledger_service.dart';
import '../data/sync_store.dart';
import '../l10n/app_localizations.dart';
import 'category_names.dart';
import 'design_tokens.g.dart';
import 'sync_controls.dart';

final ledgerProvider = StreamProvider.autoDispose<LedgerSnapshot?>(
  (ref) =>
      ref.watch(syncEngineProvider)?.store.watchLedger() ?? Stream.value(null),
);

final ledgerServiceProvider = Provider<LedgerService?>((ref) {
  final engine = ref.watch(syncEngineProvider);
  return engine == null
      ? null
      : LedgerService(engine.store, engine.scheduleSyncAfterEdit);
});

extension LedgerContext on BuildContext {
  AppLocalizations get copy => AppLocalizations.of(this)!;
  MoneyTokens get tokens => Theme.of(this).extension<MoneyTokens>()!;
  String get languageTag => Localizations.localeOf(this).toLanguageTag();
}

Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

String money(
  BuildContext context,
  BigInt amount,
  String currency, {
  bool signed = false,
  bool unit = true,
  bool grouped = true,
}) {
  final format = NumberFormat.decimalPattern(context.languageTag);
  final places = currencyDigits(currency);
  final digits = amount.abs().toString().padLeft(places + 1, '0');
  final end = digits.length - places;
  var whole = digits.substring(0, end);
  if (grouped) {
    whole = whole.replaceAllMapped(
      RegExp(r'\d(?=(\d{3})+$)'),
      (match) => '${match[0]}${format.symbols.GROUP_SEP}',
    );
  }
  final fraction = places == 0
      ? ''
      : '${format.symbols.DECIMAL_SEP}${digits.substring(end)}';
  final sign = amount.isNegative
      ? '−'
      : signed && amount != BigInt.zero
      ? '+'
      : '';
  final symbol = currency == 'VND' ? '₫' : currency;
  return '$sign$whole$fraction${unit ? ' $symbol' : ''}';
}

int? parseMoney(
  BuildContext context,
  String text,
  String currency, {
  bool signed = false,
}) {
  final symbols = NumberFormat.decimalPattern(context.languageTag).symbols;
  final places = currencyDigits(currency);
  final decimal = RegExp.escape(symbols.DECIMAL_SEP);
  final group = RegExp.escape(symbols.GROUP_SEP);
  final sign = signed ? '-?' : '';
  final pattern = RegExp(
    '^$sign(?:[0-9]+|[0-9]{1,3}(?:$group[0-9]{3})+)(?:$decimal[0-9]+)?\$',
  );
  final normalized = text.trim().replaceFirst('−', '-');
  if (!pattern.hasMatch(normalized)) return null;
  final parts = normalized
      .replaceAll(symbols.GROUP_SEP, '')
      .split(symbols.DECIMAL_SEP);
  final fraction = parts.length == 2 ? parts.last : '';
  if (fraction.length > places || !RegExp(r'^[0-9]*$').hasMatch(fraction)) {
    return null;
  }
  final negative = parts.first.startsWith('-');
  final whole = BigInt.parse(parts.first).abs() * BigInt.from(10).pow(places);
  final total =
      whole + (BigInt.tryParse(fraction.padRight(places, '0')) ?? BigInt.zero);
  final minor = negative ? -total : total;
  return minor.isValidInt ? minor.toInt() : null;
}

Future<T?> chooseItem<T>(
  BuildContext context,
  String title,
  Iterable<({T value, String label})> choices,
) => showModalBottomSheet<T>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (sheet) => FractionallySizedBox(
    heightFactor: .65,
    child: Column(
      children: [
        ListTile(
          title: Text(title, style: Theme.of(sheet).textTheme.titleLarge),
        ),
        Expanded(
          child: ListView(
            children: [
              for (final choice in choices)
                LedgerRow(
                  title: choice.label,
                  onTap: () => Navigator.pop(sheet, choice.value),
                ),
            ],
          ),
        ),
      ],
    ),
  ),
);

Future<bool> confirmLedger(
  BuildContext context,
  String title,
  String message, {
  String? action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(dialog.copy.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action ?? dialog.copy.delete),
          ),
        ],
      ),
    ) ??
    false;

String recordImpact(
  BuildContext context,
  LedgerSnapshot data,
  Iterable<String> ids,
  int count,
) {
  final labels = ids
      .toSet()
      .map(
        (id) => data.wallets[id]?.isDeleted == false
            ? data.wallets[id]!.name
            : context.copy.hiddenWallet,
      )
      .toSet()
      .join(', ');
  return '${context.copy.entryCount(count)}${labels.isEmpty ? '' : '\n${context.copy.affectedWallets}\n$labels'}';
}

Future<bool> performEdit(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } on Exception catch (error) {
    if (!context.mounted) return false;
    final copy = context.copy;
    final message = switch (error) {
      LedgerException(problem: LedgerProblem.invalid) => copy.invalidFields,
      LedgerException(problem: LedgerProblem.unavailable) =>
        copy.unavailableEntry,
      LedgerException(problem: LedgerProblem.categoryInUse) =>
        copy.syncReasonCategoryInUse,
      LedgerException(problem: LedgerProblem.pairChanged) => copy.pairChanged,
      LedgerException(problem: LedgerProblem.noDifference) => copy.noDifference,
      _ => copy.syncFailed,
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    return false;
  }
}

void showInvalid(BuildContext context) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.copy.invalidFields)));

class LedgerSection extends StatelessWidget {
  const LedgerSection({
    super.key,
    required this.children,
    this.dividerInset = 20,
  });

  final List<Widget> children;
  final double dividerInset;

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.surface,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0)
            Divider(
              height: 1,
              thickness: 1,
              indent: dividerInset,
              endIndent: dividerInset,
            ),
          children[index],
        ],
      ],
    ),
  );
}

class LedgerRow extends StatelessWidget {
  const LedgerRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.focusNode,
    this.highlight = false,
    this.height = 56,
    this.leadingGap = 12,
    this.titleWeight = FontWeight.w500,
    this.showChevron = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final bool highlight;
  final double height;
  final double leadingGap;
  final FontWeight titleWeight;
  final bool showChevron;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    focusNode: focusNode,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Row(
          children: [
            if (leading != null) ...[leading!, SizedBox(width: leadingGap)],
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: titleWeight,
                        color: highlight
                            ? context.tokens.accent
                            : context.tokens.text,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.tokens.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            if (showChevron && onTap != null && trailing == null)
              const Icon(Icons.chevron_right, size: 18),
          ],
        ),
      ),
    ),
  );
}

class LedgerForm extends StatelessWidget {
  const LedgerForm({
    super.key,
    required this.title,
    required this.sections,
    required this.save,
    this.busy = false,
  });

  final String title;
  final List<Widget> sections;
  final VoidCallback? save;
  final bool busy;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(leading: const CloseButton(), title: Text(title)),
    body: SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          for (final section in sections) ...[
            section,
            const SizedBox(height: 8),
          ],
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: busy ? null : save,
          child: Text(busy ? context.copy.saving : context.copy.save),
        ),
      ),
    ),
  );
}

class LedgerField extends StatelessWidget {
  const LedgerField({
    super.key,
    required this.controller,
    required this.label,
    this.icon,
    this.currency,
    this.signed = false,
    this.large = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final IconData? icon;
  final String? currency;
  final bool signed;
  final bool large;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: currency == null
          ? TextInputType.text
          : TextInputType.numberWithOptions(
              decimal: currencyDigits(currency!) > 0,
              signed: signed,
            ),
      maxLines: 1,
      style: TextStyle(
        fontSize: large ? 30 : 16,
        fontWeight: large ? FontWeight.w600 : FontWeight.w400,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        border: InputBorder.none,
        labelText: label,
        icon: icon == null ? null : Icon(icon, color: context.tokens.muted),
        prefixText: currency == null ? null : '$currency  ',
        prefixStyle: TextStyle(fontSize: 13, color: context.tokens.muted),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
      ),
    ),
  );
}

class LedgerSwitch extends StatelessWidget {
  const LedgerSwitch({
    super.key,
    required this.text,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });
  final String text;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    title: Text(text),
    subtitle: subtitle == null
        ? null
        : Text(
            subtitle!,
            style: TextStyle(fontSize: 13, color: context.tokens.muted),
          ),
    value: value,
    onChanged: onChanged,
  );
}

class LedgerCheckbox extends StatelessWidget {
  const LedgerCheckbox({
    super.key,
    required this.text,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });
  final String text;
  final bool value;
  final ValueChanged<bool?>? onChanged;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(text),
    subtitle: subtitle == null
        ? null
        : Text(
            subtitle!,
            style: TextStyle(fontSize: 13, color: context.tokens.muted),
          ),
    value: value,
    onChanged: onChanged,
  );
}

class LedgerTabs<T> extends StatelessWidget {
  const LedgerTabs({
    super.key,
    required this.items,
    required this.value,
    required this.select,
  });
  final Map<T, String> items;
  final T value;
  final ValueChanged<T> select;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Material(
      color: context.tokens.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: context.tokens.dividerStrong),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          for (final entry in items.entries)
            Expanded(
              child: Semantics(
                selected: entry.key == value,
                child: InkWell(
                  onTap: () => select(entry.key),
                  child: ColoredBox(
                    color: entry.key == value
                        ? Color.alphaBlend(
                            context.tokens.accent.withValues(alpha: .10),
                            context.tokens.surface,
                          )
                        : context.tokens.surface,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Center(
                        child: Text(
                          entry.value,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: entry.key == value
                                ? context.tokens.accent
                                : context.tokens.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class HeaderAdd extends StatelessWidget {
  const HeaderAdd({super.key, required this.tooltip, required this.action});
  final String tooltip;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 16),
    child: IconButton(
      tooltip: tooltip,
      onPressed: action,
      style: IconButton.styleFrom(
        backgroundColor: context.tokens.accent,
        foregroundColor: context.tokens.onAccent,
      ),
      icon: const Icon(Icons.add),
    ),
  );
}

class IconAsset {
  IconAsset(Map<String, Object?> data)
    : key = data['key']! as String,
      pack = data['pack']! as String,
      label = data['label']! as String,
      labelVi = data['labelVi'] as String?,
      file = data['file']! as String,
      color = data['color'] as String?;
  final String key;
  final String pack;
  final String label;
  final String? labelVi;
  final String file;
  final String? color;

  bool get availableOffline =>
      const {'basic', 'system', 'banks', 'ewallets'}.contains(pack);
}

const _iconPackage = 'our_money_icons';
final iconAssetsProvider = FutureProvider<Map<String, IconAsset>>((ref) async {
  final raw = jsonDecode(
    await rootBundle.loadString('packages/$_iconPackage/catalog.json'),
  ) as List;
  return {
    for (final item in raw.map(
      (entry) => IconAsset(entry as Map<String, Object?>),
    ))
      item.key: item,
  };
});

final _avatarAtlasProvider =
    FutureProvider<({ui.Image image, Map<String, Rect> regions})>((ref) async {
      const prefix = 'packages/$_iconPackage/flutter/avatars';
      final manifest = jsonDecode(
        await rootBundle.loadString('$prefix.json'),
      ) as Map<String, Object?>;
      final edge = (manifest['cell']! as int).toDouble();
      final coordinates = manifest['coordinates']! as Map<String, Object?>;
      final bytes = await rootBundle.load('$prefix.png');
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      if (ref.mounted) ref.onDispose(image.dispose);
      return (
        image: image,
        regions: {
          for (final coordinate in coordinates.entries)
            coordinate.key: Rect.fromLTWH(
              ((coordinate.value! as List)[0] as int).toDouble(),
              ((coordinate.value! as List)[1] as int).toDouble(),
              edge,
              edge,
            ),
        },
      );
    });

class _AtlasAvatar extends CustomPainter {
  const _AtlasAvatar(this.image, this.region);
  final ui.Image image;
  final Rect region;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      region,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_AtlasAvatar oldDelegate) =>
      oldDelegate.region != region || oldDelegate.image != image;
}

class LedgerAvatar extends ConsumerWidget {
  const LedgerAvatar({
    super.key,
    this.asset,
    this.fallback = Icons.label_outline,
    this.size = 40,
    this.initial,
    this.identity,
  });

  final String? asset;
  final IconData fallback;
  final double size;
  final String? initial;
  final String? identity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = asset == null
        ? null
        : ref.watch(iconAssetsProvider).asData?.value[asset];
    final file = item?.file;
    final brand = item?.color == null && item != null;
    final stroke = iconPalette['cat-${item?.color}'] ?? context.tokens.accent;
    final initials = iconPalette.entries
        .where(
          (entry) =>
              entry.key.startsWith('participant-') &&
              entry.key != 'participant-logo-background',
        )
        .toList();
    final initialBackground = identity == null
        ? iconPalette['participant-teal']!
        : initials[identity!.codeUnits.fold(
                    0,
                    (hash, digit) => (hash * 31 + digit) % 2147483647,
                  ) %
                  initials.length]
              .value;
    final background = brand
        ? iconPalette['logo-surface']!
        : initial != null
        ? initialBackground
        : Color.alphaBlend(
            stroke.withValues(alpha: .14),
            context.tokens.surface,
          );
    final atlasState = file?.endsWith('.svg') == true
        ? ref.watch(_avatarAtlasProvider)
        : null;
    final atlas = atlasState?.asData?.value;
    final region = atlas?.regions[file];
    final content = switch (file) {
      String() when region != null => CustomPaint(
        size: Size.square(size),
        painter: _AtlasAvatar(atlas!.image, region),
      ),
      String() when atlasState?.isLoading == true => Icon(
        fallback,
        color: stroke,
        size: size * .53,
      ),
      String() when file.endsWith('.svg') => SvgPicture.asset(
        'assets/$file',
        package: _iconPackage,
        width: size,
        height: size,
        colorFilter: file.startsWith('avatar-') || item!.pack != 'basic'
            ? null
            : ColorFilter.mode(stroke, BlendMode.srcIn),
      ),
      String() => Image.asset(
        'assets/$file',
        package: _iconPackage,
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
      null when initial?.isNotEmpty == true => Text(
        initial!.characters.first.toUpperCase(),
        style: TextStyle(
          color: iconPalette['logo-surface'],
          fontSize: size * .40,
          fontWeight: FontWeight.w600,
        ),
      ),
      _ => Icon(fallback, color: stroke, size: size * .53),
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: ColoredBox(
            color: background,
            child: Center(
              child:
                  file != null &&
                      (brand || item!.pack == 'basic' && region == null)
                  ? Padding(padding: EdgeInsets.all(size * .19), child: content)
                  : content,
            ),
          ),
        ),
      ),
    );
  }
}

Future<String?> chooseIcon(BuildContext context, WidgetRef ref) async {
  final catalog = await ref.read(iconAssetsProvider.future);
  final assets = catalog.values.where((item) => item.availableOffline);
  if (!context.mounted) return null;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => FractionallySizedBox(
      heightFactor: .75,
      child: ListView(
        children: [
          ListTile(
            title: Text(
              sheet.copy.chooseIcon,
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
          ),
          for (final (label, items) in [
            (
              sheet.copy.basicIcons,
              assets.where((item) => item.pack == 'basic'),
            ),
            (
              sheet.copy.illustrations,
              assets.where((item) => item.pack == 'system'),
            ),
            (sheet.copy.brands, assets.where((item) => item.color == null)),
          ]) ...[
            ListTile(title: Text(label)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                children: [
                  for (final item in items)
                    IconButton(
                      tooltip: item.pack == 'system'
                          ? systemCategoryName(sheet.copy, item.key)
                          : Localizations.localeOf(sheet).languageCode == 'vi'
                          ? item.labelVi ?? item.label
                          : item.label,
                      onPressed: () => Navigator.pop(sheet, item.key),
                      icon: LedgerAvatar(asset: item.key),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

const commonCurrencies = [
  'VND',
  'USD',
  'EUR',
  'JPY',
  'KRW',
  'SGD',
  'THB',
  'CNY',
  'AUD',
  'CAD',
  'CHF',
  'GBP',
  'HKD',
  'IDR',
  'INR',
  'MYR',
  'NZD',
  'PHP',
  'TWD',
];
