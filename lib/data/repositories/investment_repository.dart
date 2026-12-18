import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/services/date_time_service.dart';
import '../../app/services/investment_value.dart';
import '../../models/investment.dart';

class InvestmentRepository {
  final Database database;

  InvestmentRepository(this.database);

  static const String _goldRateKey = 'gold_rate_per_gram';
  static const String _silverRateKey = 'silver_rate_per_gram';
  static const String _ratesUpdatedKey = 'metal_rates_updated_on';

  Future<List<Investment>> getAll() async {
    final rows = await database.query(
      'investments',
      orderBy: 'kind ASC, name COLLATE NOCASE ASC',
    );

    return rows.map(Investment.fromMap).toList();
  }

  Future<Investment?> getById(int id) async {
    final rows = await database.query(
      'investments',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    return rows.isEmpty ? null : Investment.fromMap(rows.first);
  }

  Future<List<int>> getHolderIds(int investmentId) async {
    final rows = await database.query(
      'investment_holders',
      columns: ['user_id'],
      where: 'investment_id = ?',
      whereArgs: [investmentId],
      orderBy: 'user_id ASC',
    );

    return rows.map((row) => row['user_id'] as int).toList();
  }

  /// Holder ids for every investment, keyed by investment id.
  Future<Map<int, List<int>>> getHoldersByInvestment() async {
    final rows = await database.query(
      'investment_holders',
      columns: ['investment_id', 'user_id'],
      orderBy: 'investment_id ASC, user_id ASC',
    );

    final holders = <int, List<int>>{};

    for (final row in rows) {
      holders
          .putIfAbsent(row['investment_id'] as int, () => [])
          .add(row['user_id'] as int);
    }

    return holders;
  }

  Future<int> insert(Investment investment, List<int> holderIds) {
    _validateHolders(holderIds);

    return database.transaction((txn) async {
      final id = await txn.insert(
        'investments',
        investment.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      await _replaceHolders(txn, id, holderIds);

      return id;
    });
  }

  Future<void> update(Investment investment, List<int> holderIds) async {
    final id = investment.id;

    if (id == null) {
      throw ArgumentError('Investment ID is required for update.');
    }

    _validateHolders(holderIds);

    await database.transaction((txn) async {
      final updated = await txn.update(
        'investments',
        investment.toMap(),
        where: 'id = ?',
        whereArgs: [id],
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      if (updated == 0) throw StateError('Investment not found.');

      await _replaceHolders(txn, id, holderIds);
    });
  }

  Future<void> updateStatus(int id, InvestmentStatus status) async {
    final updated = await database.update(
      'investments',
      {
        'status': status.databaseValue,
        'updated_at': DateTimeService.timestamp(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    if (updated == 0) throw StateError('Investment not found.');
  }

  /// Records a new PPF or EPF balance.
  Future<void> updateValue(int id, int value, DateTime asOf) async {
    final updated = await database.update(
      'investments',
      {
        'current_value': value,
        'value_as_of': DateTimeService.store(DateTimeService.dateOnly(asOf)),
        'updated_at': DateTimeService.timestamp(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    if (updated == 0) throw StateError('Investment not found.');
  }

  /// Marks the due premium paid by moving the next premium date one period
  /// on.
  Future<void> markPremiumPaid(int id) async {
    final policy = await getById(id);

    if (policy == null) throw StateError('Investment not found.');

    final next = policy.nextPremiumDate;

    if (next == null) {
      throw StateError('This policy has no premium date to move on from.');
    }

    await database.update(
      'investments',
      {
        'next_premium_date': DateTimeService.store(
          InvestmentValue.advancePremium(policy, next),
        ),
        'updated_at': DateTimeService.timestamp(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    await database.transaction((txn) async {
      await txn.delete(
        'investment_holders',
        where: 'investment_id = ?',
        whereArgs: [id],
      );

      final deleted = await txn.delete(
        'investments',
        where: 'id = ?',
        whereArgs: [id],
      );

      if (deleted == 0) throw StateError('Investment not found.');
    });
  }

  // ---------------------------------------------------------
  // METAL RATES
  // ---------------------------------------------------------

  /// Kept in the database, not app preferences, so a backup carries them.
  Future<MetalRates> getMetalRates() async {
    final rows = await database.query(
      'app_settings',
      where: 'key IN (?, ?, ?)',
      whereArgs: [_goldRateKey, _silverRateKey, _ratesUpdatedKey],
    );

    final values = {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };

    return MetalRates(
      goldPerGram: int.tryParse(values[_goldRateKey] ?? ''),
      silverPerGram: int.tryParse(values[_silverRateKey] ?? ''),
      updatedOn: DateTimeService.parse(values[_ratesUpdatedKey]),
    );
  }

  Future<void> setMetalRates({int? goldPerGram, int? silverPerGram}) async {
    await database.transaction((txn) async {
      Future<void> put(String key, int? value) async {
        if (value == null) {
          await txn.delete('app_settings', where: 'key = ?', whereArgs: [key]);
        } else {
          await txn.insert(
            'app_settings',
            {'key': key, 'value': '$value'},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      await put(_goldRateKey, goldPerGram);
      await put(_silverRateKey, silverPerGram);
      await txn.insert(
        'app_settings',
        {'key': _ratesUpdatedKey, 'value': DateTimeService.storeToday()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> _replaceHolders(
    Transaction txn,
    int investmentId,
    List<int> holderIds,
  ) async {
    await txn.delete(
      'investment_holders',
      where: 'investment_id = ?',
      whereArgs: [investmentId],
    );

    for (final userId in holderIds) {
      await txn.insert(
        'investment_holders',
        {'investment_id': investmentId, 'user_id': userId},
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
  }

  void _validateHolders(List<int> holderIds) {
    if (holderIds.isEmpty) {
      throw ArgumentError('At least one holder is required.');
    }

    if (holderIds.toSet().length != holderIds.length) {
      throw ArgumentError('Duplicate holders are not allowed.');
    }
  }
}
