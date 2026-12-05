import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/services/date_time_service.dart';
import '../../models/account_balance.dart';

class AccountBalanceRepository {
  final Database database;

  const AccountBalanceRepository(this.database);

  static const String _table = 'account_balance_history';

  /// The newest balance for every account, keyed by account id.
  ///
  /// One query for the whole dashboard, rather than one per account.
  Future<Map<int, AccountBalance>> getLatestBalances() async {
    final rows = await database.rawQuery('''
      SELECT history.*
      FROM $_table AS history
      JOIN (
        SELECT savings_account_id, MAX(month) AS latest_month
        FROM $_table
        GROUP BY savings_account_id
      ) AS latest
        ON history.savings_account_id = latest.savings_account_id
       AND history.month = latest.latest_month
    ''');

    return {
      for (final row in rows)
        row['savings_account_id'] as int: AccountBalance.fromMap(row),
    };
  }

  /// Every balance recorded for one account, newest month first.
  Future<List<AccountBalance>> getHistory(int savingsAccountId) async {
    final rows = await database.query(
      _table,
      where: 'savings_account_id = ?',
      whereArgs: [savingsAccountId],
      orderBy: 'month DESC',
    );

    return rows.map(AccountBalance.fromMap).toList();
  }

  /// Records [balance] for the given account and month.
  ///
  /// The table allows one row per account per month, so recording again
  /// within the same month updates that row rather than adding another.
  Future<void> recordBalance({
    required int savingsAccountId,
    required int balance,
    required String month,
    DateTime? recordedDate,
    String? notes,
  }) async {
    if (balance < 0) {
      throw ArgumentError('A balance cannot be negative.');
    }

    final now = DateTimeService.timestamp();

    final existing = await database.query(
      _table,
      columns: ['id'],
      where: 'savings_account_id = ? AND month = ?',
      whereArgs: [savingsAccountId, month],
      limit: 1,
    );

    final values = {
      'balance': balance,
      'recorded_date': DateTimeService.store(
        recordedDate ?? DateTimeService.today(),
      ),
      'notes': notes,
      'updated_at': now,
    };

    if (existing.isEmpty) {
      await database.insert(_table, {
        'savings_account_id': savingsAccountId,
        'month': month,
        ...values,
        'created_at': now,
      });

      return;
    }

    await database.update(
      _table,
      values,
      where: 'id = ?',
      whereArgs: [existing.first['id']],
    );
  }

  Future<void> deleteBalance(int id) async {
    await database.delete(_table, where: 'id = ?', whereArgs: [id]);
  }
}
