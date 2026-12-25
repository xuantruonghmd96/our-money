import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'categories_page.dart';
import 'design_tokens.g.dart';
import 'settings_page.dart';
import 'sync_controls.dart';

enum _Tab { transactions, debt, account }

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  _Tab _tab = _Tab.transactions;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _syncOnOpen);
    ref.listenManual(syncEngineProvider, (_, engine) {
      if (engine != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ref.read(syncEngineProvider) == engine) _syncOnOpen();
        });
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _syncOnOpen() {
    if (ref.read(syncEngineProvider) case final engine?) {
      unawaited(runSync(context, engine, automatic: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = AppLocalizations.of(context)!;
    final engine = ref.watch(syncEngineProvider);
    final title = switch (_tab) {
      _Tab.transactions => copy.transactions,
      _Tab.debt => copy.debt,
      _Tab.account => copy.account,
    };
    final content = switch (_tab) {
      _Tab.account => ListView(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const Icon(Icons.category_outlined),
              title: Text(copy.categories),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const CategoriesPage()),
              ),
            ),
          ),
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const Icon(Icons.settings_outlined),
              title: Text(copy.settings),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              ),
            ),
          ),
        ],
      ),
      _Tab.transactions when engine != null => RefreshIndicator(
        semanticsLabel: copy.syncRefresh,
        onRefresh: () => runSync(context, engine),
        child: ListView(physics: const AlwaysScrollableScrollPhysics()),
      ),
      _ => const SizedBox.expand(),
    };
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SyncRejectionNotice(),
            Expanded(
              child: Semantics(header: true, label: title, child: content),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _MainNavigation(
        tab: _tab,
        onSelect: (tab) => setState(() => _tab = tab),
      ),
    );
  }
}

class _MainNavigation extends StatelessWidget {
  const _MainNavigation({required this.tab, required this.onSelect});

  final _Tab tab;
  final ValueChanged<_Tab> onSelect;

  @override
  Widget build(BuildContext context) {
    final copy = AppLocalizations.of(context)!;
    final colors = Theme.of(context).extension<MoneyTokens>()!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.nav,
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: navHeight),
          child: Row(
            children: [
              _destination(
                copy.transactions,
                _NavGlyph.transactions,
                _Tab.transactions,
                colors,
              ),
              _destination(copy.budget, _NavGlyph.budget, null, colors),
              Transform.translate(
                offset: const Offset(0, -navAddRaise),
                child: Semantics(
                  label: copy.addTransaction,
                  button: true,
                  enabled: false,
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.accent,
                        boxShadow: [
                          BoxShadow(
                            color: colors.navAddShadow,
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: SizedBox.square(
                        dimension: navAddSize,
                        child: Center(
                          child: CustomPaint(
                            size: const Size.square(32),
                            painter: _NavIcon(_NavGlyph.add, colors.onAccent),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _destination(copy.debt, _NavGlyph.debt, _Tab.debt, colors),
              _destination(
                copy.account,
                _NavGlyph.account,
                _Tab.account,
                colors,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _destination(
    String label,
    _NavGlyph glyph,
    _Tab? destination,
    MoneyTokens tokens,
  ) {
    final selected = tab == destination;
    final color = selected ? tokens.accent : tokens.muted;
    final tap = destination == null ? null : () => onSelect(destination);
    return Expanded(
      flex: destination == _Tab.transactions || destination == _Tab.account
          ? 6
          : 5,
      child: Semantics(
        label: label,
        selected: selected,
        button: true,
        enabled: destination != null,
        onTap: tap,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: tap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CustomPaint(
                    size: const Size.square(22),
                    painter: _NavIcon(glyph, color),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _NavGlyph { transactions, budget, add, debt, account }

/// Uses the 24-unit glyphs from the main tab mockups.
class _NavIcon extends CustomPainter {
  const _NavIcon(this.glyph, this.color);

  final _NavGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final path = switch (glyph) {
      _NavGlyph.transactions =>
        Path()
          ..moveTo(4, 6)
          ..lineTo(20, 6)
          ..moveTo(4, 12)
          ..lineTo(20, 12)
          ..moveTo(4, 18)
          ..lineTo(14, 18),
      _NavGlyph.budget =>
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9))
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 4.5)),
      _NavGlyph.add =>
        Path()
          ..moveTo(12, 5)
          ..lineTo(12, 19)
          ..moveTo(5, 12)
          ..lineTo(19, 12),
      _NavGlyph.debt =>
        Path()
          ..moveTo(17, 7)
          ..lineTo(7, 7)
          ..moveTo(10, 4)
          ..lineTo(7, 7)
          ..lineTo(10, 10)
          ..moveTo(7, 17)
          ..lineTo(17, 17)
          ..moveTo(14, 14)
          ..lineTo(17, 17)
          ..lineTo(14, 20),
      _NavGlyph.account =>
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 4))
          ..moveTo(4, 21)
          ..cubicTo(4, 17, 8, 15, 12, 15)
          ..cubicTo(16, 15, 20, 17, 20, 21),
    };
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NavIcon oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
