import 'dart:io';

const colorTokens = {
  'surface': 'surface',
  'band': 'band',
  'text': 'text',
  'muted': 'muted',
  'divider': 'divider',
  'dividerStrong': 'divider-strong',
  'accent': 'accent',
  'onAccent': 'on-accent',
  'selected': 'selected',
  'onSelected': 'on-selected',
  'inflow': 'inflow',
  'outflow': 'outflow',
  'warning': 'warning',
  'nav': 'nav',
  'navAddShadow': 'nav-add-shadow',
};

const dimensions = {
  'navHeight': 'nav-height',
  'navAddSize': 'nav-add-size',
  'navAddRaise': 'nav-add-raise',
};

void main() {
  final css = File('../design/tokens.css').readAsStringSync();
  Map<String, String> readTheme(String theme) {
    final selector = '[data-theme="$theme"]';
    final tokens = {
      for (final block in RegExp(r'([^{}]+)\{([^}]+)\}').allMatches(css))
        if (block[1]!.contains(selector))
          for (final token in RegExp(
            r'--([\w-]+):\s*([^;]+)',
          ).allMatches(block[2]!))
            token[1]!: token[2]!.trim(),
    };
    if (tokens.isEmpty) throw FormatException('Missing theme $theme');
    return tokens;
  }

  final light = readTheme('light');
  final dark = readTheme('dark');
  final out = StringBuffer('''
// Generated from design/tokens.css by tool/generate_tokens.dart.

import 'package:material_ui/material_ui.dart';

class MoneyTokens extends ThemeExtension<MoneyTokens> {
  const MoneyTokens({
''');
  for (final name in colorTokens.keys) {
    out.writeln('    required this.$name,');
  }
  out.writeln('  });\n');
  for (final name in colorTokens.keys) {
    out.writeln('  final Color $name;');
  }
  out.writeln('\n  @override\n  MoneyTokens copyWith({');
  for (final name in colorTokens.keys) {
    out.writeln('    Color? $name,');
  }
  out.writeln('  }) => MoneyTokens(');
  for (final name in colorTokens.keys) {
    out.writeln('    $name: $name ?? this.$name,');
  }
  out.writeln('''
  );

  @override
  MoneyTokens lerp(MoneyTokens? other, double t) {
    if (other == null) return this;
    return MoneyTokens(
''');
  for (final name in colorTokens.keys) {
    out.writeln('      $name: Color.lerp($name, other.$name, t)!,');
  }
  out.writeln('    );\n  }\n}\n');
  for (final (name, tokens) in [('light', light), ('dark', dark)]) {
    out.writeln('const ${name}Tokens = MoneyTokens(');
    for (final entry in colorTokens.entries) {
      final argb = color(tokens[entry.value]!, tokens);
      out.writeln('  ${entry.key}: Color(0x$argb),');
    }
    out.writeln(');\n');
  }
  for (final entry in dimensions.entries) {
    final px = RegExp(r'^(\d+)px$').firstMatch(light[entry.value]!)![1];
    out.writeln('const double ${entry.key} = $px;');
  }
  final palette = {
    for (final entry in RegExp(
      r'--((?:cat|participant|logo)-[\w-]+):\s*([^;}]+)',
    ).allMatches(css))
      entry[1]!: entry[2]!.trim(),
  };
  out.writeln('\nconst iconPalette = <String, Color>{');
  for (final entry in palette.entries) {
    out.writeln("  '${entry.key}': Color(0x${color(entry.value, palette)}),");
  }
  out.writeln('};');
  File('lib/app/design_tokens.g.dart').writeAsStringSync(out.toString());
}

String color(String value, Map<String, String> tokens) {
  String hex(int number) =>
      number.toRadixString(16).padLeft(2, '0').toUpperCase();
  if (RegExp(r'^#[\dA-Fa-f]{6}$').hasMatch(value)) {
    return 'FF${value.substring(1).toUpperCase()}';
  }
  final rgb = RegExp(r'^rgba\((\d+),(\d+),(\d+),([.\d]+)\)$').firstMatch(value);
  if (rgb != null) {
    return [
      hex((double.parse(rgb[4]!) * 255).round()),
      for (final index in [1, 2, 3]) hex(int.parse(rgb[index]!)),
    ].join();
  }
  final alias = RegExp(r'^var\(--([\w-]+)\)$').firstMatch(value);
  if (alias != null) return color(tokens[alias[1]]!, tokens);
  final mix = RegExp(
    r'^color-mix\(in srgb,var\(--([\w-]+)\) (\d+)%,transparent\)$',
  ).firstMatch(value);
  if (mix != null) {
    final alpha = hex((int.parse(mix[2]!) * 255 / 100).round());
    return alpha + color(tokens[mix[1]]!, tokens).substring(2);
  }
  throw FormatException('Unsupported color token', value);
}
