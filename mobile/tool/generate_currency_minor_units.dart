import 'dart:convert';
import 'dart:io';

void main() {
  final shared = jsonDecode(
    File('../shared/currency-minor-units.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final output = StringBuffer(
    '// Generated from shared/currency-minor-units.json.\n'
    'const currencyMinorUnits = <String, int>{\n',
  );
  for (final field in shared.entries) {
    output.writeln("  '${field.key}': ${field.value},");
  }
  output.writeln('};');
  output.writeln(
    '\nint currencyDigits(String currency) =>\n'
    "    currencyMinorUnits[currency] ?? currencyMinorUnits['DEFAULT']!;",
  );
  File('lib/data/currency_minor_units.g.dart')
      .writeAsStringSync(output.toString());
}
