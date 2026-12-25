// Generated from design/tokens.css by tool/generate_tokens.dart.

import 'package:material_ui/material_ui.dart';

class MoneyTokens extends ThemeExtension<MoneyTokens> {
  const MoneyTokens({
    required this.surface,
    required this.band,
    required this.text,
    required this.muted,
    required this.divider,
    required this.dividerStrong,
    required this.accent,
    required this.onAccent,
    required this.selected,
    required this.onSelected,
    required this.inflow,
    required this.outflow,
    required this.warning,
    required this.nav,
    required this.navAddShadow,
  });

  final Color surface;
  final Color band;
  final Color text;
  final Color muted;
  final Color divider;
  final Color dividerStrong;
  final Color accent;
  final Color onAccent;
  final Color selected;
  final Color onSelected;
  final Color inflow;
  final Color outflow;
  final Color warning;
  final Color nav;
  final Color navAddShadow;

  @override
  MoneyTokens copyWith({
    Color? surface,
    Color? band,
    Color? text,
    Color? muted,
    Color? divider,
    Color? dividerStrong,
    Color? accent,
    Color? onAccent,
    Color? selected,
    Color? onSelected,
    Color? inflow,
    Color? outflow,
    Color? warning,
    Color? nav,
    Color? navAddShadow,
  }) => MoneyTokens(
    surface: surface ?? this.surface,
    band: band ?? this.band,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    divider: divider ?? this.divider,
    dividerStrong: dividerStrong ?? this.dividerStrong,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    selected: selected ?? this.selected,
    onSelected: onSelected ?? this.onSelected,
    inflow: inflow ?? this.inflow,
    outflow: outflow ?? this.outflow,
    warning: warning ?? this.warning,
    nav: nav ?? this.nav,
    navAddShadow: navAddShadow ?? this.navAddShadow,
  );

  @override
  MoneyTokens lerp(MoneyTokens? other, double t) {
    if (other == null) return this;
    return MoneyTokens(
      surface: Color.lerp(surface, other.surface, t)!,
      band: Color.lerp(band, other.band, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      dividerStrong: Color.lerp(dividerStrong, other.dividerStrong, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      selected: Color.lerp(selected, other.selected, t)!,
      onSelected: Color.lerp(onSelected, other.onSelected, t)!,
      inflow: Color.lerp(inflow, other.inflow, t)!,
      outflow: Color.lerp(outflow, other.outflow, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      nav: Color.lerp(nav, other.nav, t)!,
      navAddShadow: Color.lerp(navAddShadow, other.navAddShadow, t)!,
    );
  }
}

const lightTokens = MoneyTokens(
  surface: Color(0xFFFFFFFF),
  band: Color(0xFFF3F3F1),
  text: Color(0xFF15171A),
  muted: Color(0xFF6B6F76),
  divider: Color(0xFFF2F1ED),
  dividerStrong: Color(0xFFE6E5E0),
  accent: Color(0xFF12804A),
  onAccent: Color(0xFFFFFFFF),
  selected: Color(0xFFE6F2EB),
  onSelected: Color(0xFF117B47),
  inflow: Color(0xFF1E6FD9),
  outflow: Color(0xFFC93B3B),
  warning: Color(0xFFC2680A),
  nav: Color(0xFFFFFFFF),
  navAddShadow: Color(0x4D12804A),
);

const darkTokens = MoneyTokens(
  surface: Color(0xFF1B1D21),
  band: Color(0xFF101113),
  text: Color(0xFFF2F3F5),
  muted: Color(0xFFA3A7AE),
  divider: Color(0xFF2A2D32),
  dividerStrong: Color(0xFF2F3237),
  accent: Color(0xFF4CC38A),
  onAccent: Color(0xFF0B1F15),
  selected: Color(0x294CC38A),
  onSelected: Color(0xFF4CC38A),
  inflow: Color(0xFF6AA9FF),
  outflow: Color(0xFFFF7A70),
  warning: Color(0xFFFFB347),
  nav: Color(0xFF1B1D21),
  navAddShadow: Color(0x80000000),
);

const double navHeight = 56;
const double navAddSize = 56;
const double navAddRaise = 8;

const iconPalette = <String, Color>{
  'logo-surface': Color(0xFFFFFFFF),
  'cat-orange': Color(0xFFC2680A),
  'cat-teal': Color(0xFF0F7A78),
  'cat-blue': Color(0xFF2F6FD0),
  'cat-purple': Color(0xFF6B4FC8),
  'cat-red': Color(0xFFC0392B),
  'cat-gray': Color(0xFF6B6F76),
  'participant-logo-background': Color(0xFFD4F5E9),
  'participant-blue': Color(0xFF2F6FD0),
  'participant-purple': Color(0xFF6B4FC8),
  'participant-teal': Color(0xFF0F7A78),
  'participant-red': Color(0xFFC0392B),
  'participant-orange': Color(0xFFA65310),
  'participant-crimson': Color(0xFFA61B29),
  'participant-burgundy': Color(0xFF881337),
  'participant-berry': Color(0xFF9D174D),
  'participant-rose': Color(0xFFBE185D),
  'participant-raspberry': Color(0xFFAA285E),
  'participant-magenta': Color(0xFFA21CAF),
  'participant-plum': Color(0xFF721F69),
  'participant-orchid': Color(0xFF8735A2),
  'participant-grape': Color(0xFF6D28D9),
  'participant-indigo': Color(0xFF4338CA),
  'participant-navy': Color(0xFF1E3A8A),
  'participant-royal': Color(0xFF1D4ED8),
  'participant-cobalt': Color(0xFF0759A4),
  'participant-ocean': Color(0xFF0369A1),
  'participant-cyan': Color(0xFF0E7490),
  'participant-lagoon': Color(0xFF086465),
  'participant-pine': Color(0xFF11604C),
  'participant-emerald': Color(0xFF047857),
  'participant-forest': Color(0xFF166534),
  'participant-fern': Color(0xFF267531),
  'participant-olive': Color(0xFF4D7C0F),
  'participant-ochre': Color(0xFF8A6307),
  'participant-amber': Color(0xFF925801),
  'participant-copper': Color(0xFF92400E),
  'participant-rust': Color(0xFF9A3412),
};
