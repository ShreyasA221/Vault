
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
      whereArgs: activeOnly ? ['Active'] : null,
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
    final now = DateTime.now().toIso8601String();

    return database.update(
      'savings_accounts',
      {
        'status': 'Closed',
        'closed_on': now,
        'updated_at': now,
      },
      where: 'id = ? AND status = ?',
      whereArgs: [accountId, 'Active'],
    );
  }

  // ---------------------------------------------------------
  // DELETE
  // ---------------------------------------------------------

  Future<int> deleteAccount(int accountId) async {
    return database.delete(
      'savings_accounts',
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }
}
