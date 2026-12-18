
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/app_bank.dart';
import '../repositories/bank_repository.dart';

final bankRepositoryProvider = FutureProvider<BankRepository>((ref) async {
  final database = await ref.watch(databaseProvider.future);

  return BankRepository(database);
});

final banksProvider = AsyncNotifierProvider<BanksNotifier, List<Bank>>(
  BanksNotifier.new,
);

class BanksNotifier extends AsyncNotifier<List<Bank>> {
  late BankRepository _repository;

  @override
  Future<List<Bank>> build() async {
    _repository = await ref.watch(bankRepositoryProvider.future);

    return _repository.getAllBanks();
  }

  /// Saves a new bank and returns its id.
  Future<int> addBank(Bank bank) async {
    final id = await _repository.insertBank(bank);
    await _refresh();
    return id;
  }

  Future<void> updateBank(Bank bank) async {
    await _repository.updateBank(bank);
    await _refresh();
  }

  Future<void> deleteBank(int id) async {
    await _repository.deleteBank(id);
    await _refresh();
  }

  Future<bool> isIfscInUse(String ifscCode, {int? excludeBankId}) {
    return _repository.isIfscInUse(ifscCode, excludeBankId: excludeBankId);
  }

  /// Re-reads the list, leaving the current data on screen while it loads.
  Future<void> _refresh() async {
    state = await AsyncValue.guard(_repository.getAllBanks);
  }
}
