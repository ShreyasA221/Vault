import 'package:material_ui/material_ui.dart';

import '../constants/app_strings.dart';
import 'app_card.dart';

/// A compact card for records that are just a name, such as family members.
class CompactRecordCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  const CompactRecordCard({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// The overflow menu entry used by record cards.
class RecordAction {
  final String value;
  final String label;
  final IconData icon;
  final bool isDestructive;

  /// Draws a separator above this entry.
  final bool separatorBefore;

  const RecordAction({
    required this.value,
    required this.label,
    required this.icon,
    this.isDestructive = false,
    this.separatorBefore = false,
  });
}

/// The standard trailing overflow menu.
class RecordActionsMenu extends StatelessWidget {
  final List<RecordAction> actions;
  final ValueChanged<String> onSelected;

  const RecordActionsMenu({
    super.key,
    required this.actions,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return PopupMenuButton<String>(
      tooltip: CommonStrings.moreActions,
      position: PopupMenuPosition.under,
      icon: Icon(Icons.more_vert_rounded, color: colors.onSurfaceVariant),
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final action in actions) ...[
          if (action.separatorBefore) const PopupMenuDivider(height: 9),
          PopupMenuItem<String>(
            value: action.value,
            height: 42,
            child: Row(
              children: [
                Icon(
                  action.icon,
                  size: 18,
                  color: action.isDestructive
                      ? colors.error
                      : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Text(
                  action.label,
                  style: TextStyle(
                    fontSize: 13,
                    color: action.isDestructive ? colors.error : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
