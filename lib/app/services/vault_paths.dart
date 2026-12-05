
import 'dart:io';

import 'package:path/path.dart';

/// Resolves the on-disk locations Vault writes to.
///
/// Everything lives under `%APPDATA%\Vault` so the database and its backups
/// travel together and survive a reinstall.
class VaultPaths {
  VaultPaths._();

  static const String folderName = 'Vault';
  static const String databaseFileName = 'vault.db';
  static const String backupFolderName = 'backups';

  /// `%APPDATA%\Vault`, created if it does not exist yet.
  static Future<Directory> appDirectory() async {
    final appData = Platform.environment['APPDATA'];

    if (appData == null || appData.isEmpty) {
      throw const FileSystemException(
        'Could not locate the Windows AppData directory',
      );
    }

    return _ensure(Directory(join(appData, folderName)));
  }

  /// Full path to the SQLite database file.
  static Future<String> databaseFile() async {
    final directory = await appDirectory();

    return join(directory.path, databaseFileName);
  }

  /// `%APPDATA%\Vault\backups`, created if it does not exist yet.
  static Future<Directory> backupDirectory() async {
    final directory = await appDirectory();

    return _ensure(Directory(join(directory.path, backupFolderName)));
  }

  static Future<Directory> _ensure(Directory directory) async {
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    return directory;
  }
}
