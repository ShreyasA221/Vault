
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/backup_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/backup_provider.dart';
import '../../models/backup_entry.dart';
import '../../shared/feedback.dart';
import '../../shared/state_views.dart';
import 'settings_card.dart';

/// Backup and restore controls.
///
/// Vault backs the database up automatically when it starts and keeps the
/// most recent [BackupService.maxBackups] copies. Everything here operates on
/// files in the Vault application data folder.
class BackupSection extends ConsumerWidget {
  const BackupSection({super.key});

  Future<void> _createBackup(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(backupsProvider.notifier).createBackup();

      if (!context.mounted) return;

      showAppMessage(context, BackupStrings.created);
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(
        context,
        BackupStrings.createFailed(e),
        isError: true,
      );
    }
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: BackupStrings.exportDialogTitle,
      fileName: BackupService.exportFileName(),
      type: FileType.custom,
      allowedExtensions: const ['db'],
    );

    if (path == null || !context.mounted) return;

    try {
      await ref.read(backupsProvider.notifier).exportTo(path);

      if (!context.mounted) return;

      showAppMessage(context, BackupStrings.exported(path));
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(context, BackupStrings.exportFailed(e), isError: true);
    }
  }

  Future<void> _restoreFromFile(BuildContext context, WidgetRef ref) async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: BackupStrings.importDialogTitle,
      type: FileType.custom,
      allowedExtensions: const ['db'],
    );

    final path = picked?.files.single.path;

    if (path == null || !context.mounted) return;

    final confirmed = await confirm(
      context,
      title: BackupStrings.restoreTitle,
      message: BackupStrings.restoreFileMessage(path),
      confirmLabel: CommonStrings.restore,
      isDestructive: true,
    );

    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(backupsProvider.notifier).restoreFromFile(path);

      if (!context.mounted) return;

      showAppMessage(context, BackupStrings.restoredFromFile);
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(context, BackupStrings.restoreFailed(e), isError: true);
    }
  }

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    BackupEntry entry,
  ) async {
    final confirmed = await confirm(
      context,
      title: BackupStrings.restoreTitle,
      message: BackupStrings.restoreMessage(entry.displayDate),
      confirmLabel: CommonStrings.restore,
      isDestructive: true,
    );

    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(backupsProvider.notifier).restore(entry);

      if (!context.mounted) return;

      showAppMessage(context, BackupStrings.restored(entry.displayDate));
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(
        context,
        BackupStrings.restoreFailed(e),
        isError: true,
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    BackupEntry entry,
  ) async {
    final confirmed = await confirm(
      context,
      title: BackupStrings.deleteTitle,
      message: BackupStrings.deleteMessage(entry.displayDate),
      confirmLabel: CommonStrings.delete,
      isDestructive: true,
    );

    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(backupsProvider.notifier).delete(entry);

      if (!context.mounted) return;

      showAppMessage(context, BackupStrings.deleted);
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(
        context,
        BackupStrings.deleteFailed(e),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    final backupsAsync = ref.watch(backupsProvider);
    final directory =
        ref.watch(backupServiceProvider).value?.backupDirectoryPath;

    return SettingsCard(
      title: BackupStrings.title,
      description: BackupStrings.description(BackupService.maxBackups),
      trailing: FilledButton.icon(
        onPressed:
            backupsAsync.isLoading ? null : () => _createBackup(context, ref),
        icon: const Icon(Icons.backup_outlined, size: 18),
        label: const Text(BackupStrings.backUpNow),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed:
                    backupsAsync.isLoading ? null : () => _export(context, ref),
                icon: const Icon(Icons.save_alt_rounded, size: 18),
                label: const Text(BackupStrings.export),
              ),
              OutlinedButton.icon(
                onPressed: backupsAsync.isLoading
                    ? null
                    : () => _restoreFromFile(context, ref),
                icon: const Icon(Icons.file_open_outlined, size: 18),
                label: const Text(BackupStrings.restoreFromFile),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            BackupStrings.exportHint,
            style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          backupsAsync.when(
            loading: () => const LoadingStateView(expand: false),
            error: (error, stackTrace) => ErrorStateView(
              title: BackupStrings.loadFailed,
              detail: '$error',
              onRetry: () => ref.invalidate(backupsProvider),
              expand: false,
            ),
            data: (backups) {
              if (backups.isEmpty) {
                return const EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: BackupStrings.emptyTitle,
                  message: BackupStrings.emptyMessage,
                  expand: false,
                );
              }

              return Column(
                children: [
                  for (var index = 0; index < backups.length; index++) ...[
                    if (index > 0)
                      Divider(height: 1, color: colors.outlineVariant),
                    _BackupRow(
                      entry: backups[index],
                      onRestore: () => _restore(context, ref, backups[index]),
                      onDelete: () => _delete(context, ref, backups[index]),
                    ),
                  ],
                ],
              );
            },
          ),
          if (directory != null) ...[
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 15,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    directory,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BackupRow extends StatelessWidget {
  final BackupEntry entry;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  const _BackupRow({
    required this.entry,
    required this.onRestore,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              entry.kind == BackupKind.preRestore
                  ? Icons.history_rounded
                  : Icons.inventory_2_outlined,
              size: 18,
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.displayDate,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${entry.kind.displayName}  •  ${entry.displaySize}'
                  '  •  ${entry.displayAge}',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onRestore,
            icon: const Icon(Icons.restore_rounded, size: 17),
            label: const Text(CommonStrings.restore),
          ),
          IconButton(
            tooltip: BackupStrings.deleteTooltip,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 18),
            color: colors.error,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
