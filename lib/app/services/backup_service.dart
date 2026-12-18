import 'dart:io';

import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../models/backup_entry.dart';
import 'date_time_service.dart';
import 'logger_service.dart';

/// Thrown when a file offered for restore is not a usable Vault database.
class InvalidBackupException implements Exception {
  final String message;

  const InvalidBackupException(this.message);

  @override
  String toString() => message;
}

/// Copies the Vault database to a rotating set of backup files, and restores
/// the database from one of them.
///
/// Backups of a closed database are plain file copies. A backup taken while
/// the app is running is made with `VACUUM INTO` on the live connection
/// instead, which SQLite guarantees to be a consistent snapshot even if a
/// write is in flight.
///
/// Restoring must happen while the database is closed: see
/// `BackupsNotifier.restore`.
class BackupService {
  /// How many backups of each kind are kept. Kinds are counted separately,
  /// so pressing "Back up now" repeatedly can never push the daily automatic
  /// backups out, and a restore can never push out the backup it restores.
  static const Map<BackupKind, int> retention = {
    BackupKind.launch: 7,
    BackupKind.manual: 5,
    BackupKind.preRestore: 3,
  };

  /// How many daily automatic backups are kept, for the settings text.
  static int get maxBackups => retention[BackupKind.launch]!;

  /// An automatic backup is taken at most once per calendar day, so the
  /// automatic slots cover a week of history instead of a few launches.
  static const bool throttleLaunchBackupToOncePerDay = true;

  /// The newest schema version this build can open. A backup from a newer
  /// version of Vault is refused rather than silently downgraded.
  final int maxSchemaVersion;

  /// Tables every Vault database has, used to recognise one.
  static const List<String> _requiredTables = [
    'app_users',
    'banks',
    'savings_accounts',
    'fixed_deposits',
    'recurring_deposits',
    'rd_installments',
  ];

  static const String _filePrefix = 'vault';
  static const String _fileExtension = '.db';

  final String databasePath;
  final String backupDirectoryPath;

  const BackupService({
    required this.databasePath,
    required this.backupDirectoryPath,
    required this.maxSchemaVersion,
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

      entries.add(await _describe(item));
    }

    entries.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);

      // Timestamps only reach second precision, so the sequence suffix in the
      // file name decides the order within a second. It is compared as a
      // number: as text, "x-2.db" sorts before "x.db" and "-10" before "-9".
      if (byDate != 0) return byDate;

      final bySequence = _sequenceOf(b.fileName) - _sequenceOf(a.fileName);

      return bySequence != 0 ? bySequence : b.fileName.compareTo(a.fileName);
    });

    return entries;
  }

  static int _sequenceOf(String fileName) {
    final match = _fileNamePattern.firstMatch(
      basenameWithoutExtension(fileName),
    );

    return int.tryParse(match?.group(3) ?? '') ?? 1;
  }

  /// Total bytes used by all backups.
  Future<int> totalSizeInBytes() async {
    final backups = await listBackups();

    return backups.fold<int>(0, (total, entry) => total + entry.sizeInBytes);
  }

  // ---------------------------------------------------------
  // CREATE
  // ---------------------------------------------------------

  /// Backs up the database, then prunes older backups of the same kind.
  ///
  /// Pass [liveDatabase] when the database is open: the copy is then taken
  /// through SQLite rather than by copying the file underneath it. Paths in
  /// [protect] are never pruned.
  ///
  /// Returns null when there is no database to copy yet.
  Future<BackupEntry?> createBackup({
    BackupKind kind = BackupKind.manual,
    Database? liveDatabase,
    Set<String> protect = const {},
  }) async {
    if (liveDatabase == null && !await File(databasePath).exists()) {
      LoggerService.info('No database to back up yet');
      return null;
    }

    final directory = Directory(backupDirectoryPath);

    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    final target = await _freeFileFor(kind, DateTimeService.now());

    await _copyDatabase(target.path, liveDatabase: liveDatabase);

    LoggerService.info('Backup created: ${basename(target.path)}');

    await prune(protect: protect);

    return _describe(target);
  }

  /// The automatic backup taken when the app starts.
  ///
  /// Skips silently when an automatic backup already exists for today, and
  /// never throws: a failed backup must not stop the app from opening.
  Future<BackupEntry?> runLaunchBackup() async {
    try {
      if (throttleLaunchBackupToOncePerDay &&
          await _hasLaunchBackupFromToday()) {
        LoggerService.info('Launch backup skipped: already backed up today');
        return null;
      }

      return await createBackup(kind: BackupKind.launch);
    } catch (e, stackTrace) {
      LoggerService.error('Launch backup failed', e, stackTrace);
      return null;
    }
  }

  /// Writes a copy of the database to [destinationPath], outside the backup
  /// folder: a USB stick or another drive, so one disk failure cannot take
  /// the database and every backup with it.
  Future<void> exportTo(
    String destinationPath, {
    required Database liveDatabase,
  }) async {
    final destination = File(destinationPath);

    // VACUUM INTO refuses to overwrite, and the user has already confirmed
    // the overwrite in the save dialog.
    if (await destination.exists()) await destination.delete();

    await _copyDatabase(destinationPath, liveDatabase: liveDatabase);

    await validate(destinationPath);

    LoggerService.info('Database exported to $destinationPath');
  }

  /// Copies an external backup file, such as one made by [exportTo], into the
  /// backup folder so it can be restored like any other backup.
  ///
  /// The file is checked first, so a wrong or damaged file is refused here.
  Future<BackupEntry> importFile(String sourcePath) async {
    await validate(sourcePath);

    final directory = Directory(backupDirectoryPath);

    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    final target = await _freeFileFor(BackupKind.manual, DateTimeService.now());

    await File(sourcePath).copy(target.path);

    LoggerService.info('Imported backup from $sourcePath');

    // The imported file is about to be restored, so it must survive pruning.
    await prune(protect: {target.path});

    return _describe(target);
  }

  // ---------------------------------------------------------
  // VALIDATE
  // ---------------------------------------------------------

  /// Checks that [path] is an intact Vault database this build can open.
  ///
  /// Throws [InvalidBackupException] describing what is wrong.
  Future<void> validate(String path) async {
    if (!await File(path).exists()) {
      throw const InvalidBackupException('The backup file is missing.');
    }

    Database? db;

    try {
      db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );

      final integrity = await db.rawQuery('PRAGMA integrity_check');
      final verdict = integrity.isEmpty ? null : integrity.first.values.first;

      if (verdict != 'ok') {
        throw InvalidBackupException(
          'The backup file is damaged ($verdict).',
        );
      }

      final version = await db.getVersion();

      if (version < 1) {
        throw const InvalidBackupException(
          'The file is not a Vault database.',
        );
      }

      if (version > maxSchemaVersion) {
        throw const InvalidBackupException(
          'The backup was made by a newer version of Vault.',
        );
      }

      final tables = (await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
          .map((row) => row['name'])
          .toSet();

      if (!_requiredTables.every(tables.contains)) {
        throw const InvalidBackupException(
          'The file is not a Vault database.',
        );
      }
    } on InvalidBackupException {
      rethrow;
    } on DatabaseException catch (e) {
      throw InvalidBackupException('The backup file cannot be read: $e');
    } finally {
      await db?.close();
    }
  }

  // ---------------------------------------------------------
  // RESTORE
  // ---------------------------------------------------------

  /// Replaces the database with [entry].
  ///
  /// The backup is validated first, and the current database is copied to a
  /// [BackupKind.preRestore] backup, which is returned so the caller can undo
  /// or roll back. The database must be closed before this is called.
  Future<BackupEntry?> restore(BackupEntry entry) async {
    await validate(entry.path);

    // The entry being restored is protected from the pruning that creating
    // the safety copy triggers.
    final safetyCopy = await createBackup(
      kind: BackupKind.preRestore,
      protect: {entry.path},
    );

    await replaceDatabaseWith(entry.path);

    LoggerService.info('Database restored from ${entry.fileName}');

    return safetyCopy;
  }

  /// Swaps the database file for a copy of [sourcePath].
  ///
  /// The copy is written next to the database and then renamed over it, so
  /// a failure part way through leaves the original untouched.
  Future<void> replaceDatabaseWith(String sourcePath) async {
    final staging = File('$databasePath.restoring');

    if (await staging.exists()) await staging.delete();

    await File(sourcePath).copy(staging.path);

    // A stale journal would be replayed over the restored file.
    await _deleteSidecarFiles();

    await staging.rename(databasePath);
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

  /// Deletes the oldest backups of each kind beyond its [retention], never
  /// touching a path in [protect]. Returns how many went.
  Future<int> prune({Set<String> protect = const {}}) async {
    final backups = await listBackups();

    var removed = 0;

    for (final kind in BackupKind.values) {
      final ofKind = backups
          .where((entry) => entry.kind == kind)
          .where((entry) => !protect.contains(entry.path))
          .toList();

      final keep = retention[kind]!;

      if (ofKind.length <= keep) continue;

      for (final entry in ofKind.sublist(keep)) {
        await delete(entry);
        removed++;
      }
    }

    if (removed > 0) LoggerService.info('Pruned $removed old backup(s)');

    return removed;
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

  /// Suggested file name for an export, e.g. `vault_export_2026-12-18.db`.
  static String exportFileName() =>
      '${_filePrefix}_export_${DateTimeService.dateString()}$_fileExtension';

  Future<void> _copyDatabase(
    String targetPath, {
    Database? liveDatabase,
  }) async {
    if (liveDatabase != null) {
      await liveDatabase.execute('VACUUM INTO ?', [targetPath]);
    } else {
      await File(databasePath).copy(targetPath);
    }
  }

  /// Picks a file name that is not taken yet.
  ///
  /// Timestamps are only accurate to the second, so two backups made in quick
  /// succession would otherwise overwrite one another. That matters most for
  /// the copy taken just before a restore.
  ///
  /// Numbering continues past the highest sequence already used for this
  /// second rather than filling gaps: pruning can free the lowest name, and
  /// reusing it would give the newest backup the name that sorts oldest.
  Future<File> _freeFileFor(BackupKind kind, DateTime createdAt) async {
    final stem = basenameWithoutExtension(_buildFileName(kind, createdAt));
    var highest = 0;

    final directory = Directory(backupDirectoryPath);

    if (await directory.exists()) {
      await for (final item in directory.list(followLinks: false)) {
        final name = basenameWithoutExtension(item.path);

        if (name == stem || name.startsWith('$stem-')) {
          final sequence = _sequenceOf(basename(item.path));

          if (sequence > highest) highest = sequence;
        }
      }
    }

    for (var sequence = highest + 1; sequence < highest + 1000; sequence++) {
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

  Future<bool> _hasLaunchBackupFromToday() async {
    final backups = await listBackups();
    final today = DateTimeService.today();

    return backups.any(
      (entry) =>
          entry.kind == BackupKind.launch &&
          DateTimeService.isSameDate(entry.createdAt, today),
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
  Future<BackupEntry> _describe(File file) async {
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
