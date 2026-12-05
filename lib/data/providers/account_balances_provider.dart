import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/account_balance.dart';
import '../repositories/account_balance_repository.dart';
import 'savings_accounts_provider.dart';

final accountBalanceRepositoryProvider =
    FutureProvider<AccountBalanceRepository>((ref) async {
  final database = await ref.watch(databaseProvider.future);

  return AccountBalanceRepository(database);
});

/// The current balance of every savings account, keyed by account id.
final accountBalancesProvider =
    AsyncNotifierProvider<AccountBalancesNotifier, Map<int, AccountBalance>>(
  AccountBalancesNotifier.new,
);

/// Every balance recorded for one account, newest first.
final accountBalanceHistoryProvider =
    FutureProvider.family<List<AccountBalance>, int>((ref, accountId) async {
  // Follow the latest balances, so recording one refreshes the history.
  await ref.watch(accountBalancesProvider.future);

  final repository = await ref.watch(accountBalanceRepositoryProvider.future);

  return repository.getHistory(accountId);
});

class AccountBalancesNotifier
    extends AsyncNotifier<Map<int, AccountBalance>> {
  late AccountBalanceRepository _repository;

  @override
  Future<Map<int, AccountBalance>> build() async {
    _repository = await ref.watch(accountBalanceRepositoryProvider.future);

    // Deleting an account takes its balances with it, so follow the list.
    await ref.watch(savingsAccountsProvider.future);

    return _repository.getLatestBalances();
  }

  Future<void> recordBalance({
    required int savingsAccountId,
    required int balance,
    required String month,
    DateTime? recordedDate,
    String? notes,
  }) async {
    await _repository.recordBalance(
      savingsAccountId: savingsAccountId,
      balance: balance,
      month: month,
      recordedDate: recordedDate,
      notes: notes,
    );

    await _refresh();
  }

  Future<void> deleteBalance(int id) async {
    await _repository.deleteBalance(id);
    await _refresh();
  }

  /// Re-reads the balances, leaving the current data on screen while it loads.
  Future<void> _refresh() async {
    state = await AsyncValue.guard(_repository.getLatestBalances);
  }
}
