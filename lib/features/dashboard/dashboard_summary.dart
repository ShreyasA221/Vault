import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../data/providers/account_balances_provider.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/fixed_deposits_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/app_bank.dart';

/// How far ahead the dashboard looks for maturities.
const int maturityWindowDays = 30;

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

  const BreakdownRow({
    this.id,
    required this.label,
    this.sublabel,
    this.savings = 0,
    this.fixedDeposits = 0,
    this.recurringDeposits = 0,
  });

  int get total => savings + fixedDeposits + recurringDeposits;

  bool get isEmpty => total == 0;
}

/// A deposit maturing soon.
class MaturityItem {
  final String name;
  final bool isFixedDeposit;
  final DateTime maturityDate;
  final int amount;

  const MaturityItem({
    required this.name,
    required this.isFixedDeposit,
    required this.maturityDate,
    required this.amount,
  });
}

/// Everything the dashboard shows, worked out once.
///
/// Amounts are invested value, not projected value: an account's recorded
/// balance, a fixed deposit's principal, and what has actually been paid
/// into a recurring deposit so far.
class DashboardSummary {
  final int savingsTotal;
  final int fixedDepositTotal;
  final int recurringDepositTotal;

  /// What the family has committed to paying into RDs each month.
  final int monthlyCommitment;

  final int activeAccounts;
  final int accountsWithoutBalance;
  final int activeFixedDeposits;
  final int activeRecurringDeposits;
  final int maturedDeposits;
  final int overdueDeposits;

  final List<BreakdownRow> byPerson;
  final List<BreakdownRow> byBank;
  final List<MaturityItem> upcoming;

  const DashboardSummary({
    required this.savingsTotal,
    required this.fixedDepositTotal,
    required this.recurringDepositTotal,
    required this.monthlyCommitment,
    required this.activeAccounts,
    required this.accountsWithoutBalance,
    required this.activeFixedDeposits,
    required this.activeRecurringDeposits,
    required this.maturedDeposits,
    required this.overdueDeposits,
    required this.byPerson,
    required this.byBank,
    required this.upcoming,
  });

  /// What the family holds today.
  int get totalWorth =>
      savingsTotal + fixedDepositTotal + recurringDepositTotal;

  bool get hasAnything => totalWorth > 0;

  /// True when some accounts have never had a balance recorded, which makes
  /// [totalWorth] an undercount.
  bool get isIncomplete => accountsWithoutBalance > 0;
}

/// Computes [DashboardSummary] from everything the dashboard depends on.
///
/// Riverpod caches this, so the arithmetic runs when the data changes rather
/// than on every repaint.
final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  final accounts = await ref.watch(savingsAccountsProvider.future);
  final balances = await ref.watch(accountBalancesProvider.future);
  final fixedDeposits = await ref.watch(fixedDepositsProvider.future);
  final recurringDeposits =
      await ref.watch(recurringDepositsProvider.future);
  final banks = await ref.watch(banksProvider.future);
  final users = await ref.watch(usersProvider.future);

  final accountHolders =
      await ref.watch(savingsAccountHoldersMapProvider.future);
  final fdHolders = await ref.watch(fixedDepositHoldersMapProvider.future);
  final rdHolders =
      await ref.watch(recurringDepositHoldersMapProvider.future);
  final rdPaid = await ref.watch(recurringDepositPaidTotalsProvider.future);

  final activeAccounts = accounts.where((a) => a.isActive).toList();
  final activeFDs = fixedDeposits.where((d) => d.isActive).toList();
  final activeRDs = recurringDeposits.where((d) => d.isActive).toList();

  int balanceOf(int? accountId) =>
      accountId == null ? 0 : (balances[accountId]?.balance ?? 0);

  int paidInto(int? depositId) =>
      depositId == null ? 0 : (rdPaid[depositId] ?? 0);

  // ---------------------------------------------------------
  // TOTALS
  // ---------------------------------------------------------

  final savingsTotal = activeAccounts.fold<int>(
    0,
    (sum, account) => sum + balanceOf(account.id),
  );

  final fixedDepositTotal = activeFDs.fold<int>(
    0,
    (sum, deposit) => sum + deposit.principalAmount,
  );

  final recurringDepositTotal = activeRDs.fold<int>(
    0,
    (sum, deposit) => sum + paidInto(deposit.id),
  );

  // ---------------------------------------------------------
  // BY PERSON
  //
  // A jointly held record counts in full against every holder, so these
  // rows deliberately add up to more than the total.
  // ---------------------------------------------------------

  final personRows = <BreakdownRow>[];

  for (final user in users) {
    var savings = 0;
    var fd = 0;
    var rd = 0;

    for (final account in activeAccounts) {
      if ((accountHolders[account.id] ?? const []).contains(user.id)) {
        savings += balanceOf(account.id);
      }
    }

    for (final deposit in activeFDs) {
      if ((fdHolders[deposit.id] ?? const []).contains(user.id)) {
        fd += deposit.principalAmount;
      }
    }

    for (final deposit in activeRDs) {
      if ((rdHolders[deposit.id] ?? const []).contains(user.id)) {
        rd += paidInto(deposit.id);
      }
    }

    personRows.add(
      BreakdownRow(
        id: user.id,
        label: user.name,
        savings: savings,
        fixedDeposits: fd,
        recurringDeposits: rd,
      ),
    );
  }

  personRows.sort((a, b) => b.total.compareTo(a.total));

  // ---------------------------------------------------------
  // BY BANK
  // ---------------------------------------------------------

  final bankById = {
    for (final bank in banks)
      if (bank.id != null) bank.id!: bank,
  };

  final bankRows = <BreakdownRow>[];

  for (final entry in bankById.entries) {
    final Bank bank = entry.value;

    final savings = activeAccounts
        .where((account) => account.bankId == entry.key)
        .fold<int>(0, (sum, account) => sum + balanceOf(account.id));

    final fd = activeFDs
        .where((deposit) => deposit.bankId == entry.key)
        .fold<int>(0, (sum, deposit) => sum + deposit.principalAmount);

    final rd = activeRDs
        .where((deposit) => deposit.bankId == entry.key)
        .fold<int>(0, (sum, deposit) => sum + paidInto(deposit.id));

    bankRows.add(
      BreakdownRow(
        id: entry.key,
        label: bank.shortName,
        sublabel: bank.branchName,
        savings: savings,
        fixedDeposits: fd,
        recurringDeposits: rd,
      ),
    );
  }

  bankRows.sort((a, b) => b.total.compareTo(a.total));

  // ---------------------------------------------------------
  // MATURITIES
  // ---------------------------------------------------------

  final today = DateTimeService.today();
  final windowEnd = today.add(const Duration(days: maturityWindowDays));

  final upcoming = <MaturityItem>[
    ...activeFDs
        .where(
          (d) => DateTimeService.isWithinRange(
            d.maturityDate,
            today,
            windowEnd,
          ),
        )
        .map(
          (d) => MaturityItem(
            name: d.fdName,
            isFixedDeposit: true,
            maturityDate: d.maturityDate,
            amount: d.maturityAmount,
          ),
        ),
    ...activeRDs
        .where(
          (d) => DateTimeService.isWithinRange(
            d.maturityDate,
            today,
            windowEnd,
          ),
        )
        .map(
          (d) => MaturityItem(
            name: d.rdName,
            isFixedDeposit: false,
            maturityDate: d.maturityDate,
            amount: d.maturityAmount,
          ),
        ),
  ]..sort((a, b) => a.maturityDate.compareTo(b.maturityDate));

  final overdue = activeFDs
          .where((d) => DateTimeService.isBeforeToday(d.maturityDate))
          .length +
      activeRDs
          .where((d) => DateTimeService.isBeforeToday(d.maturityDate))
          .length;

  return DashboardSummary(
    savingsTotal: savingsTotal,
    fixedDepositTotal: fixedDepositTotal,
    recurringDepositTotal: recurringDepositTotal,
    monthlyCommitment: activeRDs.fold<int>(
      0,
      (sum, d) => sum + d.monthlyInstallment,
    ),
    activeAccounts: activeAccounts.length,
    accountsWithoutBalance:
        activeAccounts.where((a) => balances[a.id] == null).length,
    activeFixedDeposits: activeFDs.length,
    activeRecurringDeposits: activeRDs.length,
    maturedDeposits: fixedDeposits.where((d) => d.isMatured).length +
        recurringDeposits.where((d) => d.isMatured).length,
    overdueDeposits: overdue,
    byPerson: personRows.where((row) => !row.isEmpty).toList(),
    byBank: bankRows.where((row) => !row.isEmpty).toList(),
    upcoming: upcoming,
  );
});
