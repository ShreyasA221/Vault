
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/recurring_deposit.dart';
import '../repositories/recurring_deposit_repository.dart';

final recurringDepositsProvider =
    AsyncNotifierProvider<RecurringDepositsNotifier, List<RecurringDeposit>>(
  RecurringDepositsNotifier.new,
);

class RecurringDepositsNotifier
    extends AsyncNotifier<List<RecurringDeposit>> {
  late RecurringDepositRepository _repository;

  @override
  Future<List<RecurringDeposit>> build() async {
    final database = await ref.watch(databaseProvider.future);
    _repository = RecurringDepositRepository(database);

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
    final id = await _repository.insertRecurringDeposit(
      deposit,
      holderIds,
    );

    await _refresh();
    return id;
  }

  Future<void> updateRecurringDeposit(
    RecurringDeposit deposit,
    List<int> holderIds,
  ) async {
    await _repository.updateRecurringDeposit(
      deposit,
      holderIds,
    );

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

  Future<void> _refresh() async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(
      () => _repository.getAllRecurringDeposits(),
    );
  }
}
