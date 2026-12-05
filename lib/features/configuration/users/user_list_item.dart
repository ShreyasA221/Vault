import 'package:material_ui/material_ui.dart';

import '../../../constants/app_strings.dart';
import '../../../models/app_user.dart';
import '../../../shared/record_card.dart';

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
    final colors = Theme.of(context).colorScheme;

    return CompactRecordCard(
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: colors.secondaryContainer,
        child: Text(
          user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
          style: TextStyle(
            color: colors.primary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      title: user.name,
      actions: [
        RecordActionsMenu(
          actions: const [
            RecordAction(
              value: 'edit',
              label: CommonStrings.edit,
              icon: Icons.edit_outlined,
            ),
            RecordAction(
              value: 'delete',
              label: CommonStrings.remove,
              icon: Icons.delete_outline,
              isDestructive: true,
              separatorBefore: true,
            ),
          ],
          onSelected: (value) {
            switch (value) {
              case 'edit':
                onEdit();
              case 'delete':
                onDelete();
            }
          },
        ),
      ],
    );
  }
}
