import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/interest_service.dart';
import '../../data/providers/account_balances_provider.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/fixed_deposits_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/fixed_deposit.dart';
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

  final int accountCount;
  final int fixedDepositCount;
  final int recurringDepositCount;

  const PortfolioEntry({
    required this.id,
    required this.label,
    this.sublabel,
    required this.savings,
    required this.fixedDeposits,
    required this.recurringDeposits,
    required this.accountCount,
    required this.fixedDepositCount,
    required this.recurringDepositCount,
  });

  int get total => savings + fixedDeposits + recurringDeposits;

  int get recordCount =>
      accountCount + fixedDepositCount + recurringDepositCount;

  bool get isEmpty => recordCount == 0;
}

/// The records one person or one bank is attached to.
class PortfolioHoldings {
  final List<SavingsAccount> accounts;
  final List<FixedDeposit> fixedDeposits;
  final List<RecurringDeposit> recurringDeposits;

  const PortfolioHoldings({
    required this.accounts,
    required this.fixedDeposits,
    required this.recurringDeposits,
  });

  bool get isEmpty =>
      accounts.isEmpty && fixedDeposits.isEmpty && recurringDeposits.isEmpty;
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

  final entries = <PortfolioEntry>[];

  for (final user in users) {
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
        accountCount: theirAccounts.length,
        fixedDepositCount: theirFDs.length,
        recurringDepositCount: theirRDs.length,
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

  return PortfolioHoldings(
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
class BankInterest {
  final int bankId;
  final String bankName;
  final String branchName;

  /// Fixed and recurring deposit interest. This is what section 194A
  /// measures against the TDS threshold.
  final int depositInterest;

  /// Savings interest, estimated from recorded balances. Banks do not deduct
  /// TDS on this, so it is reported but kept out of [depositInterest].
  final int savingsInterest;

  const BankInterest({
    required this.bankId,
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

  final rows = <BankInterest>[];

  for (final bankId in {...depositByBank.keys, ...savingsByBank.keys}) {
    final bank = bankById[bankId];

    rows.add(
      BankInterest(
        bankId: bankId,
        bankName: bank?.shortName ?? '',
        branchName: bank?.branchName ?? '',
        depositInterest: depositByBank[bankId] ?? 0,
        savingsInterest: savingsByBank[bankId] ?? 0,
      ),
    );
  }

  rows.sort((a, b) => b.total.compareTo(a.total));

  return PersonInterest(
    year: year,
    banks: rows,
    hasJointHoldings: hasJoint,
  );
});
