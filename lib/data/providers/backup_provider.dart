import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/backup_service.dart';
import '../../app/services/logger_service.dart';
import '../../app/services/vault_paths.dart';
import '../../database/database_provider.dart';
import '../../database/database_service.dart';
import '../../models/backup_entry.dart';

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  final databasePath = await VaultPaths.databaseFile();
  final backupDirectory = await VaultPaths.backupDirectory();

  return BackupService(
    databasePath: databasePath,
    backupDirectoryPath: backupDirectory.path,
    maxSchemaVersion: DatabaseService.databaseVersion,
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

  /// Backs up the database on demand, through the live connection.
  Future<void> createBackup() async {
    final service = await ref.read(backupServiceProvider.future);
    final database = await ref.read(databaseProvider.future);

    await service.createBackup(
      kind: BackupKind.manual,
      liveDatabase: database,
    );
    await _refresh();
  }

  /// Saves a copy of the database to [destinationPath], outside Vault's
  /// own folder.
  Future<void> exportTo(String destinationPath) async {
    final service = await ref.read(backupServiceProvider.future);
    final database = await ref.read(databaseProvider.future);

    await service.exportTo(destinationPath, liveDatabase: database);
  }

  /// Restores from a backup file anywhere on disk, such as an export on a
  /// USB stick. The file is copied into the backup folder first.
  Future<void> restoreFromFile(String sourcePath) async {
    final service = await ref.read(backupServiceProvider.future);
    final entry = await service.importFile(sourcePath);

    await restore(entry);
  }

  /// Replaces the live database with [entry].
  ///
  /// The backup is validated before anything is closed. Whatever happens
  /// after that, the database is reopened and this notifier leaves its
  /// loading state: if the restored file will not open, the pre-restore
  /// copy is put back.
  Future<void> restore(BackupEntry entry) async {
    final service = await ref.read(backupServiceProvider.future);

    // Refuse a bad file while the app is still fully working.
    await service.validate(entry.path);

    state = const AsyncLoading();

    BackupEntry? safetyCopy;

    try {
      await ref.read(databaseServiceProvider).close();
      safetyCopy = await service.restore(entry);
    } finally {
      try {
        await _reopen();
      } catch (e, stackTrace) {
        LoggerService.error('Restored database failed to open', e, stackTrace);

        if (safetyCopy != null) {
          await ref.read(databaseServiceProvider).close();
          await service.replaceDatabaseWith(safetyCopy.path);
          await _reopen();
        }

        await _refresh();
        rethrow;
      }

      await _refresh();
    }
  }

  Future<void> delete(BackupEntry entry) async {
    final service = await ref.read(backupServiceProvider.future);

    await service.delete(entry);
    await _refresh();
  }

  /// Rebuilds every provider that reads the database against the file now on
  /// disk, opening it eagerly so a failure surfaces here.
  Future<void> _reopen() async {
    ref.invalidate(databaseProvider);

    await ref.read(databaseProvider.future);
  }

  Future<void> _refresh() async {
    final service = await ref.read(backupServiceProvider.future);

    state = await AsyncValue.guard(service.listBackups);
  }
}
