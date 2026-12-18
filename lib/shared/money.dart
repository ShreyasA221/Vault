import 'package:intl/intl.dart';

/// Formats the integer paise used throughout Vault.
///
/// Amounts are stored as whole paise and only ever become rupees here, so
/// rounding happens in one place.
class Money {
  Money._();

  static final NumberFormat _full = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _compact = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  /// e.g. `₹1,07,250.00`.
  static String format(int paise) => _full.format(paise / 100);

  /// e.g. `₹1,07,250`, for dense list columns.
  static String formatWhole(int paise) => _compact.format(paise / 100);

  /// Rupees entered in a form, as whole paise. Null when unusable or not
  /// more than zero.
  ///
  /// Accepts what people actually type: `100000`, `1,00,000`, `₹ 50,000.50`,
  /// and the shorthands `50k`, `1.5L`, `2 lakh`, `1cr`.
  static int? parseToPaise(String value) {
    final paise = parseAmount(value);

    return paise == null || paise <= 0 ? null : paise;
  }

  /// Like [parseToPaise], but zero is allowed: an account balance can be
  /// empty. Negative amounts are still refused.
  static int? parseAmount(String value) {
    var text = value.trim().toLowerCase().replaceAll(RegExp(r'[₹,\s]'), '');

    if (text.startsWith('rs.')) text = text.substring(3);
    if (text.startsWith('rs')) text = text.substring(2);

    if (text.isEmpty) return null;

    final match = RegExp(
      r'^(\d+(?:\.\d+)?|\.\d+)(k|l|lac|lakh|lakhs|cr|crore|crores)?$',
    ).firstMatch(text);

    if (match == null) return null;

    final number = double.tryParse(match.group(1)!);

    if (number == null) return null;

    final multiplier = switch (match.group(2)) {
      'k' => 1000,
      'l' || 'lac' || 'lakh' || 'lakhs' => 100000,
      'cr' || 'crore' || 'crores' => 10000000,
      _ => 1,
    };

    return (number * multiplier * 100).round();
  }

  /// An interest rate as typed, `7.1` or `7.1%`. Null when unusable or
  /// outside 0 to 100.
  static double? parseRate(String value) {
    final rate = double.tryParse(value.trim().replaceAll('%', '').trim());

    if (rate == null || rate < 0 || rate > 100) return null;

    return rate;
  }

  /// Paise back into the plain rupee string a form field shows.
  static String toRupeeInput(int paise) => (paise / 100).toStringAsFixed(2);
}
