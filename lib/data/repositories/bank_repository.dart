
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../models/app_bank.dart';

class BankRepository {
  final Database database;

  BankRepository(this.database);

  Future<List<Bank>> getAllBanks() async {
    final result = await database.query(
      'banks',
      orderBy: 'bank_name COLLATE NOCASE ASC, branch_name COLLATE NOCASE ASC',
    );

    return result.map((map) => Bank.fromMap(map)).toList();
  }

  Future<Bank?> getBankById(int id) async {
    final result = await database.query(
      'banks',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return Bank.fromMap(result.first);
  }

  Future<int> insertBank(Bank bank) async {
    return await database.insert(
      'banks',
      bank.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> updateBank(Bank bank) async {
    if (bank.id == null) {
      throw ArgumentError('Bank ID is required for updating');
    }

    return await database.update(
      'banks',
      bank.toMap(),
      where: 'id = ?',
      whereArgs: [bank.id],
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> deleteBank(int id) async {
    return await database.delete(
      'banks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<bool> isIfscInUse(
    String ifscCode, {
    int? excludeBankId,
  }) async {
    final result = await database.query(
      'banks',
      columns: ['id'],
      where: excludeBankId == null
          ? 'ifsc_code = ?'
          : 'ifsc_code = ? AND id != ?',
      whereArgs: excludeBankId == null
          ? [ifscCode.toUpperCase()]
          : [ifscCode.toUpperCase(), excludeBankId],
      limit: 1,
    );

    return result.isNotEmpty;
  }
}
