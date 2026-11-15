
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../models/app_user.dart';
import '../../../data/providers/user_providers.dart';
import 'user_form_dialog.dart';
import 'user_list_item.dart';

class UsersPage extends ConsumerWidget {
  final String title;
  final String description;
  final IconData icon;

  const UsersPage({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
  });

  Future<void> _showUserDialog(
    BuildContext context,
    WidgetRef ref, {
    AppUser? user,
  }) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => UserFormDialog(
        initialName: user?.name,
      ),
    );

    if (name == null || !context.mounted) return;

    try {
      final notifier = ref.read(usersProvider.notifier);

      if (user == null) {
        await notifier.addUser(name);
      } else {
        await notifier.updateUser(
          AppUser(id: user.id, name: name),
        );
      }
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Operation failed: $e')),
      );
    }
  }

  Future<void> _deleteUser(
    BuildContext context,
    WidgetRef ref,
    AppUser user,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete user'),
        content: Text(
          'Are you sure you want to delete ${user.name}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(usersProvider.notifier).deleteUser(user.id);
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(usersProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 30,
                color: colors.primary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showUserDialog(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add User'),
              ),
            ],
          ),

          const SizedBox(height: 30),

          usersAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const SizedBox.shrink(),
            data: (users) => Wrap(
              spacing: 18,
              runSpacing: 18,
              children: [
                _SummaryCard(
                  title: 'Total Users',
                  value: '${users.length}',
                  subtitle: 'Registered family members',
                  icon: Icons.people_outline,
                ),
              ],
            ),
          ),

          const SizedBox(height: 36),

          Text(
            'Family members',
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 14),

          usersAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (error, stackTrace) => Center(
              child: Text('Failed to load users: $error'),
            ),
            data: (users) {
              if (users.isEmpty) {
                return _EmptyState(
                  onAdd: () => _showUserDialog(context, ref),
                );
              }

              final width = MediaQuery.sizeOf(context).width;

              final columns = width >= 1450
                  ? 4
                  : width >= 1100
                      ? 3
                      : width >= 750
                          ? 2
                          : 1;

             return GridView(
  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    crossAxisSpacing: 14,
    mainAxisSpacing: 12,
    mainAxisExtent: 54,
  ),
  shrinkWrap: true,
  physics: const NeverScrollableScrollPhysics(),
  children: users.map((user) {
    return UserListItem(
      user: user,
      onEdit: () => _showUserDialog(
        context,
        ref,
        user: user,
      ),
      onDelete: () => _deleteUser(
        context,
        ref,
        user,
      ),
    );
  }).toList(),
);
            },
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: 240,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.brightness == Brightness.dark
              ? const Color(0xFF343A40)
              : const Color(0xFFE8EAEC),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 21,
            color: colors.primary,
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.brightness == Brightness.dark
              ? const Color(0xFF343A40)
              : const Color(0xFFE8EAEC),
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.people_outline,
            size: 38,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          const Text(
            'No users added yet',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add family members to get started.',
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add first user'),
          ),
        ],
      ),
    );
  }
}
