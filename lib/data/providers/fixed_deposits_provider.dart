
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/fixed_deposit.dart';
import '../repositories/fixed_deposit_repository.dart';

final fixedDepositRepositoryProvider =
    FutureProvider<FixedDepositRepository>((ref) async {
  final database = await ref.watch(databaseProvider.future);

  return FixedDepositRepository(database);
});

final fixedDepositsProvider =
    AsyncNotifierProvider<FixedDepositsNotifier, List<FixedDeposit>>(
  FixedDepositsNotifier.new,
);

/// Holder ids for one fixed deposit, cached per deposit id.
final fixedDepositHolderIdsProvider =
    FutureProvider.family<List<int>, int>((ref, fdId) async {
  // Holders change when a deposit is saved, so follow the list.
  await ref.watch(fixedDepositsProvider.future);

  final repository = await ref.watch(fixedDepositRepositoryProvider.future);

  return repository.getHolderIds(fdId);
});

/// Holder ids for every fixed deposit at once, for the dashboard.
final fixedDepositHoldersMapProvider =
    FutureProvider<Map<int, List<int>>>((ref) async {
  await ref.watch(fixedDepositsProvider.future);

  final repository = await ref.watch(fixedDepositRepositoryProvider.future);

  return repository.getHoldersByDeposit();
});

class FixedDepositsNotifier extends AsyncNotifier<List<FixedDeposit>> {
  late FixedDepositRepository _repository;

  @override
  Future<List<FixedDeposit>> build() async {
    _repository = await ref.watch(fixedDepositRepositoryProvider.future);

    return _repository.getAllFixedDeposits();
  }

  Future<List<int>> getHolderIds(int fdId) {
    return _repository.getHolderIds(fdId);
  }

  Future<int> addFixedDeposit(
    FixedDeposit deposit,
    List<int> holderIds,
  ) async {
    final id = await _repository.insertFixedDeposit(deposit, holderIds);

    await _refresh();

    return id;
  }

  Future<void> updateFixedDeposit(
    FixedDeposit deposit,
    List<int> holderIds,
  ) async {
    await _repository.updateFixedDeposit(deposit, holderIds);
    await _refresh();
  }

  Future<void> updateStatus(int fdId, FixedDepositStatus status) async {
    await _repository.updateStatus(fdId, status);
    await _refresh();
  }

  Future<void> deleteFixedDeposit(int fdId) async {
    await _repository.deleteFixedDeposit(fdId);
    await _refresh();
  }

  /// Re-reads the list, leaving the current data on screen while it loads.
  Future<void> _refresh() async {
    state = await AsyncValue.guard(_repository.getAllFixedDeposits);
  }
}
