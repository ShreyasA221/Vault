
import 'package:material_ui/material_ui.dart';

import '../../../models/app_user.dart';

class UserListItem extends StatelessWidget {
  final AppUser user;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const UserListItem({
    super.key,
    required this.user,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark
              ? const Color(0xFF343A40)
              : const Color(0xFFE8EAEC),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: colors.secondaryContainer,
            child: Text(
              user.name.isNotEmpty
                  ? user.name[0].toUpperCase()
                  : '?',
              style: TextStyle(
                color: colors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              user.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Edit user',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 16),
            color: colors.primary,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(
              minWidth: 28,
              minHeight: 28,
            ),
            padding: EdgeInsets.zero,
          ),
          IconButton(
            tooltip: 'Delete user',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 16),
            color: colors.error,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(
              minWidth: 28,
              minHeight: 28,
            ),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}
