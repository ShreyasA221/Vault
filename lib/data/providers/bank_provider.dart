
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/app_bank.dart';
import '../repositories/bank_repository.dart';

final bankRepositoryProvider = Provider<BankRepository>((ref) {
  final database = ref.watch(databaseProvider).requireValue;
  return BankRepository(database);
});

final banksProvider =
    AsyncNotifierProvider<BanksNotifier, List<Bank>>(
  BanksNotifier.new,
);

class BanksNotifier extends AsyncNotifier<List<Bank>> {
  BankRepository get _repository => ref.read(bankRepositoryProvider);

  @override
  Future<List<Bank>> build() async {
    final database = await ref.watch(databaseProvider.future);
    final repository = BankRepository(database);

    return repository.getAllBanks();
  }

  Future<void> addBank(Bank bank) async {
    await _repository.insertBank(bank);
    await _refresh();
  }

  Future<void> updateBank(Bank bank) async {
    await _repository.updateBank(bank);
    await _refresh();
  }

  Future<void> deleteBank(int id) async {
    await _repository.deleteBank(id);
    await _refresh();
  }

  Future<bool> isIfscInUse(
    String ifscCode, {
    int? excludeBankId,
  }) {
    return _repository.isIfscInUse(
      ifscCode,
      excludeBankId: excludeBankId,
    );
  }

  Future<void> _refresh() async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(
      () => _repository.getAllBanks(),
    );
  }
}
