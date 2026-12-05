
import '../app/services/date_time_service.dart';

/// Why a backup was taken.
enum BackupKind {
  /// Taken automatically when the app started.
  launch('launch', 'Automatic'),

  /// Taken because the user asked for one.
  manual('manual', 'Manual'),

  /// Taken immediately before a restore, so the restore can be undone.
  preRestore('prerestore', 'Before restore');

  final String fileLabel;
  final String displayName;

  const BackupKind(this.fileLabel, this.displayName);

  static BackupKind fromFileLabel(String value) {
    return BackupKind.values.firstWhere(
      (kind) => kind.fileLabel == value,
      orElse: () => BackupKind.manual,
    );
  }
}

/// A single database backup file on disk.
class BackupEntry {
  final String path;
  final String fileName;
  final DateTime createdAt;
  final int sizeInBytes;
  final BackupKind kind;

  const BackupEntry({
    required this.path,
    required this.fileName,
    required this.createdAt,
    required this.sizeInBytes,
    required this.kind,
  });

  /// Human readable file size, e.g. `248 KB`.
  String get displaySize {
    if (sizeInBytes < 1024) return '$sizeInBytes B';

    if (sizeInBytes < 1024 * 1024) {
      return '${(sizeInBytes / 1024).toStringAsFixed(0)} KB';
    }

    return '${(sizeInBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// e.g. `15 Nov 2026, 09:42`.
  String get displayDate => DateTimeService.formatDateTime(createdAt);

  /// e.g. `Today` or `3 days ago`.
  String get displayAge => DateTimeService.relativeToToday(createdAt);
}
