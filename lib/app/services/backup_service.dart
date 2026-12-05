
import 'dart:io';

import 'package:path/path.dart';

import '../../models/backup_entry.dart';
import 'date_time_service.dart';
import 'logger_service.dart';

/// Copies the Vault database to a rotating set of backup files, and restores
/// the database from one of them.
///
/// The service only ever copies files. It never opens the database, so every
/// call must be made while the database is closed — see
/// `DatabaseService.database` for the launch backup and
/// `BackupsNotifier.restore` for the restore path.
class BackupService {
  /// How many backups are kept. The oldest are deleted beyond this count.
  static const int maxBackups = 5;

  /// An automatic backup is taken at most once per calendar day, so that five
  /// slots cover five days of history instead of five launches in one evening.
  static const bool throttleLaunchBackupToOncePerDay = true;

  static const String _filePrefix = 'vault';
  static const String _fileExtension = '.db';

  final String databasePath;
  final String backupDirectoryPath;

  const BackupService({
    required this.databasePath,
    required this.backupDirectoryPath,
  });

  // ---------------------------------------------------------
  // READ
  // ---------------------------------------------------------

  /// All backups, newest first.
  Future<List<BackupEntry>> listBackups() async {
    final directory = Directory(backupDirectoryPath);

    if (!await directory.exists()) return const [];

    final entries = <BackupEntry>[];

    await for (final item in directory.list(followLinks: false)) {
      if (item is! File) continue;
      if (extension(item.path) != _fileExtension) continue;

      final entry = await _describe(item);

      if (entry != null) entries.add(entry);
    }

    entries.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);

      // Timestamps only reach second precision, so the sequence suffix in the
      // file name decides the order within a second.
      return byDate != 0 ? byDate : b.fileName.compareTo(a.fileName);
    });

    return entries;
  }

  /// Total bytes used by all backups.
  Future<int> totalSizeInBytes() async {
    final backups = await listBackups();

    return backups.fold<int>(0, (total, entry) => total + entry.sizeInBytes);
  }

  // ---------------------------------------------------------
  // CREATE
  // ---------------------------------------------------------

  /// Backs up the database, then prunes older backups beyond [maxBackups].
  ///
  /// Returns null when there is no database to copy yet.
  Future<BackupEntry?> createBackup({
    BackupKind kind = BackupKind.manual,
  }) async {
    final source = File(databasePath);

    if (!await source.exists()) {
      LoggerService.info('No database to back up yet');
      return null;
    }

    final directory = Directory(backupDirectoryPath);

    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    final target = await _freeFileFor(kind, DateTimeService.now());

    await source.copy(target.path);

    LoggerService.info('Backup created: ${basename(target.path)}');

    await prune();

    return _describe(target);
  }

  /// The automatic backup taken when the app starts.
  ///
  /// Skips silently when a backup already exists for today, and never throws —
  /// a failed backup must not stop the app from opening.
  Future<BackupEntry?> runLaunchBackup() async {
    try {
      if (throttleLaunchBackupToOncePerDay && await _hasBackupFromToday()) {
        LoggerService.info('Launch backup skipped: already backed up today');
        return null;
      }

      return await createBackup(kind: BackupKind.launch);
    } catch (e, stackTrace) {
      LoggerService.error('Launch backup failed', e, stackTrace);
      return null;
    }
  }

  // ---------------------------------------------------------
  // RESTORE
  // ---------------------------------------------------------

  /// Replaces the database with [entry].
  ///
  /// The current database is copied to a [BackupKind.preRestore] backup first,
  /// which is returned so the caller can offer an undo. The database must be
  /// closed before this is called.
  Future<BackupEntry?> restore(BackupEntry entry) async {
    final source = File(entry.path);

    if (!await source.exists()) {
      throw FileSystemException('Backup file is missing', entry.path);
    }

    final safetyCopy = await createBackup(kind: BackupKind.preRestore);

    // A stale write-ahead log would be replayed over the restored file.
    await _deleteSidecarFiles();

    await source.copy(databasePath);

    LoggerService.info('Database restored from ${entry.fileName}');

    return safetyCopy;
  }

  // ---------------------------------------------------------
  // DELETE
  // ---------------------------------------------------------

  Future<void> delete(BackupEntry entry) async {
    final file = File(entry.path);

    if (await file.exists()) {
      await file.delete();
      LoggerService.info('Backup deleted: ${entry.fileName}');
    }
  }

  /// Deletes the oldest backups beyond [maxBackups]. Returns how many went.
  Future<int> prune() async {
    final backups = await listBackups();

    if (backups.length <= maxBackups) return 0;

    final expired = backups.sublist(maxBackups);

    for (final entry in expired) {
      await delete(entry);
    }

    LoggerService.info('Pruned ${expired.length} old backup(s)');

    return expired.length;
  }

  // ---------------------------------------------------------
  // INTERNALS
  // ---------------------------------------------------------

  /// Matches `vault_<kind>_<yyyy-MM-dd_HH-mm-ss>` with an optional `-2`
  /// style suffix. The timestamp itself contains an underscore, so the name
  /// cannot simply be split on one.
  static final RegExp _fileNamePattern = RegExp(
    '^${_filePrefix}_([a-z]+)_'
    r'(\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2})(?:-(\d+))?$',
  );

  static String _buildFileName(
    BackupKind kind,
    DateTime createdAt, [
    int sequence = 1,
  ]) {
    final suffix = sequence > 1 ? '-$sequence' : '';

    return '${_filePrefix}_${kind.fileLabel}_'
        '${DateTimeService.fileStamp(createdAt)}$suffix$_fileExtension';
  }

  /// Picks a file name that is not taken yet.
  ///
  /// Timestamps are only accurate to the second, so two backups made in quick
  /// succession would otherwise overwrite one another. That matters most for
  /// the copy taken just before a restore.
  Future<File> _freeFileFor(BackupKind kind, DateTime createdAt) async {
    for (var sequence = 1; sequence < 1000; sequence++) {
      final candidate = File(
        join(backupDirectoryPath, _buildFileName(kind, createdAt, sequence)),
      );

      if (!await candidate.exists()) return candidate;
    }

    throw FileSystemException(
      'Could not find a free backup file name',
      backupDirectoryPath,
    );
  }

  Future<bool> _hasBackupFromToday() async {
    final backups = await listBackups();
    final today = DateTimeService.today();

    return backups.any(
      (entry) => DateTimeService.isSameDate(entry.createdAt, today),
    );
  }

  Future<void> _deleteSidecarFiles() async {
    for (final suffix in const ['-wal', '-shm', '-journal']) {
      final sidecar = File('$databasePath$suffix');

      if (await sidecar.exists()) {
        await sidecar.delete();
      }
    }
  }

  /// Reads a backup file's metadata, preferring the timestamp encoded in the
  /// file name and falling back to the file's modified time.
  Future<BackupEntry?> _describe(File file) async {
    final stat = await file.stat();
    final match = _fileNamePattern.firstMatch(
      basenameWithoutExtension(file.path),
    );

    var kind = BackupKind.manual;
    DateTime? createdAt;

    if (match != null) {
      kind = BackupKind.fromFileLabel(match.group(1)!);
      createdAt = DateTimeService.parseFileStamp(match.group(2)!);
    }

    return BackupEntry(
      path: file.path,
      fileName: basename(file.path),
      createdAt: createdAt ?? stat.modified,
      sizeInBytes: stat.size,
      kind: kind,
    );
  }
}
