
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/services/date_time_service.dart';
import '../../models/fixed_deposit.dart';

class FixedDepositRepository {
  final Database database;

  FixedDepositRepository(this.database);

  Future<List<FixedDeposit>> getAllFixedDeposits({
    bool activeOnly = false,
  }) async {
    final rows = await database.query(
      'fixed_deposits',
      where: activeOnly ? 'status = ?' : null,
      whereArgs: activeOnly
          ? [FixedDepositStatus.active.databaseValue]
          : null,
      orderBy: 'maturity_date ASC, fd_name COLLATE NOCASE ASC',
    );

    return rows.map(FixedDeposit.fromMap).toList();
  }

  Future<FixedDeposit?> getFixedDepositById(int id) async {
    final rows = await database.query(
      'fixed_deposits',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    return FixedDeposit.fromMap(rows.first);
  }

  Future<List<int>> getHolderIds(int fdId) async {
    final rows = await database.query(
      'fd_holders',
      columns: ['user_id'],
      where: 'fd_id = ?',
      whereArgs: [fdId],
      orderBy: 'user_id ASC',
    );

    return rows.map((row) => row['user_id'] as int).toList();
  }

  /// Holder ids for every deposit, keyed by deposit id.
  Future<Map<int, List<int>>> getHoldersByDeposit() async {
    final rows = await database.query(
      'fd_holders',
      columns: ['fd_id', 'user_id'],
      orderBy: 'fd_id ASC, user_id ASC',
    );

    final holders = <int, List<int>>{};

    for (final row in rows) {
      holders
          .putIfAbsent(row['fd_id'] as int, () => [])
          .add(row['user_id'] as int);
    }

    return holders;
  }

  Future<int> insertFixedDeposit(
    FixedDeposit deposit,
    List<int> holderIds,
  ) async {
    _validateHolders(holderIds);

    return database.transaction((txn) async {
      final id = await txn.insert(
        'fixed_deposits',
        deposit.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      await _replaceHolders(txn, id, holderIds);

      return id;
    });
  }

  Future<void> updateFixedDeposit(
    FixedDeposit deposit,
    List<int> holderIds,
  ) async {
    if (deposit.id == null) {
      throw ArgumentError('Fixed deposit ID is required for update.');
    }

    _validateHolders(holderIds);

    await database.transaction((txn) async {
      final updated = await txn.update(
        'fixed_deposits',
        deposit.toMap(),
        where: 'id = ?',
        whereArgs: [deposit.id],
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      if (updated == 0) {
        throw StateError('Fixed deposit not found.');
      }

      await _replaceHolders(txn, deposit.id!, holderIds);
    });
  }

  /// Changes an FD's status.
  ///
  /// A premature closure records [closedOn] (today by default) so interest
  /// stops accruing on that day. Any other status clears it.
  Future<void> updateStatus(
    int fdId,
    FixedDepositStatus status, {
    DateTime? closedOn,
  }) async {
    final isEarlyClosure = status == FixedDepositStatus.prematurelyClosed;

    final updated = await database.update(
      'fixed_deposits',
      {
        'status': status.databaseValue,
        'closed_on': isEarlyClosure
            ? DateTimeService.store(
                DateTimeService.dateOnly(closedOn ?? DateTimeService.today()),
              )
            : null,
        'updated_at': DateTimeService.timestamp(),
      },
      where: 'id = ?',
      whereArgs: [fdId],
    );

    if (updated == 0) {
      throw StateError('Fixed deposit not found.');
    }
  }

  Future<void> deleteFixedDeposit(int fdId) async {
    await database.transaction((txn) async {
      await txn.delete(
        'fd_holders',
        where: 'fd_id = ?',
        whereArgs: [fdId],
      );

      final deleted = await txn.delete(
        'fixed_deposits',
        where: 'id = ?',
        whereArgs: [fdId],
      );

      if (deleted == 0) {
        throw StateError('Fixed deposit not found.');
      }
    });
  }

  void _validateHolders(List<int> holderIds) {
    if (holderIds.isEmpty) {
      throw ArgumentError(
        'At least one fixed deposit holder is required.',
      );
    }

    if (holderIds.toSet().length != holderIds.length) {
      throw ArgumentError('Duplicate fixed deposit holders are not allowed.');
    }
  }

  Future<void> _replaceHolders(
    Transaction txn,
    int fdId,
    List<int> holderIds,
  ) async {
    await txn.delete(
      'fd_holders',
      where: 'fd_id = ?',
      whereArgs: [fdId],
    );

    for (final userId in holderIds) {
      await txn.insert(
        'fd_holders',
        {
          'fd_id': fdId,
          'user_id': userId,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
  }
}
