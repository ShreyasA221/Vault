import '../app/services/date_time_service.dart';

/// A deposit's length, as typed into a Term field: `1y`, `18m`, `400d`,
/// `2y 6m`, or a bare number of months.
class Term {
  final int years;
  final int months;
  final int days;

  const Term({this.years = 0, this.months = 0, this.days = 0});

  /// Null when [input] cannot be read or describes no time at all.
  static Term? parse(String input) {
    final text = input.trim().toLowerCase();

    if (text.isEmpty) return null;

    // A bare number is months, the unit most deposits are sold in.
    final bare = int.tryParse(text);

    if (bare != null) return bare > 0 ? Term(months: bare) : null;

    final parts = RegExp(
      r'(\d+)\s*(y|yr|yrs|year|years|m|mo|mon|month|months|d|day|days)\b',
    ).allMatches(text).toList();

    if (parts.isEmpty) return null;

    // Everything typed must have been understood.
    final leftover = text
        .replaceAll(
          RegExp(
            r'(\d+)\s*(y|yr|yrs|year|years|m|mo|mon|month|months|d|day|days)\b',
          ),
          '',
        )
        .replaceAll(RegExp(r'[\s,and]+'), '');

    if (leftover.isNotEmpty) return null;

    var years = 0;
    var months = 0;
    var days = 0;

    for (final part in parts) {
      final value = int.parse(part.group(1)!);

      switch (part.group(2)![0]) {
        case 'y':
          years += value;
        case 'm':
          months += value;
        case 'd':
          days += value;
      }
    }

    if (years == 0 && months == 0 && days == 0) return null;

    return Term(years: years, months: months, days: days);
  }

  /// The maturity date for a deposit of this term starting on [start].
  DateTime maturityFrom(DateTime start) {
    final afterMonths = DateTimeService.addMonths(start, years * 12 + months);

    return DateTimeService.addDays(afterMonths, days);
  }

  /// The term between two dates, in the simplest form that is exact:
  /// `1y`, `18m`, or `400d`.
  static String describe(DateTime start, DateTime maturity) {
    for (var months = 1; months <= 1200; months++) {
      final candidate = DateTimeService.addMonths(start, months);

      if (DateTimeService.isSameDate(candidate, maturity)) {
        return months % 12 == 0 ? '${months ~/ 12}y' : '${months}m';
      }

      if (candidate.isAfter(maturity)) break;
    }

    return '${DateTimeService.daysBetween(start, maturity)}d';
  }
}
