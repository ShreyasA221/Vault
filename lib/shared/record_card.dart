import 'package:material_ui/material_ui.dart';

import '../constants/app_strings.dart';
import 'app_card.dart';
import 'info_field.dart';
import 'status_badge.dart';

/// The standard row for a saved record: bank, account, deposit or family
/// member.
///
/// Every list in Vault is built from this, so spacing, type scale and column
/// alignment are defined once. The figures in [fields] are laid out as even
/// columns, which keeps them aligned from one card to the next.
class RecordCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final StatusBadge? badge;

  /// Figures shown as aligned columns.
  final List<InfoField> fields;

  /// Secondary detail, e.g. holders and reference numbers.
  final String? footnote;

  /// Drawn in the error colour with an icon, for records needing action.
  final String? warning;

  /// Trailing controls, usually a single overflow menu.
  final List<Widget> actions;

  /// Optional drawer below the card, e.g. an RD's installments.
  final Widget? expandable;
  final String expandableTitle;
  final String? expandableSubtitle;
  final IconData expandableIcon;
  final ValueChanged<bool>? onExpansionChanged;

  const RecordCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.badge,
    this.fields = const [],
    this.footnote,
    this.warning,
    this.actions = const [],
    this.expandable,
    this.expandableTitle = CommonStrings.details,
    this.expandableSubtitle,
    this.expandableIcon = Icons.receipt_long_outlined,
    this.onExpansionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasDrawer = expandable != null;

    final header = Padding(
      padding: EdgeInsets.fromLTRB(18, 16, actions.isEmpty ? 18 : 8, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCardIcon(icon: icon),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 9),
                      badge!,
                    ],
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (fields.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  InfoFieldRow(fields: fields),
                ],
                if (footnote != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    footnote!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (warning != null) ...[
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: colors.error,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          warning!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: colors.error),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: 8),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ],
      ),
    );

    return AppCard(
      padding: EdgeInsets.zero,
      highlighted: warning != null,
      child: hasDrawer
          ? Column(
              children: [
                header,
                Divider(height: 1, color: colors.outlineVariant),
                Theme(
                  // The default tile draws its own dividers, which would
                  // double up with the card border.
                  data: Theme.of(context).copyWith(
                    dividerColor: Colors.transparent,
                  ),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                    childrenPadding:
                        const EdgeInsets.fromLTRB(18, 0, 18, 14),
                    leading: Icon(
                      expandableIcon,
                      color: colors.primary,
                      size: 20,
                    ),
                    title: Text(
                      expandableTitle,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: expandableSubtitle == null
                        ? null
                        : Text(
                            expandableSubtitle!,
                            style: const TextStyle(fontSize: 11),
                          ),
                    onExpansionChanged: onExpansionChanged,
                    children: [expandable!],
                  ),
                ),
              ],
            )
          : header,
    );
  }
}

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
