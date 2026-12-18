import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/interest_service.dart';
import '../../app/services/investment_value.dart';
import '../../data/providers/account_balances_provider.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/fixed_deposits_provider.dart';
import '../../data/providers/investments_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/fixed_deposit.dart';
import '../../models/investment.dart';
import '../../models/recurring_deposit.dart';
import '../../models/savings_account.dart';

/// Which side of the portfolio a view is showing.
enum PortfolioSide { people, banks }

/// One row of the People or Banks list.
class PortfolioEntry {
  /// The user id or bank id this row stands for.
  final int id;

  final String label;
  final String? sublabel;

  final int savings;
  final int fixedDeposits;
  final int recurringDeposits;

  /// PPF, EPF and insurance. People only: investments have no bank.
  final int investments;

  /// Gold and silver. People only.
  final int metals;

  final int accountCount;
  final int fixedDepositCount;
  final int recurringDepositCount;
  final int investmentCount;

  const PortfolioEntry({
    required this.id,
    required this.label,
    this.sublabel,
    required this.savings,
    required this.fixedDeposits,
    required this.recurringDeposits,
    this.investments = 0,
    this.metals = 0,
    required this.accountCount,
    required this.fixedDepositCount,
    required this.recurringDepositCount,
    this.investmentCount = 0,
  });

  int get total =>
      savings + fixedDeposits + recurringDeposits + investments + metals;

  int get recordCount =>
      accountCount +
      fixedDepositCount +
      recurringDepositCount +
      investmentCount;

  bool get isEmpty => recordCount == 0;
}

/// The records one person or one bank is attached to.
class PortfolioHoldings {
  final List<SavingsAccount> accounts;
  final List<FixedDeposit> fixedDeposits;
  final List<RecurringDeposit> recurringDeposits;
  final List<Investment> investments;

  const PortfolioHoldings({
    required this.accounts,
    required this.fixedDeposits,
    required this.recurringDeposits,
    this.investments = const [],
  });

  bool get isEmpty =>
      accounts.isEmpty &&
      fixedDeposits.isEmpty &&
      recurringDeposits.isEmpty &&
      investments.isEmpty;
}

/// Every person, with what they hold, largest first.
///
/// A jointly held record counts in full against each of its holders, so
/// these rows deliberately add up to more than the family total. That is
/// what makes "what is Ramesh exposed to" answerable.
final peopleEntriesProvider = FutureProvider<List<PortfolioEntry>>((ref) async {
  final users = await ref.watch(usersProvider.future);
  final accounts = await ref.watch(savingsAccountsProvider.future);
  final fixedDeposits = await ref.watch(fixedDepositsProvider.future);
  final recurringDeposits =
      await ref.watch(recurringDepositsProvider.future);
  final balances = await ref.watch(accountBalancesProvider.future);

  final accountHolders =
      await ref.watch(savingsAccountHoldersMapProvider.future);
  final fdHolders = await ref.watch(fixedDepositHoldersMapProvider.future);
  final rdHolders =
      await ref.watch(recurringDepositHoldersMapProvider.future);
  final rdPaid = await ref.watch(recurringDepositPaidTotalsProvider.future);
  final investments = await ref.watch(investmentsProvider.future);
  final investmentHolders =
      await ref.watch(investmentHoldersMapProvider.future);
  final rates = await ref.watch(metalRatesProvider.future);

  final entries = <PortfolioEntry>[];

  for (final user in users) {
    final theirInvestments = investments
        .where((i) => (investmentHolders[i.id] ?? const []).contains(user.id))
        .toList();

    int worthOf(bool metal) => theirInvestments
        .where((i) => (i.kind == InvestmentKind.metal) == metal)
        .fold(0, (sum, i) => sum + InvestmentValue.worth(i, rates));

    final theirAccounts = accounts
        .where((a) => (accountHolders[a.id] ?? const []).contains(user.id))
        .toList();

    final theirFDs = fixedDeposits
        .where((d) => (fdHolders[d.id] ?? const []).contains(user.id))
        .toList();

    final theirRDs = recurringDeposits
        .where((d) => (rdHolders[d.id] ?? const []).contains(user.id))
        .toList();

    entries.add(
      PortfolioEntry(
        id: user.id,
        label: user.name,
        savings: theirAccounts
            .where((a) => a.isActive)
            .fold(0, (sum, a) => sum + (balances[a.id]?.balance ?? 0)),
        fixedDeposits: theirFDs
            .where((d) => d.isActive)
            .fold(0, (sum, d) => sum + d.principalAmount),
        recurringDeposits: theirRDs
            .where((d) => d.isActive)
            .fold(0, (sum, d) => sum + (rdPaid[d.id] ?? 0)),
        investments: worthOf(false),
        metals: worthOf(true),
        accountCount: theirAccounts.length,
        fixedDepositCount: theirFDs.length,
        recurringDepositCount: theirRDs.length,
        investmentCount: theirInvestments.length,
      ),
    );
  }

  entries.sort((a, b) => b.total.compareTo(a.total));

  return entries;
});

/// Every bank, with what the family holds there, largest first.
final bankEntriesProvider = FutureProvider<List<PortfolioEntry>>((ref) async {
  final banks = await ref.watch(banksProvider.future);
  final accounts = await ref.watch(savingsAccountsProvider.future);
  final fixedDeposits = await ref.watch(fixedDepositsProvider.future);
  final recurringDeposits =
      await ref.watch(recurringDepositsProvider.future);
  final balances = await ref.watch(accountBalancesProvider.future);
  final rdPaid = await ref.watch(recurringDepositPaidTotalsProvider.future);

  final entries = <PortfolioEntry>[];

  for (final bank in banks) {
    if (bank.id == null) continue;

    final theirAccounts =
        accounts.where((a) => a.bankId == bank.id).toList();
    final theirFDs =
        fixedDeposits.where((d) => d.bankId == bank.id).toList();
    final theirRDs =
        recurringDeposits.where((d) => d.bankId == bank.id).toList();

    entries.add(
      PortfolioEntry(
        id: bank.id!,
        label: bank.shortName,
        sublabel: bank.branchName,
        savings: theirAccounts
            .where((a) => a.isActive)
            .fold(0, (sum, a) => sum + (balances[a.id]?.balance ?? 0)),
        fixedDeposits: theirFDs
            .where((d) => d.isActive)
            .fold(0, (sum, d) => sum + d.principalAmount),
        recurringDeposits: theirRDs
            .where((d) => d.isActive)
            .fold(0, (sum, d) => sum + (rdPaid[d.id] ?? 0)),
        accountCount: theirAccounts.length,
        fixedDepositCount: theirFDs.length,
        recurringDepositCount: theirRDs.length,
      ),
    );
  }

  entries.sort((a, b) => b.total.compareTo(a.total));

  return entries;
});

/// Everything one person holds, including closed and matured records.
final personHoldingsProvider =
    FutureProvider.family<PortfolioHoldings, int>((ref, userId) async {
  final accounts = await ref.watch(savingsAccountsProvider.future);
  final fixedDeposits = await ref.watch(fixedDepositsProvider.future);
  final recurringDeposits =
      await ref.watch(recurringDepositsProvider.future);

  final accountHolders =
      await ref.watch(savingsAccountHoldersMapProvider.future);
  final fdHolders = await ref.watch(fixedDepositHoldersMapProvider.future);
  final rdHolders =
      await ref.watch(recurringDepositHoldersMapProvider.future);
  final investments = await ref.watch(investmentsProvider.future);
  final investmentHolders =
      await ref.watch(investmentHoldersMapProvider.future);

  return PortfolioHoldings(
    investments: investments
        .where((i) => (investmentHolders[i.id] ?? const []).contains(userId))
        .toList(),
    accounts: accounts
        .where((a) => (accountHolders[a.id] ?? const []).contains(userId))
        .toList(),
    fixedDeposits: fixedDeposits
        .where((d) => (fdHolders[d.id] ?? const []).contains(userId))
        .toList(),
    recurringDeposits: recurringDeposits
        .where((d) => (rdHolders[d.id] ?? const []).contains(userId))
        .toList(),
  );
});

/// Everything held at one bank.
final bankHoldingsProvider =
    FutureProvider.family<PortfolioHoldings, int>((ref, bankId) async {
  final accounts = await ref.watch(savingsAccountsProvider.future);
  final fixedDeposits = await ref.watch(fixedDepositsProvider.future);
  final recurringDeposits =
      await ref.watch(recurringDepositsProvider.future);

  return PortfolioHoldings(
    accounts: accounts.where((a) => a.bankId == bankId).toList(),
    fixedDeposits: fixedDeposits.where((d) => d.bankId == bankId).toList(),
    recurringDeposits:
        recurringDeposits.where((d) => d.bankId == bankId).toList(),
  );
});

// ---------------------------------------------------------------------------
// Interest for a financial year
// ---------------------------------------------------------------------------

/// What one person earned at one bank over a financial year.
///
/// Vault stores each branch as its own bank record, but TDS under section
/// 194A is assessed on everything a person holds with the bank as a whole.
/// So this adds up every branch of the same bank.
class BankInterest {
  /// The bank's name, as entered, which groups its branches.
  final String bankName;

  /// Every branch the interest came from, comma separated.
  final String branchName;

  /// Fixed and recurring deposit interest. This is what section 194A
  /// measures against the TDS threshold.
  final int depositInterest;

  /// Savings interest, estimated from recorded balances. Banks do not deduct
  /// TDS on this, so it is reported but kept out of [depositInterest].
  final int savingsInterest;

  const BankInterest({
    required this.bankName,
    required this.branchName,
    required this.depositInterest,
    required this.savingsInterest,
  });

  TdsStatus get tdsStatus => TdsStatus.forInterest(depositInterest);

  int get total => depositInterest + savingsInterest;
}

/// A person's interest income for one financial year, split by bank.
class PersonInterest {
  final FinancialYear year;
  final List<BankInterest> banks;

  /// True when some of the records behind these figures are jointly held.
  ///
  /// Vault records holders without marking one as primary, so a joint
  /// deposit's interest is counted in full for each holder. The real tax
  /// treatment usually assigns it to the first holder alone.
  final bool hasJointHoldings;

  const PersonInterest({
    required this.year,
    required this.banks,
    required this.hasJointHoldings,
  });

  int get depositTotal =>
      banks.fold(0, (sum, bank) => sum + bank.depositInterest);

  int get savingsTotal =>
      banks.fold(0, (sum, bank) => sum + bank.savingsInterest);

  int get total => depositTotal + savingsTotal;

  bool get isEmpty => banks.isEmpty;

  /// Banks where the deposit interest is at or near the TDS threshold.
  List<BankInterest> get needingAttention => banks
      .where((bank) => bank.tdsStatus != TdsStatus.under)
      .toList();
}

/// Which person and which financial year to work out interest for.
typedef InterestQuery = ({int userId, int fyStartYear});

/// Interest a person earned in a financial year, bank by bank.
///
/// Every figure is an estimate — see [InterestService] for what is assumed.
final personInterestProvider =
    FutureProvider.family<PersonInterest, InterestQuery>((ref, query) async {
  final year = FinancialYear(query.fyStartYear);

  final holdings =
      await ref.watch(personHoldingsProvider(query.userId).future);
  final banks = await ref.watch(banksProvider.future);

  final accountHolders =
      await ref.watch(savingsAccountHoldersMapProvider.future);
  final fdHolders = await ref.watch(fixedDepositHoldersMapProvider.future);
  final rdHolders =
      await ref.watch(recurringDepositHoldersMapProvider.future);

  final repository =
      await ref.watch(recurringDepositRepositoryProvider.future);

  final depositByBank = <int, int>{};
  final savingsByBank = <int, int>{};

  var hasJoint = false;

  for (final deposit in holdings.fixedDeposits) {
    if ((fdHolders[deposit.id] ?? const []).length > 1) hasJoint = true;

    final interest = InterestService.fixedDepositInterest(
      deposit,
      from: year.start,
      to: year.end,
    );

    if (interest != 0) {
      depositByBank[deposit.bankId] =
          (depositByBank[deposit.bankId] ?? 0) + interest;
    }
  }

  for (final deposit in holdings.recurringDeposits) {
    if ((rdHolders[deposit.id] ?? const []).length > 1) hasJoint = true;

    final installments = await repository.getInstallments(deposit.id!);

    final interest = InterestService.recurringDepositInterest(
      deposit,
      installments,
      from: year.start,
      to: year.end,
    );

    if (interest != 0) {
      depositByBank[deposit.bankId] =
          (depositByBank[deposit.bankId] ?? 0) + interest;
    }
  }

  final balanceRepository =
      await ref.watch(accountBalanceRepositoryProvider.future);

  for (final account in holdings.accounts) {
    if ((accountHolders[account.id] ?? const []).length > 1) hasJoint = true;

    if (account.interestRate == null) continue;

    final history = await balanceRepository.getHistory(account.id!);

    final interest = InterestService.savingsInterest(
      account,
      history,
      from: year.start,
      to: year.end,
    );

    if (interest != 0) {
      savingsByBank[account.bankId] =
          (savingsByBank[account.bankId] ?? 0) + interest;
    }
  }

  final bankById = {
    for (final bank in banks)
      if (bank.id != null) bank.id!: bank,
  };

  // Branches of one bank share a name; case and spacing are ignored.
  String groupKey(int bankId) =>
      (bankById[bankId]?.bankName ?? '$bankId').trim().toLowerCase();

  final groupDeposit = <String, int>{};
  final groupSavings = <String, int>{};
  final groupBranches = <String, Set<String>>{};
  final groupName = <String, String>{};

  void collect(Map<int, int> source, Map<String, int> target) {
    for (final MapEntry(key: bankId, value: interest) in source.entries) {
      final key = groupKey(bankId);
      final bank = bankById[bankId];

      target[key] = (target[key] ?? 0) + interest;
      groupName.putIfAbsent(key, () => bank?.shortName ?? '');

      if (bank != null && bank.branchName.trim().isNotEmpty) {
        groupBranches.putIfAbsent(key, () => {}).add(bank.branchName.trim());
      }
    }
  }

  collect(depositByBank, groupDeposit);
  collect(savingsByBank, groupSavings);

  final rows = <BankInterest>[
    for (final key in groupName.keys)
      BankInterest(
        bankName: groupName[key]!,
        branchName: (groupBranches[key]?.toList() ?? const <String>[])
            .join(', '),
        depositInterest: groupDeposit[key] ?? 0,
        savingsInterest: groupSavings[key] ?? 0,
      ),
  ];

  rows.sort((a, b) => b.total.compareTo(a.total));

  return PersonInterest(
    year: year,
    banks: rows,
    hasJointHoldings: hasJoint,
  );
});
