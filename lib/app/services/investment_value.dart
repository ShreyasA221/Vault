import '../../models/investment.dart';
import 'date_time_service.dart';

/// Worth, lock-in and premium arithmetic for investments.
class InvestmentValue {
  InvestmentValue._();

  /// A PPF matures 15 whole financial years after the end of the year it was
  /// opened in, i.e. on 1 April sixteen financial years on.
  static DateTime ppfMaturity(DateTime opened) {
    final fyEndYear = opened.month >= 4 ? opened.year + 1 : opened.year;

    return DateTime(fyEndYear + 15, 4, 1);
  }

  /// What a metal holding is worth at [rates], or null when no rate is set
  /// for its metal.
  static int? metalValue(Investment metal, MetalRates rates) {
    final kind = metal.metal;
    final weight = metal.weightGrams;

    if (kind == null || weight == null) return null;

    final rate = rates.rateFor(kind);

    if (rate == null) return null;

    final fraction = metal.purity?.fraction ?? 1.0;

    return (weight * rate * fraction).round();
  }

  /// The next premium date after [from], keeping the policy's own day of the
  /// month (a policy started on the 31st stays on month ends).
  static DateTime advancePremium(Investment policy, DateTime from) {
    final months = (policy.premiumFrequency ?? PremiumFrequency.yearly).months;
    final anchorDay = policy.startDate?.day ?? from.day;
    final moved = DateTimeService.addMonths(from, months);

    return DateTimeService.dateInMonth(moved.year, moved.month, anchorDay);
  }

  /// Premiums paid so far: every premium date from the start up to, but not
  /// including, the next one due. Without a next date, those up to today.
  static int premiumsPaidCount(Investment policy) {
    final start = policy.startDate;
    final premium = policy.premiumAmount;

    if (start == null || premium == null) return 0;

    final until = policy.nextPremiumDate ??
        DateTimeService.addDays(DateTimeService.today(), 1);
    final end = policy.maturityDate;

    var count = 0;
    var date = DateTimeService.dateOnly(start);

    // A thousand premiums is 83 years of monthly payments; the cap only
    // guards against a bad date looping forever.
    while (date.isBefore(until) && count < 1000) {
      if (end != null && !date.isBefore(end)) break;

      count++;
      date = advancePremium(policy, date);
    }

    return count;
  }

  static int premiumsPaid(Investment policy) =>
      premiumsPaidCount(policy) * (policy.premiumAmount ?? 0);

  /// What the investment counts for in the family's worth today.
  ///
  /// PPF and EPF use the last balance entered; insurance counts the premiums
  /// paid in; metal is weight times today's rate, or what it cost when no
  /// rate has been entered yet.
  static int worth(Investment investment, MetalRates rates) {
    if (!investment.isActive) return 0;

    return switch (investment.kind) {
      InvestmentKind.ppf || InvestmentKind.epf => investment.currentValue ?? 0,
      InvestmentKind.insurance => premiumsPaid(investment),
      InvestmentKind.metal =>
        metalValue(investment, rates) ?? investment.purchaseAmount ?? 0,
    };
  }

  /// Whether a premium is due within [days] or already overdue.
  static bool premiumDueWithin(Investment policy, int days) {
    final next = policy.nextPremiumDate;

    if (!policy.isActive ||
        policy.kind != InvestmentKind.insurance ||
        next == null) {
      return false;
    }

    final end = policy.maturityDate;

    if (end != null && !next.isBefore(end)) return false;

    return DateTimeService.daysFromToday(next) <= days;
  }
}
