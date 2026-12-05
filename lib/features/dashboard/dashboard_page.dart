import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../shared/app_card.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/proportion_bar.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';
import '../../shared/summary_card.dart';
import '../portfolio/portfolio_data.dart';
import 'breakdown_panel.dart';
import 'dashboard_summary.dart';

/// Below this width the two breakdown panels stack instead of sitting
/// side by side.
const double _twoColumnBreakpoint = 1120;

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dashboardSummaryProvider);

    return AsyncListView<DashboardSummary>(
      value: summaryAsync,
      errorTitle: DashboardStrings.loadFailed,
      onRetry: () => ref.invalidate(dashboardSummaryProvider),
      builder: (summary) => _DashboardContent(summary: summary),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  final DashboardSummary summary;

  const _DashboardContent({required this.summary});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= _twoColumnBreakpoint;

    final byPerson = BreakdownPanel(
      title: BreakdownStrings.byPerson,
      description: BreakdownStrings.byPersonHint,
      rows: summary.byPerson,
      savingsLabel: BreakdownStrings.savings,
      fixedLabel: BreakdownStrings.fixedDeposits,
      recurringLabel: BreakdownStrings.recurringDeposits,
      emptyMessage: BreakdownStrings.nothingYet,
      opens: PortfolioSide.people,
    );

    final byBank = BreakdownPanel(
      title: BreakdownStrings.byBank,
      description: BreakdownStrings.byBankHint,
      rows: summary.byBank,
      savingsLabel: BreakdownStrings.savings,
      fixedLabel: BreakdownStrings.fixedDeposits,
      recurringLabel: BreakdownStrings.recurringDeposits,
      emptyMessage: BreakdownStrings.nothingYet,
      opens: PortfolioSide.banks,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DashboardStrings.intro,
            style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
          ),

          const SizedBox(height: 20),

          _TotalWorthCard(summary: summary),

          if (summary.overdueDeposits > 0) ...[
            const SizedBox(height: 16),
            _Notice(
              message: DashboardStrings.overdueBanner(
                summary.overdueDeposits,
              ),
              isError: true,
            ),
          ],

          const SizedBox(height: 28),

          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              SummaryCard(
                title: DashboardStrings.monthlyRdCommitment,
                value: Money.format(summary.monthlyCommitment),
                subtitle: DashboardStrings.monthlyRdCommitmentHint,
                icon: Icons.calendar_month_outlined,
              ),
              SummaryCard(
                title: DashboardStrings.activeRecords,
                value: '${summary.activeFixedDeposits + summary.activeRecurringDeposits}',
                subtitle: DashboardStrings.activeBreakdown(
                  summary.activeFixedDeposits,
                  summary.activeRecurringDeposits,
                ),
                icon: Icons.receipt_long_outlined,
              ),
              SummaryCard(
                title: DashboardStrings.maturedDeposits,
                value: '${summary.maturedDeposits}',
                subtitle: DashboardStrings.maturedHint,
                icon: Icons.task_alt_rounded,
              ),
            ],
          ),

          const SizedBox(height: 28),

          if (isWide)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: byPerson),
                  const SizedBox(width: 16),
                  Expanded(child: byBank),
                ],
              ),
            )
          else ...[
            byPerson,
            const SizedBox(height: 16),
            byBank,
          ],

          const SizedBox(height: 28),

          SectionHeading(
            title: DashboardStrings.upcomingMaturities,
            description: DashboardStrings.upcomingWindow(maturityWindowDays),
          ),

          const SizedBox(height: 14),

          AppCard(
            padding: EdgeInsets.zero,
            child: summary.upcoming.isEmpty
                ? EmptyState(
                    icon: Icons.event_available_outlined,
                    title: DashboardStrings.noUpcomingMaturities,
                    message: summary.hasAnything
                        ? DashboardStrings.nothingMaturingIn(
                            maturityWindowDays,
                          )
                        : DashboardStrings.noDepositsYet,
                    expand: false,
                  )
                : Column(
                    children: [
                      for (var i = 0; i < summary.upcoming.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: colors.outlineVariant),
                        _MaturityRow(item: summary.upcoming[i]),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// The headline figure, with the three legs it is made of.
class _TotalWorthCard extends StatelessWidget {
  final DashboardSummary summary;

  const _TotalWorthCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final segments = [
      BarSegment(
        value: summary.savingsTotal,
        color: BreakdownPalette.savings(colors),
        label: BreakdownStrings.savings,
      ),
      BarSegment(
        value: summary.fixedDepositTotal,
        color: BreakdownPalette.fixedDeposits(colors),
        label: BreakdownStrings.fixedDeposits,
      ),
      BarSegment(
        value: summary.recurringDepositTotal,
        color: BreakdownPalette.recurringDeposits(colors),
        label: BreakdownStrings.recurringDeposits,
      ),
    ];

    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            BreakdownStrings.totalWorth.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            Money.format(summary.totalWorth),
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            BreakdownStrings.totalWorthHint,
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          ProportionBar(segments: segments, height: 10),
          const SizedBox(height: 14),
          BarLegend(segments: segments, formatValue: Money.format),
          if (summary.isIncomplete) ...[
            const SizedBox(height: 18),
            _Notice(
              message: BreakdownStrings.missingBalances(
                summary.accountsWithoutBalance,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// An inline note, in the error colour when something needs attention.
class _Notice extends StatelessWidget {
  final String message;
  final bool isError;

  const _Notice({required this.message, this.isError = false});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = isError ? colors.error : colors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError
            ? colors.error.withValues(alpha: 0.07)
            : colors.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 17, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12, color: tone),
            ),
          ),
        ],
      ),
    );
  }
}

class _MaturityRow extends StatelessWidget {
  final MaturityItem item;

  const _MaturityRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final daysRemaining = DateTimeService.daysFromToday(item.maturityDate);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        children: [
          AppCardIcon(
            icon: item.isFixedDeposit
                ? Icons.account_balance_outlined
                : Icons.calendar_month_outlined,
            size: 40,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    StatusBadge(
                      label: item.isFixedDeposit
                          ? DashboardStrings.fdTag
                          : DashboardStrings.rdTag,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  DateTimeService.formatLong(item.maturityDate),
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Money.format(item.amount),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                daysRemaining == 0
                    ? DashboardStrings.maturesToday
                    : DateTimeService.relativeToToday(item.maturityDate),
                style: TextStyle(
                  fontSize: 11,
                  color: daysRemaining <= 7
                      ? colors.error
                      : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
