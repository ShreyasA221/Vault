
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/services/date_time_service.dart';
import '../../models/recurring_deposit.dart';

class RecurringDepositRepository {
  final Database database;

  RecurringDepositRepository(this.database);

  Future<List<RecurringDeposit>> getAllRecurringDeposits({
    bool activeOnly = false,
  }) async {
    final rows = await database.query(
      'recurring_deposits',
      where: activeOnly ? 'status = ?' : null,
      whereArgs: activeOnly
          ? [RecurringDepositStatus.active.databaseValue]
          : null,
      orderBy: 'maturity_date ASC, rd_name COLLATE NOCASE ASC',
    );

    return rows.map(RecurringDeposit.fromMap).toList();
  }

  Future<RecurringDeposit?> getRecurringDepositById(int id) async {
    final rows = await database.query(
      'recurring_deposits',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    return RecurringDeposit.fromMap(rows.first);
  }

  Future<List<int>> getHolderIds(int rdId) async {
    final rows = await database.query(
      'rd_holders',
      columns: ['user_id'],
      where: 'rd_id = ?',
      whereArgs: [rdId],
      orderBy: 'user_id ASC',
    );

    return rows.map((row) => row['user_id'] as int).toList();
  }

  /// Holder ids for every deposit, keyed by deposit id.
  Future<Map<int, List<int>>> getHoldersByDeposit() async {
    final rows = await database.query(
      'rd_holders',
      columns: ['rd_id', 'user_id'],
      orderBy: 'rd_id ASC, user_id ASC',
    );

    final holders = <int, List<int>>{};

    for (final row in rows) {
      holders
          .putIfAbsent(row['rd_id'] as int, () => [])
          .add(row['user_id'] as int);
    }

    return holders;
  }

  /// Total paid into each deposit so far, keyed by deposit id.
  ///
  /// This is what an RD is actually worth today, as opposed to what it will
  /// be worth at maturity.
  Future<Map<int, int>> getPaidTotals() async {
    final rows = await database.rawQuery(
      '''
      SELECT rd_id, SUM(amount_paid) AS paid
      FROM rd_installments
      WHERE status = ?
      GROUP BY rd_id
      ''',
      [RDInstallmentStatus.paid.databaseValue],
    );

    return {
      for (final row in rows)
        row['rd_id'] as int: (row['paid'] as int?) ?? 0,
    };
  }

  Future<int> insertRecurringDeposit(
    RecurringDeposit deposit,
    List<int> holderIds,
  ) async {
    _validateHolders(holderIds);

    return database.transaction((txn) async {
      final id = await txn.insert(
        'recurring_deposits',
        deposit.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      await _replaceHolders(txn, id, holderIds);

      await _generateInstallments(txn, deposit.copyWithId(id));

      return id;
    });
  }

  Future<void> updateRecurringDeposit(
    RecurringDeposit deposit,
    List<int> holderIds,
  ) async {
    if (deposit.id == null) {
      throw ArgumentError('Recurring deposit ID is required for update.');
    }

    _validateHolders(holderIds);

    await database.transaction((txn) async {
      final existingRows = await txn.query(
        'recurring_deposits',
        where: 'id = ?',
        whereArgs: [deposit.id],
        limit: 1,
      );

      if (existingRows.isEmpty) {
        throw StateError('Recurring deposit not found.');
      }

      final existing = RecurringDeposit.fromMap(existingRows.first);

      final scheduleChanged =
          existing.monthlyInstallment != deposit.monthlyInstallment ||
          !DateTimeService.isSameDate(
            existing.startDate,
            deposit.startDate,
          ) ||
          !DateTimeService.isSameDate(
            existing.maturityDate,
            deposit.maturityDate,
          ) ||
          existing.installmentDay != deposit.installmentDay;

      if (scheduleChanged) {
        final paidRows = await txn.query(
          'rd_installments',
          columns: ['id'],
          where: 'rd_id = ? AND status = ?',
          whereArgs: [
            deposit.id,
            RDInstallmentStatus.paid.databaseValue,
          ],
          limit: 1,
        );

        if (paidRows.isNotEmpty) {
          throw StateError(
            'The installment schedule cannot be changed '
            'after an installment has been paid.',
          );
        }
      }

      final updated = await txn.update(
        'recurring_deposits',
        deposit.toMap(),
        where: 'id = ?',
        whereArgs: [deposit.id],
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      if (updated == 0) {
        throw StateError('Recurring deposit not found.');
      }

      await _replaceHolders(txn, deposit.id!, holderIds);

      if (scheduleChanged) {
        await txn.delete(
          'rd_installments',
          where: 'rd_id = ?',
          whereArgs: [deposit.id],
        );

        await _generateInstallments(txn, deposit);
      }
    });
  }

  Future<List<RDInstallment>> getInstallments(int rdId) async {
    final rows = await database.query(
      'rd_installments',
      where: 'rd_id = ?',
      whereArgs: [rdId],
      orderBy: 'due_date ASC',
    );

    return rows.map(RDInstallment.fromMap).toList();
  }

  Future<void> markInstallmentPaid(int installmentId) async {
    final now = DateTimeService.timestamp();

    final updated = await database.rawUpdate(
      '''
      UPDATE rd_installments
      SET
        amount_paid = amount_due,
        paid_date = ?,
        status = ?,
        updated_at = ?
      WHERE id = ?
      ''',
      [
        now,
        RDInstallmentStatus.paid.databaseValue,
        now,
        installmentId,
      ],
    );

    if (updated == 0) {
      throw StateError('RD installment not found.');
    }
  }

  Future<void> markInstallmentPending(int installmentId) async {
    final now = DateTimeService.timestamp();

    final updated = await database.update(
      'rd_installments',
      {
        'amount_paid': 0,
        'paid_date': null,
        'status': RDInstallmentStatus.pending.databaseValue,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [installmentId],
    );

    if (updated == 0) {
      throw StateError('RD installment not found.');
    }
  }

  Future<void> updateStatus(
    int rdId,
    RecurringDepositStatus status,
  ) async {
    final updated = await database.update(
      'recurring_deposits',
      {
        'status': status.databaseValue,
        'updated_at': DateTimeService.timestamp(),
      },
      where: 'id = ?',
      whereArgs: [rdId],
    );

    if (updated == 0) {
      throw StateError('Recurring deposit not found.');
    }
  }

  Future<void> deleteRecurringDeposit(int rdId) async {
    await database.transaction((txn) async {
      await txn.delete(
        'rd_installments',
        where: 'rd_id = ?',
        whereArgs: [rdId],
      );

      await txn.delete(
        'rd_holders',
        where: 'rd_id = ?',
        whereArgs: [rdId],
      );

      final deleted = await txn.delete(
        'recurring_deposits',
        where: 'id = ?',
        whereArgs: [rdId],
      );

      if (deleted == 0) {
        throw StateError('Recurring deposit not found.');
      }
    });
  }

  Future<void> _generateInstallments(
    Transaction txn,
    RecurringDeposit deposit,
  ) async {
    final start = deposit.startDate;
    final maturity = deposit.maturityDate;

    var year = start.year;
    var month = start.month;

    final installmentDay = deposit.installmentDay ?? start.day;
    final startDate = DateTimeService.dateOnly(start);
    final now = DateTimeService.timestamp();

    while (year < maturity.year ||
        (year == maturity.year && month <= maturity.month)) {
      // Rolls a "due on the 31st" schedule onto shorter months.
      var dueDate = DateTimeService.dateInMonth(year, month, installmentDay);

      // The first installment cannot be due before the RD starts.
      if (year == start.year &&
          month == start.month &&
          dueDate.isBefore(startDate)) {
        dueDate = startDate;
      }

      final installmentMonth = DateTimeService.monthKey(year, month);

      await txn.insert(
        'rd_installments',
        {
          'rd_id': deposit.id,
          'installment_month': installmentMonth,
          'due_date': DateTimeService.store(dueDate),
          'amount_due': deposit.monthlyInstallment,
          'amount_paid': 0,
          'paid_date': null,
          'status': RDInstallmentStatus.pending.databaseValue,
          'notes': null,
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      month++;

      if (month > 12) {
        month = 1;
        year++;
      }
    }
  }

  Future<void> _replaceHolders(
    Transaction txn,
    int rdId,
    List<int> holderIds,
  ) async {
    await txn.delete(
      'rd_holders',
      where: 'rd_id = ?',
      whereArgs: [rdId],
    );

    for (final userId in holderIds) {
      await txn.insert(
        'rd_holders',
        {
          'rd_id': rdId,
          'user_id': userId,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
  }

  void _validateHolders(List<int> holderIds) {
    if (holderIds.isEmpty) {
      throw ArgumentError(
        'At least one recurring deposit holder is required.',
      );
    }

    if (holderIds.toSet().length != holderIds.length) {
      throw ArgumentError(
        'Duplicate recurring deposit holders are not allowed.',
      );
    }
  }

}
