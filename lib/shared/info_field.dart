import 'package:material_ui/material_ui.dart';

/// A label above a value, the unit every record card is built from.
class InfoField extends StatelessWidget {
  final String label;
  final String value;

  /// Emphasises the value, for the figure that matters most on a row.
  final bool emphasised;

  const InfoField({
    super.key,
    required this.label,
    required this.value,
    this.emphasised = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 9.5,
            letterSpacing: 0.6,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: emphasised ? 14 : 13,
            fontWeight: emphasised ? FontWeight.w700 : FontWeight.w600,
            color: emphasised ? colors.primary : colors.onSurface,
          ),
        ),
      ],
    );
  }
}

/// Lays [fields] out as evenly sized columns.
///
/// Even sizing is what makes the figures line up from one card to the next,
/// so a list of deposits reads like a table rather than ragged text.
class InfoFieldRow extends StatelessWidget {
  final List<InfoField> fields;

  const InfoFieldRow({super.key, required this.fields});

  @override
  Widget build(BuildContext context) {
    if (fields.isEmpty) return const SizedBox.shrink();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < fields.length; index++) ...[
          if (index > 0) const SizedBox(width: 16),
          Expanded(child: fields[index]),
        ],
      ],
    );
  }
}
