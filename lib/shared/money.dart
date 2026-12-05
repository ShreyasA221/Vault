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

  /// Rupees entered in a form, as whole paise. Null when unusable.
  static int? parseToPaise(String value) {
    final amount = double.tryParse(value.trim());

    if (amount == null || amount <= 0) return null;

    return (amount * 100).round();
  }

  /// Paise back into the plain rupee string a form field shows.
  static String toRupeeInput(int paise) => (paise / 100).toStringAsFixed(2);
}
