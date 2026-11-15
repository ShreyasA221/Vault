
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/savings_account.dart';
import '../repositories/savings_account_repository.dart';

final savingsAccountRepositoryProvider =
    Provider<SavingsAccountRepository>((ref) {
  final database = ref.watch(databaseProvider).requireValue;
  return SavingsAccountRepository(database);
});

final savingsAccountsProvider =
    AsyncNotifierProvider<SavingsAccountsNotifier, List<SavingsAccount>>(
  SavingsAccountsNotifier.new,
);

class SavingsAccountsNotifier
    extends AsyncNotifier<List<SavingsAccount>> {
  late SavingsAccountRepository _repository;

  @override
  Future<List<SavingsAccount>> build() async {
    final database = await ref.watch(databaseProvider.future);

    _repository = SavingsAccountRepository(database);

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

  Future<void> _refresh() async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(
      () => _repository.getAllAccounts(),
    );
  }
}
