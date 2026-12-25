import 'currency_minor_units.g.dart';
import 'database.dart';

String? transferRate(
  WalletRow source,
  int sent,
  WalletRow target,
  int received,
) {
  final numerator =
      BigInt.from(received) *
      BigInt.from(10).pow(currencyDigits(source.currency) + 16);
  final denominator =
      BigInt.from(sent) * BigInt.from(10).pow(currencyDigits(target.currency));
  final scaled =
      (numerator * BigInt.two + denominator) ~/ (denominator * BigInt.two);
  if (scaled <= BigInt.zero || scaled >= BigInt.from(10).pow(28)) return null;
  final digits = scaled.toString().padLeft(17, '0');
  return '${digits.substring(0, digits.length - 16)}.${digits.substring(digits.length - 16)}';
}
