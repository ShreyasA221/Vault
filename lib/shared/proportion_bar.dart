import 'package:material_ui/material_ui.dart';

/// One coloured segment of a [ProportionBar].
class BarSegment {
  final int value;
  final Color color;
  final String label;

  const BarSegment({
    required this.value,
    required this.color,
    required this.label,
  });
}

/// A horizontal bar split into proportional segments.
///
/// Used instead of a pie chart: with a handful of categories a bar is easier
/// to read, lines up across rows, and needs no charting dependency.
class ProportionBar extends StatelessWidget {
  final List<BarSegment> segments;

  /// The value the bar is drawn against.
  ///
  /// Pass a shared maximum to make bars comparable across rows. Defaults to
  /// the sum of the segments, which fills the full width.
  final int? scaleTo;

  final double height;

  const ProportionBar({
    super.key,
    required this.segments,
    this.scaleTo,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final total = segments.fold<int>(0, (sum, s) => sum + s.value);
    final scale = scaleTo ?? total;

    if (total <= 0 || scale <= 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      );
    }

    final visible = segments.where((s) => s.value > 0).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (final segment in visible)
              Expanded(
                flex: segment.value,
                child: Tooltip(
                  message: segment.label,
                  child: ColoredBox(color: segment.color),
                ),
              ),

            // The remainder when the bar is scaled against a larger maximum.
            if (scale > total)
              Expanded(
                flex: scale - total,
                child: ColoredBox(color: colors.surfaceContainerHighest),
              ),
          ],
        ),
      ),
    );
  }
}

/// The key explaining what each segment colour means.
class BarLegend extends StatelessWidget {
  final List<BarSegment> segments;

  /// Renders each segment's value beside its name.
  final String Function(int value)? formatValue;

  const BarLegend({
    super.key,
    required this.segments,
    this.formatValue,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 18,
      runSpacing: 8,
      children: [
        for (final segment in segments)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: segment.color,
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                segment.label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (formatValue != null) ...[
                const SizedBox(width: 6),
                Text(
                  formatValue!(segment.value),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }
}
