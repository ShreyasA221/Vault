import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../constants/app_strings.dart';
import '../../../data/providers/user_providers.dart';
import '../../../models/app_user.dart';
import '../../../shared/feedback.dart';
import '../../../shared/page_layout.dart';
import '../../../shared/state_views.dart';
import 'user_form_dialog.dart';
import 'user_list_item.dart';

class UsersPage extends ConsumerWidget {
  const UsersPage({super.key});

  Future<void> _showUserDialog(
    BuildContext context,
    WidgetRef ref, {
    AppUser? user,
  }) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => UserFormDialog(initialName: user?.name),
    );

    if (name == null || !context.mounted) return;

    try {
      final notifier = ref.read(usersProvider.notifier);

      if (user == null) {
        await notifier.addUser(name);
      } else {
        await notifier.updateUser(AppUser(id: user.id, name: name));
      }

      if (!context.mounted) return;

      showAppMessage(
        context,
        user == null ? MemberStrings.added : MemberStrings.updated,
      );
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(context, MemberStrings.saveFailed(e), isError: true);
    }
  }

  Future<void> _deleteUser(
    BuildContext context,
    WidgetRef ref,
    AppUser user,
  ) async {
    final confirmed = await confirm(
      context,
      title: MemberStrings.removeTitle,
      message: MemberStrings.removeMessage(user.name),
      confirmLabel: CommonStrings.remove,
      isDestructive: true,
    );

    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(usersProvider.notifier).deleteUser(user.id);

      if (!context.mounted) return;

      showAppMessage(context, MemberStrings.removed);
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(
        context,
        MemberStrings.removeFailed(user.name),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(usersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeaderBar(
          description: MemberStrings.pageDescription,
          action: FilledButton.icon(
            onPressed: () => _showUserDialog(context, ref),
            icon: const Icon(Icons.add, size: 18),
            label: const Text(MemberStrings.addButton),
          ),
        ),
        Expanded(
          child: AsyncListView<List<AppUser>>(
            value: usersAsync,
            errorTitle: MemberStrings.loadFailed,
            onRetry: () => ref.invalidate(usersProvider),
            builder: (users) {
              if (users.isEmpty) {
                return EmptyState(
                  icon: Icons.people_outline_rounded,
                  title: MemberStrings.emptyTitle,
                  message: MemberStrings.emptyMessage,
                  actionLabel: MemberStrings.addButton,
                  onAction: () => _showUserDialog(context, ref),
                );
              }

              final sorted = [...users]..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                );

              // Names are short, so a responsive grid reads better than a
              // column of near empty rows.
              final width = MediaQuery.sizeOf(context).width;
              final columns = width >= 1500
                  ? 4
                  : width >= 1150
                      ? 3
                      : width >= 780
                          ? 2
                          : 1;

              return GridView.builder(
                padding: EdgeInsets.zero,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 62,
                ),
                itemCount: sorted.length,
                itemBuilder: (context, index) {
                  final user = sorted[index];

                  return UserListItem(
                    user: user,
                    onEdit: () => _showUserDialog(context, ref, user: user),
                    onDelete: () => _deleteUser(context, ref, user),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
