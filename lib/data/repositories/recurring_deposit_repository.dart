
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/services/date_time_service.dart';
import '../../app/services/rd_schedule.dart';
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

  /// Paid count, missed count and next due installment for every deposit.
  Future<Map<int, RecurringDepositProgress>> getProgress() async {
    final today = DateTimeService.store(DateTimeService.today());
    final paid = RDInstallmentStatus.paid.databaseValue;

    final rows = await database.rawQuery(
      '''
      SELECT
        rd_id,
        COUNT(*) AS total,
        SUM(CASE WHEN status = ? THEN 1 ELSE 0 END) AS paid_count,
        SUM(CASE WHEN status = ? THEN amount_paid ELSE 0 END) AS paid_amount,
        SUM(CASE WHEN status != ? AND due_date < ? THEN 1 ELSE 0 END)
          AS missed_count,
        MIN(CASE WHEN status != ? THEN due_date END) AS next_due
      FROM rd_installments
      GROUP BY rd_id
      ''',
      [paid, paid, paid, today, paid],
    );

    final amounts = await database.rawQuery(
      '''
      SELECT rd_id, due_date, amount_due
      FROM rd_installments
      WHERE status != ?
      ORDER BY due_date ASC
      ''',
      [paid],
    );

    final nextAmount = <int, int>{};

    for (final row in amounts) {
      nextAmount.putIfAbsent(row['rd_id'] as int, () => row['amount_due'] as int);
    }

    return {
      for (final row in rows)
        row['rd_id'] as int: RecurringDepositProgress(
          totalCount: row['total'] as int,
          paidCount: (row['paid_count'] as int?) ?? 0,
          paidAmount: (row['paid_amount'] as int?) ?? 0,
          missedCount: (row['missed_count'] as int?) ?? 0,
          nextDueDate: DateTimeService.parse(row['next_due'] as String?),
          nextDueAmount: nextAmount[row['rd_id'] as int],
        ),
    };
  }

  /// Marks every past-due installment of an active auto-debit RD as paid on
  /// its due date, because the bank takes it without anyone doing anything.
  /// Installments the user marked as missed are left alone.
  ///
  /// Returns how many installments were settled.
  Future<int> settleAutoDebits() {
    return database.rawUpdate(
      '''
      UPDATE rd_installments
      SET
        amount_paid = amount_due,
        paid_date = due_date,
        status = ?,
        updated_at = ?
      WHERE status = ?
        AND missed = 0
        AND due_date <= ?
        AND rd_id IN (
          SELECT id FROM recurring_deposits
          WHERE auto_debit = 1 AND status = ?
        )
      ''',
      [
        RDInstallmentStatus.paid.databaseValue,
        DateTimeService.timestamp(),
        RDInstallmentStatus.pending.databaseValue,
        DateTimeService.store(DateTimeService.today()),
        RecurringDepositStatus.active.databaseValue,
      ],
    );
  }

  /// Unpaid installments that need a person: everything due up to [until]
  /// on active manual RDs, and auto-debit installments marked as missed.
  Future<List<DueInstallment>> getDueInstallments(DateTime until) async {
    final rows = await database.rawQuery(
      '''
      SELECT i.*
      FROM rd_installments i
      JOIN recurring_deposits d ON d.id = i.rd_id
      WHERE i.status = ?
        AND d.status = ?
        AND i.due_date <= ?
        AND (d.auto_debit = 0 OR i.missed = 1)
      ORDER BY i.due_date ASC
      ''',
      [
        RDInstallmentStatus.pending.databaseValue,
        RecurringDepositStatus.active.databaseValue,
        DateTimeService.store(DateTimeService.dateOnly(until)),
      ],
    );

    if (rows.isEmpty) return const [];

    final deposits = {
      for (final d in await getAllRecurringDeposits(activeOnly: true))
        d.id!: d,
    };

    return [
      for (final row in rows)
        if (deposits[row['rd_id'] as int] case final deposit?)
          DueInstallment(
            installment: RDInstallment.fromMap(row),
            deposit: deposit,
          ),
    ];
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

  /// Marks an installment paid on [paidOn], the day the money actually went
  /// in. Interest estimates count from this date, so it is not simply today.
  Future<void> markInstallmentPaid(int installmentId, DateTime paidOn) async {
    final now = DateTimeService.timestamp();

    final updated = await database.rawUpdate(
      '''
      UPDATE rd_installments
      SET
        amount_paid = amount_due,
        paid_date = ?,
        status = ?,
        missed = 0,
        updated_at = ?
      WHERE id = ?
      ''',
      [
        DateTimeService.store(DateTimeService.dateOnly(paidOn)),
        RDInstallmentStatus.paid.databaseValue,
        now,
        installmentId,
      ],
    );

    if (updated == 0) {
      throw StateError('RD installment not found.');
    }
  }

  /// Marks an installment unpaid. One already due is also flagged as
  /// missed, so an auto-debit RD does not settle it again on the next start.
  Future<void> markInstallmentPending(int installmentId) async {
    final updated = await database.rawUpdate(
      '''
      UPDATE rd_installments
      SET
        amount_paid = 0,
        paid_date = NULL,
        status = ?,
        missed = CASE WHEN due_date <= ? THEN 1 ELSE 0 END,
        updated_at = ?
      WHERE id = ?
      ''',
      [
        RDInstallmentStatus.pending.databaseValue,
        DateTimeService.store(DateTimeService.today()),
        DateTimeService.timestamp(),
        installmentId,
      ],
    );

    if (updated == 0) {
      throw StateError('RD installment not found.');
    }
  }

  /// Changes an RD's status.
  ///
  /// A premature closure records [closedOn] (today by default) so interest
  /// stops accruing on that day. Any other status clears it.
  Future<void> updateStatus(
    int rdId,
    RecurringDepositStatus status, {
    DateTime? closedOn,
  }) async {
    final isEarlyClosure =
        status == RecurringDepositStatus.prematurelyClosed;

    final updated = await database.update(
      'recurring_deposits',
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
    final now = DateTimeService.timestamp();

    final schedule = RecurringDepositSchedule.build(
      startDate: deposit.startDate,
      maturityDate: deposit.maturityDate,
      installmentDay: deposit.installmentDay,
    );

    for (final slot in schedule) {
      await txn.insert(
        'rd_installments',
        {
          'rd_id': deposit.id,
          'installment_month': slot.month,
          'due_date': DateTimeService.store(slot.dueDate),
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
