import 'date_time_service.dart';

/// One installment slot in a recurring deposit's schedule.
typedef ScheduledInstallment = ({String month, DateTime dueDate});

/// Works out which installments a recurring deposit is made of.
///
/// An RD runs for a whole number of months and takes one installment per
/// month of its term: a 12 month RD opened on 15 Jan 2026 matures on
/// 15 Jan 2027 and takes twelve installments, January to December. Nothing is
/// due in the maturity month itself.
class RecurringDepositSchedule {
  RecurringDepositSchedule._();

  /// Number of whole months from [start] to [maturity], at least one.
  ///
  /// A maturity date that falls on the last day of a shorter month counts as
  /// a whole month, so 31 Jan to 30 Apr is three months, not two.
  static int termInMonths(DateTime start, DateTime maturity) {
    var months =
        (maturity.year - start.year) * 12 + (maturity.month - start.month);

    final maturityIsMonthEnd = maturity.day ==
        DateTimeService.lastDayOfMonth(maturity.year, maturity.month);

    if (maturity.day < start.day && !maturityIsMonthEnd) months--;

    return months < 1 ? 1 : months;
  }

  /// The installments for an RD, earliest first.
  ///
  /// [installmentDay] is the day of the month each installment falls due,
  /// rolled back onto shorter months. It defaults to the start date's day.
  /// The first installment is never due before the RD starts.
  static List<ScheduledInstallment> build({
    required DateTime startDate,
    required DateTime maturityDate,
    int? installmentDay,
  }) {
    final start = DateTimeService.dateOnly(startDate);
    final day = installmentDay ?? start.day;
    final count = termInMonths(start, DateTimeService.dateOnly(maturityDate));

    final schedule = <ScheduledInstallment>[];

    var year = start.year;
    var month = start.month;

    for (var i = 0; i < count; i++) {
      var dueDate = DateTimeService.dateInMonth(year, month, day);

      if (i == 0 && dueDate.isBefore(start)) dueDate = start;

      schedule.add((
        month: DateTimeService.monthKey(year, month),
        dueDate: dueDate,
      ));

      month++;

      if (month > 12) {
        month = 1;
        year++;
      }
    }

    return schedule;
  }
}
