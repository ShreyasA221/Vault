import 'dart:math' as math;

import '../../models/account_balance.dart';
import '../../models/fixed_deposit.dart';
import '../../models/recurring_deposit.dart';
import '../../models/savings_account.dart';
import 'date_time_service.dart';

/// An Indian financial year, 1 April to 31 March.
class FinancialYear {
  /// The calendar year the year opens in: 2026 for FY 2026-27.
  final int startYear;

  const FinancialYear(this.startYear);

  DateTime get start => DateTime(startYear, 4, 1);

  /// Inclusive, so a deposit maturing on 31 March still counts.
  DateTime get end => DateTime(startYear + 1, 3, 31);

  /// `2026-27`.
  String get label =>
      '$startYear-${(startYear + 1) % 100 < 10 ? '0' : ''}'
      '${(startYear + 1) % 100}';

  /// The financial year [date] falls in.
  factory FinancialYear.of(DateTime date) {
    return FinancialYear(date.month >= 4 ? date.year : date.year - 1);
  }

  static FinancialYear current() => FinancialYear.of(DateTimeService.today());

  /// [count] years ending with this one, newest first.
  static List<FinancialYear> recent({int count = 6}) {
    final latest = current().startYear;

    return [
      for (var i = 0; i < count; i++) FinancialYear(latest - i),
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is FinancialYear && other.startYear == startYear;

  @override
  int get hashCode => startYear.hashCode;
}

/// Tax rules Vault applies to interest income.
///
/// These are thresholds, not advice, and they move with most budgets. They
/// live here so there is one place to correct them.
class TaxConfig {
  TaxConfig._();

  /// Section 194A: a bank deducts TDS once interest paid to one depositor
  /// crosses this in a financial year. Fixed and recurring deposit interest
  /// counts towards it; savings interest does not.
  static const int tdsThreshold = 5000000; // ₹50,000 in paise

  /// The higher limit banks apply to senior citizens. Vault does not record
  /// dates of birth, so this is shown as a note rather than applied.
  static const int seniorTdsThreshold = 10000000; // ₹1,00,000 in paise

  /// Interest at or above this share of the threshold is worth flagging
  /// before the bank starts deducting.
  static const double nearingThreshold = 0.8;
}

/// Where a person stands against the TDS threshold at one bank.
enum TdsStatus {
  under,
  nearing,
  over;

  static TdsStatus forInterest(int interest) {
    if (interest >= TaxConfig.tdsThreshold) return TdsStatus.over;

    if (interest >= TaxConfig.tdsThreshold * TaxConfig.nearingThreshold) {
      return TdsStatus.nearing;
    }

    return TdsStatus.under;
  }
}

/// Works out interest accrued over a date range.
///
/// Every figure here is an estimate. Banks use their own day-count and
/// rounding conventions, and Vault only knows the rate, the dates and the
/// amounts, so expect small differences against a passbook. A 365-day year
/// is assumed throughout, and leap days are not treated specially.
class InterestService {
  InterestService._();

  /// Indian recurring deposits are compounded quarterly by convention, and
  /// Vault does not record a per-deposit frequency for them.
  static const int _rdCompoundsPerYear = 4;

  static const double _daysPerYear = 365;

  static int _periodsPerYear(CompoundingFrequency frequency) {
    return switch (frequency) {
      CompoundingFrequency.monthly => 12,
      CompoundingFrequency.quarterly => 4,
      CompoundingFrequency.halfYearly => 2,
      CompoundingFrequency.yearly => 1,
      CompoundingFrequency.notApplicable => 0,
    };
  }

  static double _yearsBetween(DateTime from, DateTime to) {
    return to.difference(from).inDays / _daysPerYear;
  }

  static DateTime _latest(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

  static DateTime _earliest(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

  /// Value of [principal] after [years] at [rate], compounded [periods]
  /// times a year. [periods] of zero means simple interest.
  static double _valueAfter({
    required int principal,
    required double rate,
    required double years,
    required int periods,
  }) {
    if (years <= 0) return principal.toDouble();

    if (periods == 0) {
      return principal + principal * (rate / 100) * years;
    }

    final perPeriod = rate / 100 / periods;

    return principal * math.pow(1 + perPeriod, periods * years).toDouble();
  }

  /// What a fixed deposit pays back at maturity, to prefill the form.
  ///
  /// Interest that is paid out along the way never joins the deposit, so
  /// such a deposit matures at its principal.
  static int fixedDepositMaturityValue({
    required int principal,
    required double rate,
    required DateTime start,
    required DateTime maturity,
    required InterestPayout payout,
    required CompoundingFrequency compounding,
  }) {
    if (payout != InterestPayout.onMaturity) return principal;

    return _valueAfter(
      principal: principal,
      rate: rate,
      years: _yearsBetween(start, maturity),
      periods: _periodsPerYear(compounding),
    ).round();
  }

  /// What a recurring deposit pays back at maturity, to prefill the form.
  ///
  /// The usual Indian bank method: each installment compounds quarterly for
  /// the months it stays in, so the first earns for the whole term and the
  /// last for one month.
  static int recurringDepositMaturityValue({
    required int installment,
    required double rate,
    required int months,
  }) {
    var total = 0.0;

    for (var remaining = months; remaining >= 1; remaining--) {
      total += _valueAfter(
        principal: installment,
        rate: rate,
        years: remaining / 12,
        periods: _rdCompoundsPerYear,
      );
    }

    return total.round();
  }

  /// Interest accrued on [deposit] between [from] and [to].
  ///
  /// Only the part of the deposit's own life that overlaps the window
  /// counts, so a deposit that starts halfway through a year contributes
  /// half a year of interest.
  static int fixedDepositInterest(
    FixedDeposit deposit, {
    required DateTime from,
    required DateTime to,
  }) {
    final windowStart = _latest(deposit.startDate, from);

    // A deposit closed early stops earning on the day it was closed.
    final windowEnd = _earliest(deposit.interestEndDate, to);

    if (!windowEnd.isAfter(windowStart)) return 0;

    final periods = _periodsPerYear(deposit.compoundingFrequency);

    // Interest that is paid out rather than compounded never joins the
    // principal, so it accrues at a flat rate however often it is paid.
    final isPaidOut = deposit.interestPayout != InterestPayout.onMaturity;
    final effectivePeriods = isPaidOut ? 0 : periods;

    double valueAt(DateTime moment) => _valueAfter(
          principal: deposit.principalAmount,
          rate: deposit.interestRate,
          years: _yearsBetween(deposit.startDate, moment),
          periods: effectivePeriods,
        );

    return (valueAt(windowEnd) - valueAt(windowStart)).round();
  }

  /// Interest accrued on [deposit]'s paid installments between [from] and
  /// [to].
  ///
  /// Each installment earns from the day it was paid, so an RD part way
  /// through its term earns on what has actually gone in, not on the full
  /// maturity value.
  static int recurringDepositInterest(
    RecurringDeposit deposit,
    List<RDInstallment> installments, {
    required DateTime from,
    required DateTime to,
  }) {
    // A deposit closed early stops earning on the day it was closed.
    final horizon = _earliest(deposit.interestEndDate, to);

    if (!horizon.isAfter(from)) return 0;

    var total = 0.0;

    for (final installment in installments) {
      if (!installment.isPaid) continue;

      final paidOn = installment.paidDate ?? installment.dueDate;

      if (paidOn.isAfter(horizon)) continue;

      final windowStart = _latest(paidOn, from);

      if (!horizon.isAfter(windowStart)) continue;

      double valueAt(DateTime moment) => _valueAfter(
            principal: installment.amountDue,
            rate: deposit.interestRate,
            years: _yearsBetween(paidOn, moment),
            periods: _rdCompoundsPerYear,
          );

      total += valueAt(horizon) - valueAt(windowStart);
    }

    return total.round();
  }

  /// Interest a savings account is likely to have earned between [from] and
  /// [to], from the balances recorded against it.
  ///
  /// This is the roughest figure Vault produces. Banks pay savings interest
  /// on the daily closing balance; Vault only knows month-end snapshots, so
  /// each recorded month contributes one month of interest on that balance.
  /// Months with no recorded balance contribute nothing.
  static int savingsInterest(
    SavingsAccount account,
    List<AccountBalance> history, {
    required DateTime from,
    required DateTime to,
  }) {
    final rate = account.interestRate;

    if (rate == null || rate <= 0) return 0;

    var total = 0.0;

    for (final entry in history) {
      final month = entry.monthStart;

      if (month.isBefore(DateTime(from.year, from.month)) ||
          month.isAfter(to)) {
        continue;
      }

      total += entry.balance * (rate / 100) / 12;
    }

    return total.round();
  }
}
