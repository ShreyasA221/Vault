
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/services/date_time_service.dart';
import '../../models/savings_account.dart';

class SavingsAccountRepository {
  final Database database;

  SavingsAccountRepository(this.database);

  // ---------------------------------------------------------
  // READ
  // ---------------------------------------------------------

  Future<List<SavingsAccount>> getAllAccounts({
    bool activeOnly = false,
  }) async {
    final result = await database.query(
      'savings_accounts',
      where: activeOnly ? 'status = ?' : null,
      whereArgs: activeOnly
          ? [SavingsAccountStatus.active.databaseValue]
          : null,
      orderBy: 'account_name COLLATE NOCASE ASC',
    );

    return result.map(SavingsAccount.fromMap).toList();
  }

  Future<SavingsAccount?> getAccountById(int id) async {
    final result = await database.query(
      'savings_accounts',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return SavingsAccount.fromMap(result.first);
  }

  Future<List<int>> getAccountHolderIds(int accountId) async {
    final result = await database.query(
      'savings_account_holders',
      columns: ['user_id'],
      where: 'savings_account_id = ?',
      whereArgs: [accountId],
      orderBy: 'user_id ASC',
    );

    return result.map((row) => row['user_id'] as int).toList();
  }

  /// Holder ids for every account, keyed by account id.
  ///
  /// One query instead of one per account, for callers that need to filter
  /// accounts by who holds them.
  Future<Map<int, List<int>>> getHoldersByAccount() async {
    final rows = await database.query(
      'savings_account_holders',
      columns: ['savings_account_id', 'user_id'],
      orderBy: 'savings_account_id ASC, user_id ASC',
    );

    final holders = <int, List<int>>{};

    for (final row in rows) {
      final accountId = row['savings_account_id'] as int;

      holders.putIfAbsent(accountId, () => []).add(row['user_id'] as int);
    }

    return holders;
  }

  // ---------------------------------------------------------
  // CREATE
  // ---------------------------------------------------------

  Future<int> insertAccount(
    SavingsAccount account,
    List<int> holderIds,
  ) async {
    _validateHolders(holderIds);

    return database.transaction((txn) async {
      final accountId = await txn.insert(
        'savings_accounts',
        account.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      await _replaceHolders(txn, accountId, holderIds);

      return accountId;
    });
  }

  // ---------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------

  Future<int> updateAccount(
    SavingsAccount account,
    List<int> holderIds,
  ) async {
    if (account.id == null) {
      throw ArgumentError('Account ID is required for updating');
    }

    _validateHolders(holderIds);

    return database.transaction((txn) async {
      final updated = await txn.update(
        'savings_accounts',
        account.toMap(),
        where: 'id = ?',
        whereArgs: [account.id],
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      if (updated == 0) {
        throw Exception('Savings account not found');
      }

      await _replaceHolders(txn, account.id!, holderIds);

      return updated;
    });
  }

  // ---------------------------------------------------------
  // ACCOUNT HOLDERS
  // ---------------------------------------------------------

  void _validateHolders(List<int> holderIds) {
    if (holderIds.isEmpty) {
      throw ArgumentError(
        'At least one account holder is required',
      );
    }

    if (holderIds.toSet().length != holderIds.length) {
      throw ArgumentError(
        'Duplicate account holders are not allowed',
      );
    }
  }

  Future<void> _replaceHolders(
    Transaction txn,
    int accountId,
    List<int> holderIds,
  ) async {
    await txn.delete(
      'savings_account_holders',
      where: 'savings_account_id = ?',
      whereArgs: [accountId],
    );

    for (final userId in holderIds) {
      await txn.insert(
        'savings_account_holders',
        {
          'savings_account_id': accountId,
          'user_id': userId,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
  }

  // ---------------------------------------------------------
  // CLOSE ACCOUNT
  // ---------------------------------------------------------

  Future<int> closeAccount(int accountId) async {
    return database.update(
      'savings_accounts',
      {
        'status': SavingsAccountStatus.closed.databaseValue,
        // A closing date, to match how opened_on is captured.
        'closed_on': DateTimeService.storeToday(),
        'updated_at': DateTimeService.timestamp(),
      },
      where: 'id = ? AND status = ?',
      whereArgs: [accountId, SavingsAccountStatus.active.databaseValue],
    );
  }

  // ---------------------------------------------------------
  // DELETE
  // ---------------------------------------------------------

  /// Deletes an account and the balances recorded against it.
  ///
  /// Both happen in one transaction: account_balance_history holds a
  /// RESTRICT foreign key, so the history has to go first, and if the
  /// account itself cannot be deleted - a deposit still links to it - the
  /// whole thing rolls back rather than losing the history.
  Future<int> deleteAccount(int accountId) async {
    return database.transaction((txn) async {
      await txn.delete(
        'account_balance_history',
        where: 'savings_account_id = ?',
        whereArgs: [accountId],
      );

      return txn.delete(
        'savings_accounts',
        where: 'id = ?',
        whereArgs: [accountId],
      );
    });
  }
}
