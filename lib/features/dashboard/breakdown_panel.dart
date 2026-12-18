import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_strings.dart';
import '../../shared/app_card.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/proportion_bar.dart';
import '../../shared/state_views.dart';
import '../home/navigation_provider.dart';
import '../portfolio/portfolio_data.dart';
import 'dashboard_summary.dart';

/// The colours used for each kind of holding.
///
/// Defined once so the hero bar, the legend and every breakdown row agree.
class BreakdownPalette {
  BreakdownPalette._();

  static Color savings(ColorScheme colors) => colors.primary;

  static Color fixedDeposits(ColorScheme colors) => colors.tertiary;

  static Color recurringDeposits(ColorScheme colors) => colors.secondary;

  static Color investments(ColorScheme colors) => colors.inversePrimary;

  /// A gold tone that reads on light and dark backgrounds.
  static Color metals(ColorScheme colors) => const Color(0xFFC9A227);

  static List<BarSegment> segmentsFor(
    BreakdownRow row,
    ColorScheme colors, {
    required String savingsLabel,
    required String fixedLabel,
    required String recurringLabel,
  }) {
    return [
      BarSegment(
        value: row.savings,
        color: savings(colors),
        label: savingsLabel,
      ),
      BarSegment(
        value: row.fixedDeposits,
        color: fixedDeposits(colors),
        label: fixedLabel,
      ),
      BarSegment(
        value: row.recurringDeposits,
        color: recurringDeposits(colors),
        label: recurringLabel,
      ),
      BarSegment(
        value: row.investments,
        color: investments(colors),
        label: BreakdownStrings.investments,
      ),
      BarSegment(
        value: row.metals,
        color: metals(colors),
        label: BreakdownStrings.metals,
      ),
    ];
  }
}

/// A panel of ranked rows, each with its total and a proportion bar.
///
/// Bars are scaled against the largest row rather than the panel total, so
/// they stay comparable even when rows overlap - which they do for people,
/// because a jointly held record counts in full for every holder.
class BreakdownPanel extends ConsumerWidget {
  final String title;
  final String description;
  final List<BreakdownRow> rows;
  final String savingsLabel;
  final String fixedLabel;
  final String recurringLabel;
  final String emptyMessage;

  /// Which side of the portfolio a click on a row opens.
  final PortfolioSide opens;

  const BreakdownPanel({
    super.key,
    required this.title,
    required this.description,
    required this.rows,
    required this.savingsLabel,
    required this.fixedLabel,
    required this.recurringLabel,
    required this.emptyMessage,
    required this.opens,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    final largest = rows.isEmpty
        ? 0
        : rows.map((row) => row.total).reduce((a, b) => a > b ? a : b);

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(title: title, description: description),
          const SizedBox(height: 18),
          if (rows.isEmpty)
            EmptyState(
              icon: Icons.insights_outlined,
              title: emptyMessage,
              message: '',
              expand: false,
            )
          else
            for (var index = 0; index < rows.length; index++) ...[
              if (index > 0) const SizedBox(height: 16),
              _BreakdownRowView(
                row: rows[index],
                scaleTo: largest,
                onOpen: rows[index].id == null
                    ? null
                    : () => openPortfolio(
                          ref,
                          PortfolioFocus(
                            side: opens,
                            id: rows[index].id!,
                          ),
                        ),
                segments: BreakdownPalette.segmentsFor(
                  rows[index],
                  colors,
                  savingsLabel: savingsLabel,
                  fixedLabel: fixedLabel,
                  recurringLabel: recurringLabel,
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _BreakdownRowView extends StatelessWidget {
  final BreakdownRow row;
  final int scaleTo;
  final List<BarSegment> segments;

  /// `null` leaves the row inert, for a row with nothing to open.
  final VoidCallback? onOpen;

  const _BreakdownRowView({
    required this.row,
    required this.scaleTo,
    required this.segments,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      row.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (row.sublabel != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        row.sublabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              Money.format(row.total),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (onOpen != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
          ],
        ),
        const SizedBox(height: 7),
        ProportionBar(segments: segments, scaleTo: scaleTo, height: 7),
      ],
    );

    if (onOpen == null) return content;

    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        // Keeps the hover area clear of the row above without moving the
        // bars, which must stay aligned across rows.
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: content,
      ),
    );
  }
}
