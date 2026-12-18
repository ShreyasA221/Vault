
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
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
  final progress = await ref.watch(recurringDepositProgressProvider.future);

  return {
    for (final entry in progress.entries) entry.key: entry.value.paidAmount,
  };
});

/// Paid, missed and next-due figures for every recurring deposit.
final recurringDepositProgressProvider =
    FutureProvider<Map<int, RecurringDepositProgress>>((ref) async {
  await ref.watch(recurringDepositsProvider.future);

  final repository =
      await ref.watch(recurringDepositRepositoryProvider.future);

  return repository.getProgress();
});

/// RD installments waiting on someone, due up to the end of this month.
final dueInstallmentsProvider =
    FutureProvider<List<DueInstallment>>((ref) async {
  await ref.watch(recurringDepositsProvider.future);

  final repository =
      await ref.watch(recurringDepositRepositoryProvider.future);

  final today = DateTimeService.today();

  return repository.getDueInstallments(
    DateTime(today.year, today.month + 1, 0),
  );
});

class RecurringDepositsNotifier extends AsyncNotifier<List<RecurringDeposit>> {
  late RecurringDepositRepository _repository;

  @override
  Future<List<RecurringDeposit>> build() async {
    _repository = await ref.watch(recurringDepositRepositoryProvider.future);

    // Auto-debit installments pay themselves; record them before anything
    // reads the totals.
    await _repository.settleAutoDebits();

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

  /// Installments do not change the deposit list, but they do change what
  /// each RD is worth, which the dashboard and portfolio read.
  Future<void> markInstallmentPaid(int installmentId, DateTime paidOn) async {
    await _repository.markInstallmentPaid(installmentId, paidOn);
    _installmentsChanged();
  }

  Future<void> markInstallmentPending(int installmentId) async {
    await _repository.markInstallmentPending(installmentId);
    _installmentsChanged();
  }

  void _installmentsChanged() {
    ref.invalidate(recurringDepositProgressProvider);
    ref.invalidate(dueInstallmentsProvider);
  }

  Future<void> updateStatus(
    int rdId,
    RecurringDepositStatus status, {
    DateTime? closedOn,
  }) async {
    await _repository.updateStatus(rdId, status, closedOn: closedOn);
    await _refresh();
  }

  Future<void> deleteRecurringDeposit(int rdId) async {
    await _repository.deleteRecurringDeposit(rdId);
    await _refresh();
  }

  /// Re-reads the list, leaving the current data on screen while it loads.
  Future<void> _refresh() async {
    state = await AsyncValue.guard(() async {
      // A new or reactivated auto-debit RD may have installments to settle.
      await _repository.settleAutoDebits();

      return _repository.getAllRecurringDeposits();
    });
  }
}
