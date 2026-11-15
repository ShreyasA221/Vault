
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/user_repository.dart';
import '../../../database/database_provider.dart';
import '../../../models/app_user.dart';

// Repository
final userRepositoryProvider = FutureProvider<UserRepository>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return UserRepository(db);
});

// User state and operations
final usersProvider =
    AsyncNotifierProvider<UsersNotifier, List<AppUser>>(
  UsersNotifier.new,
);


class UsersNotifier extends AsyncNotifier<List<AppUser>> {
  late UserRepository _repository;

  @override
  Future<List<AppUser>> build() async {
    _repository = await ref.watch(userRepositoryProvider.future);
    return _repository.getUsers();
  }

  Future<void> addUser(String name) async {
    await _repository.insertUser(
      AppUser(id: 0, name: name),
    );

    await _refreshUsers();
  }

  Future<void> updateUser(AppUser user) async {
    await _repository.updateUser(user);

    await _refreshUsers();
  }

  Future<void> deleteUser(int id) async {
    await _repository.deleteUser(id);

    await _refreshUsers();
  }

  Future<void> _refreshUsers() async {
    state = AsyncData(await _repository.getUsers());
  }
}

