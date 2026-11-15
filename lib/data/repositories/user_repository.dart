
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../models/app_user.dart';
import '../../app/services/logger_service.dart';
import '../../app/services/date_time_service.dart';

class UserRepository {
  final Database _db;

  UserRepository(this._db);

  // Fetch all users
  Future<List<AppUser>> getUsers() async {
    LoggerService.info('Fetching users');

    final result = await _db.query(
      'app_users',
      orderBy: 'name COLLATE NOCASE',
    );

    final users = result.map((row) {
      return AppUser(
        id: row['id'] as int,
        name: row['name'] as String,
      );
    }).toList();

    LoggerService.info('Fetched ${users.length} users');

    return users;
  }

  // Insert a new user
  Future<int> insertUser(AppUser user) async {
  final id = await _db.insert(
    'app_users',
    {
      'name': user.name,
      'created_at': DateTimeService.timestamp(),
    },
  );

  LoggerService.info('User inserted: ${user.name} (ID: $id)');

  return id;
}

  // Update an existing user
  Future<int> updateUser(AppUser user) async {
    final count = await _db.update(
      'app_users',
      {
        'name': user.name,
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );

    LoggerService.info('User updated: ${user.name} (ID: ${user.id})');

    return count;
  }

  // Delete a user
  Future<int> deleteUser(int id) async {
    final count = await _db.delete(
      'app_users',
      where: 'id = ?',
      whereArgs: [id],
    );

    LoggerService.info('User deleted: ID $id');

    return count;
  }
}
