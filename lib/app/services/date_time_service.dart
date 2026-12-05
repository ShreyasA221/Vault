
/// Single source of truth for every date and time operation in Vault.
///
/// Nothing outside this class should call [DateTime.now], `toIso8601String`
/// or format a date by hand. Storage helpers keep the on-disk format stable;
/// display helpers keep the UI consistent.
class DateTimeService {
  DateTimeService._();

  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  // ---------------------------------------------------------
  // CURRENT VALUES
  // ---------------------------------------------------------

  /// Current date and time.
  static DateTime now() => DateTime.now();

  /// Current date with the time component cleared.
  static DateTime today() => dateOnly(now());

  // ---------------------------------------------------------
  // STORAGE (ISO 8601)
  // ---------------------------------------------------------

  /// Timestamp for `created_at` / `updated_at` columns.
  static String timestamp() => now().toIso8601String();

  /// Serialises a date for a date column.
  static String store(DateTime value) => value.toIso8601String();

  /// Serialises an optional date for a nullable date column.
  static String? storeNullable(DateTime? value) =>
      value == null ? null : store(value);

  /// Serialises today's date (midnight) for a date column.
  static String storeToday() => store(today());

  /// Parses an ISO 8601 value, returning null for null, empty or invalid input.
  static DateTime? parse(String? value) {
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  /// Parses a value from a NOT NULL column. Throws if the value is unusable.
  static DateTime require(String value) {
    final parsed = parse(value);

    if (parsed == null) {
      throw FormatException('Not a valid ISO 8601 date', value);
    }

    return parsed;
  }

  // ---------------------------------------------------------
  // DATE-ONLY ARITHMETIC
  // ---------------------------------------------------------

  /// The same date with the time component cleared.
  static DateTime dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  /// Whether two values fall on the same calendar day.
  static bool isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Whole days from [from] to [to], ignoring the time component.
  static int daysBetween(DateTime from, DateTime to) {
    return dateOnly(to).difference(dateOnly(from)).inDays;
  }

  /// Whole days from today to [value]. Negative when [value] is in the past.
  static int daysFromToday(DateTime value) => daysBetween(now(), value);

  /// Whether [value] falls strictly before today.
  static bool isBeforeToday(DateTime value) => daysFromToday(value) < 0;

  /// Whether [value] falls on or between [start] and [end], dates only.
  static bool isWithinRange(DateTime value, DateTime start, DateTime end) {
    final date = dateOnly(value);

    return !date.isBefore(dateOnly(start)) && !date.isAfter(dateOnly(end));
  }

  /// Last calendar day of the given month, accounting for leap years.
  static int lastDayOfMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  /// A date clamped to a valid day within its own month.
  ///
  /// Used to roll a "due on the 31st" schedule onto shorter months.
  static DateTime dateInMonth(int year, int month, int day) {
    return DateTime(year, month, day.clamp(1, lastDayOfMonth(year, month)));
  }

  // ---------------------------------------------------------
  // KEYS AND FORMATTING
  // ---------------------------------------------------------

  /// `yyyy-MM-dd`, defaulting to today.
  static String dateString([DateTime? value]) {
    final date = value ?? now();

    return '${_pad(date.year, 4)}-${_pad(date.month)}-${_pad(date.day)}';
  }

  /// `yyyy-MM`, the key used by monthly history and RD installments.
  static String monthKey(int year, int month) {
    return '${_pad(year, 4)}-${_pad(month)}';
  }

  /// `dd/MM/yyyy`, used inside forms.
  static String formatShort(DateTime value) {
    return '${_pad(value.day)}/${_pad(value.month)}/${_pad(value.year, 4)}';
  }

  /// `dd MMM yyyy`, used in lists and on the dashboard.
  static String formatLong(DateTime value) {
    return '${_pad(value.day)} ${_monthNames[value.month - 1]} ${value.year}';
  }

  /// `MMM yyyy`, for entries that describe a whole month.
  static String formatMonth(DateTime value) {
    return '${_monthNames[value.month - 1]} ${value.year}';
  }

  /// `dd MMM yyyy, HH:mm`, used where the time of day matters.
  static String formatDateTime(DateTime value) {
    return '${formatLong(value)}, ${_pad(value.hour)}:${_pad(value.minute)}';
  }

  /// `yyyy-MM-dd_HH-mm-ss`, safe for use inside a file name.
  static String fileStamp([DateTime? value]) {
    final date = value ?? now();

    return '${dateString(date)}_'
        '${_pad(date.hour)}-${_pad(date.minute)}-${_pad(date.second)}';
  }

  /// Parses a [fileStamp] back into a date, or null when it does not match.
  static DateTime? parseFileStamp(String stamp) {
    final match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})_(\d{2})-(\d{2})-(\d{2})$',
    ).firstMatch(stamp);

    if (match == null) return null;

    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
      int.parse(match.group(6)!),
    );
  }

  /// A short relative description of [value] against today.
  static String relativeToToday(DateTime value) {
    final days = daysFromToday(value);

    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    if (days == -1) return 'Yesterday';
    if (days > 1) return 'In $days days';

    return '${days.abs()} days ago';
  }

  static String _pad(int value, [int width = 2]) {
    return value.toString().padLeft(width, '0');
  }
}
