
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/fixed_deposit.dart';
import '../repositories/fixed_deposit_repository.dart';

final fixedDepositsProvider =
    AsyncNotifierProvider<FixedDepositsNotifier, List<FixedDeposit>>(
  FixedDepositsNotifier.new,
);

class FixedDepositsNotifier extends AsyncNotifier<List<FixedDeposit>> {
  late FixedDepositRepository _repository;

  @override
  Future<List<FixedDeposit>> build() async {
    final database = await ref.watch(databaseProvider.future);
    _repository = FixedDepositRepository(database);

    return _repository.getAllFixedDeposits();
  }

  Future<List<int>> getHolderIds(int fdId) {
    return _repository.getHolderIds(fdId);
  }

  Future<int> addFixedDeposit(
    FixedDeposit deposit,
    List<int> holderIds,
  ) async {
    final id = await _repository.insertFixedDeposit(
      deposit,
      holderIds,
    );

    await _refresh();
    return id;
  }

  Future<void> updateFixedDeposit(
    FixedDeposit deposit,
    List<int> holderIds,
  ) async {
    await _repository.updateFixedDeposit(
      deposit,
      holderIds,
    );

    await _refresh();
  }

  Future<void> updateStatus(
    int fdId,
    FixedDepositStatus status,
  ) async {
    await _repository.updateStatus(fdId, status);
    await _refresh();
  }

  Future<void> deleteFixedDeposit(int fdId) async {
    await _repository.deleteFixedDeposit(fdId);
    await _refresh();
  }

  Future<void> _refresh() async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(
      () => _repository.getAllFixedDeposits(),
    );
  }
}
