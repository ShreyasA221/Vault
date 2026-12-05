import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'database_service.dart';

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  final service = DatabaseService();

  ref.onDispose(service.close);

  return service;
});

/// The open database.
///
/// Invalidating this provider closes nothing on its own, but it does rebuild
/// every repository and feature provider that depends on it. A restore closes
/// the database first, then invalidates this provider so the new file is
/// opened. See `BackupsNotifier.restore`.
final databaseProvider = FutureProvider<Database>((ref) async {
  final service = ref.watch(databaseServiceProvider);

  return service.database;
});
