
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/backup_service.dart';
import '../../app/services/vault_paths.dart';
import '../../database/database_provider.dart';
import '../../models/backup_entry.dart';

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  final databasePath = await VaultPaths.databaseFile();
  final backupDirectory = await VaultPaths.backupDirectory();

  return BackupService(
    databasePath: databasePath,
    backupDirectoryPath: backupDirectory.path,
  );
});

final backupsProvider =
    AsyncNotifierProvider<BackupsNotifier, List<BackupEntry>>(
  BackupsNotifier.new,
);

class BackupsNotifier extends AsyncNotifier<List<BackupEntry>> {
  @override
  Future<List<BackupEntry>> build() async {
    final service = await ref.watch(backupServiceProvider.future);

    // Opening the database is what runs the automatic launch backup, so this
    // is read first to make sure the listing below includes it. It is read
    // rather than watched so that restoring cannot dispose this notifier
    // while it is part way through its own work.
    await ref.read(databaseProvider.future);

    return service.listBackups();
  }

  /// Backs up the database on demand.
  Future<void> createBackup() async {
    final service = await ref.read(backupServiceProvider.future);

    await service.createBackup(kind: BackupKind.manual);
    await _refresh();
  }

  /// Replaces the live database with [entry].
  ///
  /// The database is closed, the file is swapped, and every provider that
  /// reads the database is rebuilt against the restored data.
  Future<void> restore(BackupEntry entry) async {
    final service = await ref.read(backupServiceProvider.future);

    state = const AsyncLoading();

    await ref.read(databaseServiceProvider).close();
    await service.restore(entry);

    ref.invalidate(databaseProvider);

    // Reopen eagerly so a failure surfaces here rather than inside a widget.
    await ref.read(databaseProvider.future);

    await _refresh();
  }

  Future<void> delete(BackupEntry entry) async {
    final service = await ref.read(backupServiceProvider.future);

    await service.delete(entry);
    await _refresh();
  }

  Future<void> _refresh() async {
    final service = await ref.read(backupServiceProvider.future);

    state = await AsyncValue.guard(service.listBackups);
  }
}
