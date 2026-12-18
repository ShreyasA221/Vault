import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/investment.dart';
import '../repositories/investment_repository.dart';

final investmentRepositoryProvider =
    FutureProvider<InvestmentRepository>((ref) async {
  final database = await ref.watch(databaseProvider.future);

  return InvestmentRepository(database);
});

final investmentsProvider =
    AsyncNotifierProvider<InvestmentsNotifier, List<Investment>>(
  InvestmentsNotifier.new,
);

/// Holder ids for every investment, keyed by investment id.
final investmentHoldersMapProvider =
    FutureProvider<Map<int, List<int>>>((ref) async {
  await ref.watch(investmentsProvider.future);

  final repository = await ref.watch(investmentRepositoryProvider.future);

  return repository.getHoldersByInvestment();
});

final metalRatesProvider =
    AsyncNotifierProvider<MetalRatesNotifier, MetalRates>(
  MetalRatesNotifier.new,
);

class InvestmentsNotifier extends AsyncNotifier<List<Investment>> {
  late InvestmentRepository _repository;

  @override
  Future<List<Investment>> build() async {
    _repository = await ref.watch(investmentRepositoryProvider.future);

    return _repository.getAll();
  }

  Future<List<int>> getHolderIds(int id) => _repository.getHolderIds(id);

  Future<int> add(Investment investment, List<int> holderIds) async {
    final id = await _repository.insert(investment, holderIds);
    await _refresh();

    return id;
  }

  Future<void> save(Investment investment, List<int> holderIds) async {
    await _repository.update(investment, holderIds);
    await _refresh();
  }

  Future<void> updateStatus(int id, InvestmentStatus status) async {
    await _repository.updateStatus(id, status);
    await _refresh();
  }

  Future<void> updateValue(int id, int value, DateTime asOf) async {
    await _repository.updateValue(id, value, asOf);
    await _refresh();
  }

  Future<void> markPremiumPaid(int id) async {
    await _repository.markPremiumPaid(id);
    await _refresh();
  }

  Future<void> delete(int id) async {
    await _repository.delete(id);
    await _refresh();
  }

  Future<void> _refresh() async {
    state = await AsyncValue.guard(_repository.getAll);
  }
}

class MetalRatesNotifier extends AsyncNotifier<MetalRates> {
  @override
  Future<MetalRates> build() async {
    final repository = await ref.watch(investmentRepositoryProvider.future);

    return repository.getMetalRates();
  }

  Future<void> save({int? goldPerGram, int? silverPerGram}) async {
    final repository = await ref.read(investmentRepositoryProvider.future);

    await repository.setMetalRates(
      goldPerGram: goldPerGram,
      silverPerGram: silverPerGram,
    );

    state = AsyncData(await repository.getMetalRates());
  }
}
