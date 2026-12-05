
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/savings_account.dart';
import '../repositories/savings_account_repository.dart';

final savingsAccountRepositoryProvider =
    FutureProvider<SavingsAccountRepository>((ref) async {
  final database = await ref.watch(databaseProvider.future);

  return SavingsAccountRepository(database);
});

final savingsAccountsProvider =
    AsyncNotifierProvider<SavingsAccountsNotifier, List<SavingsAccount>>(
  SavingsAccountsNotifier.new,
);

/// Holder ids for one account.
///
/// Riverpod caches this per account id, so a list of cards reads each
/// account's holders once instead of on every rebuild.
final savingsAccountHolderIdsProvider =
    FutureProvider.family<List<int>, int>((ref, accountId) async {
  // Holders change when an account is saved, so follow the list.
  await ref.watch(savingsAccountsProvider.future);

  final repository = await ref.watch(savingsAccountRepositoryProvider.future);

  return repository.getAccountHolderIds(accountId);
});

/// Holder ids for every account at once.
///
/// Used where accounts must be filtered by who holds them, such as the
/// linked account picker on a deposit form.
final savingsAccountHoldersMapProvider =
    FutureProvider<Map<int, List<int>>>((ref) async {
  await ref.watch(savingsAccountsProvider.future);

  final repository = await ref.watch(savingsAccountRepositoryProvider.future);

  return repository.getHoldersByAccount();
});

class SavingsAccountsNotifier extends AsyncNotifier<List<SavingsAccount>> {
  late SavingsAccountRepository _repository;

  @override
  Future<List<SavingsAccount>> build() async {
    _repository = await ref.watch(savingsAccountRepositoryProvider.future);

    return _repository.getAllAccounts();
  }

  Future<List<int>> getAccountHolderIds(int accountId) {
    return _repository.getAccountHolderIds(accountId);
  }

  Future<void> addAccount(
    SavingsAccount account,
    List<int> holderIds,
  ) async {
    await _repository.insertAccount(account, holderIds);
    await _refresh();
  }

  Future<void> updateAccount(
    SavingsAccount account,
    List<int> holderIds,
  ) async {
    await _repository.updateAccount(account, holderIds);
    await _refresh();
  }

  Future<void> closeAccount(int accountId) async {
    await _repository.closeAccount(accountId);
    await _refresh();
  }

  Future<void> deleteAccount(int accountId) async {
    await _repository.deleteAccount(accountId);
    await _refresh();
  }

  /// Re-reads the list, leaving the current data on screen while it loads.
  Future<void> _refresh() async {
    state = await AsyncValue.guard(_repository.getAllAccounts);
  }
}
