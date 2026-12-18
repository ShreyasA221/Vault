import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../app/services/interest_service.dart';
import '../../app/services/investment_value.dart';
import '../../data/providers/account_balances_provider.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/fixed_deposits_provider.dart';
import '../../data/providers/investments_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/app_bank.dart';
import '../../models/fixed_deposit.dart';
import '../../models/investment.dart';
import '../../models/recurring_deposit.dart';
import '../portfolio/portfolio_data.dart';

/// How far ahead the dashboard looks for maturities.
const int maturityWindowDays = 90;

/// How far ahead an insurance premium shows as due.
const int premiumWindowDays = 30;

/// One row of a breakdown, by person or by bank.
class BreakdownRow {
  /// The user or bank this row stands for, so a click can open it in the
  /// portfolio. Null where the row is not backed by one record.
  final int? id;

  final String label;
  final String? sublabel;
  final int savings;
  final int fixedDeposits;
  final int recurringDeposits;

  /// PPF, EPF and insurance.
  final int investments;

  /// Gold and silver.
  final int metals;

  const BreakdownRow({
    this.id,
    required this.label,
    this.sublabel,
    this.savings = 0,
    this.fixedDeposits = 0,
    this.recurringDeposits = 0,
    this.investments = 0,
    this.metals = 0,
  });

  int get total =>
      savings + fixedDeposits + recurringDeposits + investments + metals;

  bool get isEmpty => total == 0;
}

enum MaturityKind { fixedDeposit, recurringDeposit, ppf, insurance }

/// Something maturing soon, and where the money will land.
class MaturityItem {
  final String name;
  final MaturityKind kind;
  final DateTime maturityDate;
  final int amount;

  /// Holders, and the account the money is paid into when one is linked.
  final String detail;

  /// Set for a fixed deposit, so it can be renewed from the dashboard.
  final FixedDeposit? fixedDeposit;

  const MaturityItem({
    required this.name,
    required this.kind,
    required this.maturityDate,
    required this.amount,
    required this.detail,
    this.fixedDeposit,
  });
}

/// A payment someone has to make: a manual RD installment, an auto-debit
/// one the bank missed, or an insurance premium.
class PaymentDue {
  final String title;
  final String detail;
  final int amount;
  final DateTime dueDate;

  /// Set for an RD installment.
  final RDInstallment? installment;

  /// Set for an insurance premium.
  final Investment? policy;

  const PaymentDue({
    required this.title,
    required this.detail,
    required this.amount,
    required this.dueDate,
    this.installment,
    this.policy,
  });

  bool get isOverdue => DateTimeService.isBeforeToday(dueDate);
}

/// Savings balances older than this are flagged for an update.
const int balanceStaleDays = 60;

/// PPF and EPF statements come yearly, so they get longer.
const int investmentStaleDays = 365;

/// A balance that has not been updated for a while, or never entered.
class StaleFigure {
  final String name;
  final String detail;
  final int? lastValue;
  final DateTime? lastDate;

  /// Set for a savings account.
  final int? accountId;

  /// Set for a PPF or EPF.
  final Investment? investment;

  const StaleFigure({
    required this.name,
    required this.detail,
    this.lastValue,
    this.lastDate,
    this.accountId,
    this.investment,
  });
}

/// Everything the dashboard shows, worked out once.
///
/// Amounts are value today, not projected value: an account's recorded
/// balance, a fixed deposit's principal, what has been paid into an RD,
/// the last PPF or EPF balance, insurance premiums paid, and gold and silver
/// at the rate entered.
class DashboardSummary {
  final int savingsTotal;
  final int fixedDepositTotal;
  final int recurringDepositTotal;
  final int investmentTotal;
  final int metalTotal;

  /// Deposits still active past their maturity date: the money is free,
  /// it is just waiting to be collected or renewed.
  final int maturedUncollected;

  final int monthlyCommitment;

  final int activeAccounts;
  final int accountsWithoutBalance;
  final int overdueDeposits;

  /// Gold or silver held with no rate entered, valued at cost.
  final bool metalsAtCost;

  final List<BreakdownRow> byPerson;
  final List<BreakdownRow> byBank;
  final List<MaturityItem> upcoming;
  final List<PaymentDue> paymentsDue;
  final List<StaleFigure> staleFigures;

  const DashboardSummary({
    required this.savingsTotal,
    required this.fixedDepositTotal,
    required this.recurringDepositTotal,
    required this.investmentTotal,
    required this.metalTotal,
    required this.maturedUncollected,
    required this.monthlyCommitment,
    required this.activeAccounts,
    required this.accountsWithoutBalance,
    required this.overdueDeposits,
    required this.metalsAtCost,
    required this.byPerson,
    required this.byBank,
    required this.upcoming,
    required this.paymentsDue,
    required this.staleFigures,
  });

  int get totalWorth =>
      savingsTotal +
      fixedDepositTotal +
      recurringDepositTotal +
      investmentTotal +
      metalTotal;

  /// Money that can be spent today: bank balances, plus deposits that have
  /// already matured.
  int get available => savingsTotal + maturedUncollected;

  /// Running FDs and RDs: can be broken early, at a small interest cost.
  int get breakable =>
      fixedDepositTotal + recurringDepositTotal - maturedUncollected;

  /// PPF, EPF and insurance: locked until maturity or retirement.
  int get locked => investmentTotal;

  bool get hasAnything => totalWorth > 0;

  bool get isIncomplete => accountsWithoutBalance > 0;
}

final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  final accounts = await ref.watch(savingsAccountsProvider.future);
  final balances = await ref.watch(accountBalancesProvider.future);
  final fixedDeposits = await ref.watch(fixedDepositsProvider.future);
  final recurringDeposits =
      await ref.watch(recurringDepositsProvider.future);
  final investments = await ref.watch(investmentsProvider.future);
  final rates = await ref.watch(metalRatesProvider.future);
  final banks = await ref.watch(banksProvider.future);
  final users = await ref.watch(usersProvider.future);

  final accountHolders =
      await ref.watch(savingsAccountHoldersMapProvider.future);
  final fdHolders = await ref.watch(fixedDepositHoldersMapProvider.future);
  final rdHolders =
      await ref.watch(recurringDepositHoldersMapProvider.future);
  final investmentHolders =
      await ref.watch(investmentHoldersMapProvider.future);
  final rdPaid = await ref.watch(recurringDepositPaidTotalsProvider.future);
  final dueInstallments = await ref.watch(dueInstallmentsProvider.future);

  final activeAccounts = accounts.where((a) => a.isActive).toList();
  final activeFDs = fixedDeposits.where((d) => d.isActive).toList();
  final activeRDs = recurringDeposits.where((d) => d.isActive).toList();
  final activeInvestments = investments.where((i) => i.isActive).toList();

  final userName = {for (final user in users) user.id: user.name};
  final bankById = {
    for (final bank in banks)
      if (bank.id != null) bank.id!: bank,
  };
  final accountById = {
    for (final account in accounts)
      if (account.id != null) account.id!: account,
  };

  int balanceOf(int? accountId) =>
      accountId == null ? 0 : (balances[accountId]?.balance ?? 0);

  int paidInto(int? depositId) =>
      depositId == null ? 0 : (rdPaid[depositId] ?? 0);

  int worthOf(Investment i) => InvestmentValue.worth(i, rates);

  bool isMetal(Investment i) => i.kind == InvestmentKind.metal;

  String names(List<int>? ids) => (ids ?? const <int>[])
      .map((id) => userName[id])
      .whereType<String>()
      .join(', ');

  // ---------------------------------------------------------
  // TOTALS
  // ---------------------------------------------------------

  final savingsTotal =
      activeAccounts.fold<int>(0, (sum, a) => sum + balanceOf(a.id));

  final fixedDepositTotal =
      activeFDs.fold<int>(0, (sum, d) => sum + d.principalAmount);

  final recurringDepositTotal =
      activeRDs.fold<int>(0, (sum, d) => sum + paidInto(d.id));

  final investmentTotal = activeInvestments
      .where((i) => !isMetal(i))
      .fold<int>(0, (sum, i) => sum + worthOf(i));

  final metalTotal = activeInvestments
      .where(isMetal)
      .fold<int>(0, (sum, i) => sum + worthOf(i));

  final maturedUncollected = activeFDs
          .where((d) => DateTimeService.isBeforeToday(d.maturityDate))
          .fold<int>(0, (sum, d) => sum + d.principalAmount) +
      activeRDs
          .where((d) => DateTimeService.isBeforeToday(d.maturityDate))
          .fold<int>(0, (sum, d) => sum + paidInto(d.id));

  // ---------------------------------------------------------
  // BY PERSON
  //
  // A jointly held record counts in full against every holder, so these
  // rows deliberately add up to more than the total.
  // ---------------------------------------------------------

  bool holds(Map<int, List<int>> holders, int? recordId, int userId) =>
      (holders[recordId] ?? const []).contains(userId);

  final personRows = <BreakdownRow>[
    for (final user in users)
      BreakdownRow(
        id: user.id,
        label: user.name,
        savings: activeAccounts
            .where((a) => holds(accountHolders, a.id, user.id))
            .fold(0, (sum, a) => sum + balanceOf(a.id)),
        fixedDeposits: activeFDs
            .where((d) => holds(fdHolders, d.id, user.id))
            .fold(0, (sum, d) => sum + d.principalAmount),
        recurringDeposits: activeRDs
            .where((d) => holds(rdHolders, d.id, user.id))
            .fold(0, (sum, d) => sum + paidInto(d.id)),
        investments: activeInvestments
            .where((i) => !isMetal(i) && holds(investmentHolders, i.id, user.id))
            .fold(0, (sum, i) => sum + worthOf(i)),
        metals: activeInvestments
            .where((i) => isMetal(i) && holds(investmentHolders, i.id, user.id))
            .fold(0, (sum, i) => sum + worthOf(i)),
      ),
  ]..sort((a, b) => b.total.compareTo(a.total));

  // ---------------------------------------------------------
  // BY BANK
  // ---------------------------------------------------------

  final bankRows = <BreakdownRow>[
    for (final MapEntry(key: bankId, value: Bank bank) in bankById.entries)
      BreakdownRow(
        id: bankId,
        label: bank.shortName,
        sublabel: bank.branchName,
        savings: activeAccounts
            .where((a) => a.bankId == bankId)
            .fold(0, (sum, a) => sum + balanceOf(a.id)),
        fixedDeposits: activeFDs
            .where((d) => d.bankId == bankId)
            .fold(0, (sum, d) => sum + d.principalAmount),
        recurringDeposits: activeRDs
            .where((d) => d.bankId == bankId)
            .fold(0, (sum, d) => sum + paidInto(d.id)),
      ),
  ]..sort((a, b) => b.total.compareTo(a.total));

  // ---------------------------------------------------------
  // MATURITIES
  // ---------------------------------------------------------

  final today = DateTimeService.today();
  final windowEnd = DateTimeService.addDays(today, maturityWindowDays);

  bool inWindow(DateTime? date) =>
      date != null && DateTimeService.isWithinRange(date, today, windowEnd);

  String landing(List<int>? holderIds, int? linkedAccountId) {
    final account = accountById[linkedAccountId];
    final who = names(holderIds);

    if (account == null) return who;

    final bank = bankById[account.bankId]?.shortName ?? '';

    return [
      who,
      '→ ${bank.isEmpty ? '' : '$bank '}${account.maskedAccountNumber}',
    ].where((part) => part.isNotEmpty).join(' ');
  }

  final upcoming = <MaturityItem>[
    for (final d in activeFDs)
      if (inWindow(d.maturityDate))
        MaturityItem(
          name: d.fdName,
          kind: MaturityKind.fixedDeposit,
          maturityDate: d.maturityDate,
          amount: d.maturityAmount,
          detail: landing(fdHolders[d.id], d.linkedSavingsAccountId),
          fixedDeposit: d,
        ),
    for (final d in activeRDs)
      if (inWindow(d.maturityDate))
        MaturityItem(
          name: d.rdName,
          kind: MaturityKind.recurringDeposit,
          maturityDate: d.maturityDate,
          amount: d.maturityAmount,
          detail: landing(rdHolders[d.id], d.linkedSavingsAccountId),
        ),
    for (final i in activeInvestments)
      if ((i.kind == InvestmentKind.ppf ||
              i.kind == InvestmentKind.insurance) &&
          inWindow(i.maturityDate))
        MaturityItem(
          name: i.name,
          kind: i.kind == InvestmentKind.ppf
              ? MaturityKind.ppf
              : MaturityKind.insurance,
          maturityDate: i.maturityDate!,
          amount: i.maturityAmount ?? worthOf(i),
          detail: names(investmentHolders[i.id]),
        ),
  ]..sort((a, b) => a.maturityDate.compareTo(b.maturityDate));

  final overdue = activeFDs
          .where((d) => DateTimeService.isBeforeToday(d.maturityDate))
          .length +
      activeRDs
          .where((d) => DateTimeService.isBeforeToday(d.maturityDate))
          .length;

  // ---------------------------------------------------------
  // PAYMENTS DUE
  // ---------------------------------------------------------

  final paymentsDue = <PaymentDue>[
    for (final due in dueInstallments)
      PaymentDue(
        title: due.deposit.rdName,
        detail: [
          bankById[due.deposit.bankId]?.shortName,
          names(rdHolders[due.deposit.id]),
        ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
        amount: due.installment.amountDue,
        dueDate: due.installment.dueDate,
        installment: due.installment,
      ),
    for (final policy in activeInvestments)
      if (InvestmentValue.premiumDueWithin(policy, premiumWindowDays))
        PaymentDue(
          title: policy.name,
          detail: [
            policy.institution,
            names(investmentHolders[policy.id]),
          ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
          amount: policy.premiumAmount ?? 0,
          dueDate: policy.nextPremiumDate!,
          policy: policy,
        ),
  ]..sort((a, b) => a.dueDate.compareTo(b.dueDate));

  // ---------------------------------------------------------
  // STALE BALANCES
  // ---------------------------------------------------------

  bool olderThan(DateTime? date, int days) =>
      date == null || DateTimeService.daysFromToday(date) < -days;

  final staleFigures = <StaleFigure>[
    for (final account in activeAccounts)
      if (olderThan(balances[account.id]?.recordedDate, balanceStaleDays))
        StaleFigure(
          name: account.accountName,
          detail: CommonStrings.joinDetails([
            bankById[account.bankId]?.shortName ?? '',
            account.maskedAccountNumber,
            names(accountHolders[account.id]),
          ]),
          lastValue: balances[account.id]?.balance,
          lastDate: balances[account.id]?.recordedDate,
          accountId: account.id,
        ),
    for (final i in activeInvestments)
      if ((i.kind == InvestmentKind.ppf || i.kind == InvestmentKind.epf) &&
          olderThan(i.valueAsOf, investmentStaleDays))
        StaleFigure(
          name: i.name,
          detail: CommonStrings.joinDetails([
            i.kind.label,
            names(investmentHolders[i.id]),
          ]),
          lastValue: i.currentValue,
          lastDate: i.valueAsOf,
          investment: i,
        ),
  ];

  return DashboardSummary(
    savingsTotal: savingsTotal,
    fixedDepositTotal: fixedDepositTotal,
    recurringDepositTotal: recurringDepositTotal,
    investmentTotal: investmentTotal,
    metalTotal: metalTotal,
    maturedUncollected: maturedUncollected,
    monthlyCommitment:
        activeRDs.fold<int>(0, (sum, d) => sum + d.monthlyInstallment),
    activeAccounts: activeAccounts.length,
    accountsWithoutBalance:
        activeAccounts.where((a) => balances[a.id] == null).length,
    overdueDeposits: overdue,
    metalsAtCost: activeInvestments.any(
      (i) => isMetal(i) && InvestmentValue.metalValue(i, rates) == null,
    ),
    byPerson: personRows.where((row) => !row.isEmpty).toList(),
    byBank: bankRows.where((row) => !row.isEmpty).toList(),
    upcoming: upcoming,
    paymentsDue: paymentsDue,
    staleFigures: staleFigures,
  );
});

/// One person at one bank, close to or over the TDS threshold this year.
class TdsAlert {
  final String person;
  final BankInterest bank;

  const TdsAlert({required this.person, required this.bank});
}

/// Everyone's banks that are near or over the TDS threshold in the current
/// financial year, so Form 15G/15H or splitting deposits can be thought of
/// in time.
final tdsWatchProvider = FutureProvider<List<TdsAlert>>((ref) async {
  final users = await ref.watch(usersProvider.future);
  final year = FinancialYear.current();

  final alerts = <TdsAlert>[];

  for (final user in users) {
    final interest = await ref.watch(
      personInterestProvider((userId: user.id, fyStartYear: year.startYear))
          .future,
    );

    for (final bank in interest.needingAttention) {
      alerts.add(TdsAlert(person: user.name, bank: bank));
    }
  }

  alerts.sort(
    (a, b) => b.bank.depositInterest.compareTo(a.bank.depositInterest),
  );

  return alerts;
});
