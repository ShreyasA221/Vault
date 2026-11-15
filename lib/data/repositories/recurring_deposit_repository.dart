
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
          !_sameDate(existing.startDate, deposit.startDate) ||
          !_sameDate(existing.maturityDate, deposit.maturityDate) ||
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
    final now = DateTime.now().toIso8601String();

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
    final now = DateTime.now().toIso8601String();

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
        'updated_at': DateTime.now().toIso8601String(),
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
    final now = DateTime.now().toIso8601String();

    while (year < maturity.year ||
        (year == maturity.year && month <= maturity.month)) {
      final lastDay = DateTime(year, month + 1, 0).day;
      final day = installmentDay.clamp(1, lastDay);

      var dueDate = DateTime(year, month, day);

      // The first installment cannot be due before the RD starts.
      if (year == start.year &&
          month == start.month &&
          dueDate.isBefore(DateTime(start.year, start.month, start.day))) {
        dueDate = DateTime(start.year, start.month, start.day);
      }

      final installmentMonth =
          '${year.toString().padLeft(4, '0')}-'
          '${month.toString().padLeft(2, '0')}';

      await txn.insert(
        'rd_installments',
        {
          'rd_id': deposit.id,
          'installment_month': installmentMonth,
          'due_date': dueDate.toIso8601String(),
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

  bool _sameDate(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day;
  }
}
