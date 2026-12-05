
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/recurring_deposit.dart';
import '../repositories/recurring_deposit_repository.dart';

final recurringDepositRepositoryProvider =
    FutureProvider<RecurringDepositRepository>((ref) async {
  final database = await ref.watch(databaseProvider.future);

  return RecurringDepositRepository(database);
});

final recurringDepositsProvider =
    AsyncNotifierProvider<RecurringDepositsNotifier, List<RecurringDeposit>>(
  RecurringDepositsNotifier.new,
);

/// Holder ids for one recurring deposit, cached per deposit id.
final recurringDepositHolderIdsProvider =
    FutureProvider.family<List<int>, int>((ref, rdId) async {
  // Holders change when a deposit is saved, so follow the list.
  await ref.watch(recurringDepositsProvider.future);

  final repository =
      await ref.watch(recurringDepositRepositoryProvider.future);

  return repository.getHolderIds(rdId);
});

/// Holder ids for every recurring deposit at once, for the dashboard.
final recurringDepositHoldersMapProvider =
    FutureProvider<Map<int, List<int>>>((ref) async {
  await ref.watch(recurringDepositsProvider.future);

  final repository =
      await ref.watch(recurringDepositRepositoryProvider.future);

  return repository.getHoldersByDeposit();
});

/// How much has been paid into each recurring deposit so far.
final recurringDepositPaidTotalsProvider =
    FutureProvider<Map<int, int>>((ref) async {
  await ref.watch(recurringDepositsProvider.future);

  final repository =
      await ref.watch(recurringDepositRepositoryProvider.future);

  return repository.getPaidTotals();
});

class RecurringDepositsNotifier extends AsyncNotifier<List<RecurringDeposit>> {
  late RecurringDepositRepository _repository;

  @override
  Future<List<RecurringDeposit>> build() async {
    _repository = await ref.watch(recurringDepositRepositoryProvider.future);

    return _repository.getAllRecurringDeposits();
  }

  Future<List<int>> getHolderIds(int rdId) {
    return _repository.getHolderIds(rdId);
  }

  Future<List<RDInstallment>> getInstallments(int rdId) {
    return _repository.getInstallments(rdId);
  }

  Future<int> addRecurringDeposit(
    RecurringDeposit deposit,
    List<int> holderIds,
  ) async {
    final id = await _repository.insertRecurringDeposit(deposit, holderIds);

    await _refresh();

    return id;
  }

  Future<void> updateRecurringDeposit(
    RecurringDeposit deposit,
    List<int> holderIds,
  ) async {
    await _repository.updateRecurringDeposit(deposit, holderIds);
    await _refresh();
  }

  Future<void> markInstallmentPaid(int installmentId) async {
    await _repository.markInstallmentPaid(installmentId);
  }

  Future<void> markInstallmentPending(int installmentId) async {
    await _repository.markInstallmentPending(installmentId);
  }

  Future<void> updateStatus(
    int rdId,
    RecurringDepositStatus status,
  ) async {
    await _repository.updateStatus(rdId, status);
    await _refresh();
  }

  Future<void> deleteRecurringDeposit(int rdId) async {
    await _repository.deleteRecurringDeposit(rdId);
    await _refresh();
  }

  /// Re-reads the list, leaving the current data on screen while it loads.
  Future<void> _refresh() async {
    state = await AsyncValue.guard(_repository.getAllRecurringDeposits);
  }
}
