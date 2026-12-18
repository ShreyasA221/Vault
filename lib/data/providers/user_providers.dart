
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../models/app_user.dart';
import '../repositories/user_repository.dart';

final userRepositoryProvider = FutureProvider<UserRepository>((ref) async {
  final database = await ref.watch(databaseProvider.future);

  return UserRepository(database);
});

final usersProvider = AsyncNotifierProvider<UsersNotifier, List<AppUser>>(
  UsersNotifier.new,
);

class UsersNotifier extends AsyncNotifier<List<AppUser>> {
  late UserRepository _repository;

  @override
  Future<List<AppUser>> build() async {
    _repository = await ref.watch(userRepositoryProvider.future);

    return _repository.getUsers();
  }

  /// Saves a new family member and returns their id.
  Future<int> addUser(String name) async {
    final id = await _repository.insertUser(AppUser(id: 0, name: name));
    await _refresh();
    return id;
  }

  Future<void> updateUser(AppUser user) async {
    await _repository.updateUser(user);
    await _refresh();
  }

  Future<void> deleteUser(int id) async {
    await _repository.deleteUser(id);
    await _refresh();
  }

  /// Re-reads the list, leaving the current data on screen while it loads.
  Future<void> _refresh() async {
    state = await AsyncValue.guard(_repository.getUsers);
  }
}
