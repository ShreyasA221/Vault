
class DateTimeService {
  DateTimeService._();

  // Current date and time
  static DateTime now() {
    return DateTime.now();
  }

  // Current date only (time set to midnight)
  static DateTime today() {
    final date = now();
    return DateTime(date.year, date.month, date.day);
  }

  // ISO 8601 format for database storage
  static String timestamp() {
    return now().toIso8601String();
  }

  // Date only: yyyy-MM-dd
  static String dateString([DateTime? date]) {
    final value = date ?? now();

    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }

  // Parse ISO date/time string
  static DateTime? parse(String? value) {
    if (value == null || value.isEmpty) return null;

    return DateTime.tryParse(value);
  }
}
