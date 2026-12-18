import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../app/services/interest_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../shared/app_card.dart';
import '../../shared/feedback.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/proportion_bar.dart';
import '../../shared/record_editors.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';
import '../investments/investment_editors.dart';
import '../portfolio/portfolio_data.dart';
import 'breakdown_panel.dart';
import 'dashboard_summary.dart';
import 'stale_balances_dialog.dart';

/// Below this width paired panels stack instead of sitting side by side.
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

class _DashboardContent extends ConsumerWidget {
  final DashboardSummary summary;

  const _DashboardContent({required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= _twoColumnBreakpoint;
    final tdsAlerts = ref.watch(tdsWatchProvider).value ?? const <TdsAlert>[];

    Widget pair(Widget left, Widget right) => isWide
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: left),
                const SizedBox(width: 16),
                Expanded(child: right),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 16), right],
          );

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
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
              message: DashboardStrings.overdueBanner(summary.overdueDeposits),
              isError: true,
            ),
          ],
          const SizedBox(height: 24),
          pair(
            _PaymentsDueCard(summary: summary),
            _UpcomingCard(summary: summary),
          ),
          if (tdsAlerts.isNotEmpty) ...[
            const SizedBox(height: 16),
            _TdsWatchCard(alerts: tdsAlerts),
          ],
          const SizedBox(height: 24),
          pair(byPerson, byBank),
        ],
      ),
    );
  }
}

/// The headline figure, split by how quickly the money can be reached.
class _TotalWorthCard extends ConsumerWidget {
  final DashboardSummary summary;

  const _TotalWorthCard({required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    final buckets = [
      (
        BarSegment(
          value: summary.available,
          color: BreakdownPalette.savings(colors),
          label: DashboardStrings.available,
        ),
        DashboardStrings.availableHint,
      ),
      (
        BarSegment(
          value: summary.breakable,
          color: BreakdownPalette.fixedDeposits(colors),
          label: DashboardStrings.breakable,
        ),
        DashboardStrings.breakableHint,
      ),
      (
        BarSegment(
          value: summary.locked,
          color: BreakdownPalette.investments(colors),
          label: DashboardStrings.locked,
        ),
        DashboardStrings.lockedHint,
      ),
      (
        BarSegment(
          value: summary.metalTotal,
          color: BreakdownPalette.metals(colors),
          label: DashboardStrings.metals,
        ),
        DashboardStrings.metalsHint,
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
          ProportionBar(
            segments: [for (final b in buckets) b.$1],
            height: 10,
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 32,
            runSpacing: 14,
            children: [
              for (final (segment, hint) in buckets)
                _BucketFigure(segment: segment, hint: hint),
            ],
          ),
          if (summary.staleFigures.isNotEmpty) ...[
            const SizedBox(height: 18),
            _Notice(
              message: DashboardStrings.staleBalances(
                summary.staleFigures.length,
              ),
              action: TextButton.icon(
                onPressed: () =>
                    updateStaleBalances(context, ref, summary.staleFigures),
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text(DashboardStrings.updateBalances),
              ),
            ),
          ],
          if (summary.metalsAtCost) ...[
            const SizedBox(height: 10),
            const _Notice(message: DashboardStrings.metalsAtCost),
          ],
        ],
      ),
    );
  }
}

class _BucketFigure extends StatelessWidget {
  final BarSegment segment;
  final String hint;

  const _BucketFigure({required this.segment, required this.hint});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SizedBox(
      width: 200,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: segment.color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  segment.label,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  Money.formatWhole(segment.value),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// RD installments and premiums someone has to pay, each with one click
/// to record it.
class _PaymentsDueCard extends ConsumerWidget {
  final DashboardSummary summary;

  const _PaymentsDueCard({required this.summary});

  Future<void> _markPaid(
    BuildContext context,
    WidgetRef ref,
    PaymentDue due,
  ) async {
    final policy = due.policy;

    if (policy != null) {
      await markPremiumPaid(context, ref, policy);
      return;
    }

    final installment = due.installment;

    if (installment == null) return;

    // A past installment ticked off now was most likely paid on time and
    // just not recorded; one due later this month is being paid early.
    final today = DateTimeService.today();
    final paidOn =
        installment.dueDate.isBefore(today) ? installment.dueDate : today;

    try {
      await ref
          .read(recurringDepositsProvider.notifier)
          .markInstallmentPaid(installment.id!, paidOn);

      if (!context.mounted) return;

      showAppMessage(context, DashboardStrings.paymentRecorded);
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(context, DashboardStrings.paymentFailed(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final payments = summary.paymentsDue;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: DashboardStrings.paymentsDue,
            description: DashboardStrings.paymentsDueHint(
              Money.formatWhole(summary.monthlyCommitment),
            ),
          ),
          const SizedBox(height: 12),
          if (payments.isEmpty)
            const EmptyState(
              icon: Icons.check_circle_outline,
              title: DashboardStrings.nothingDue,
              message: DashboardStrings.nothingDueHint,
              expand: false,
            )
          else
            for (var i = 0; i < payments.length; i++) ...[
              if (i > 0) Divider(height: 1, color: colors.outlineVariant),
              _PaymentRow(
                due: payments[i],
                onPaid: () => _markPaid(context, ref, payments[i]),
              ),
            ],
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  final PaymentDue due;
  final VoidCallback onPaid;

  const _PaymentRow({required this.due, required this.onPaid});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final date = DateTimeService.formatDayMonth(due.dueDate);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        due.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      label: due.policy != null
                          ? DashboardStrings.premiumTag
                          : DashboardStrings.installmentTag,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  CommonStrings.joinDetails([
                    due.isOverdue
                        ? DashboardStrings.overdueSince(date)
                        : DashboardStrings.dueOn(date),
                    due.detail,
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: due.isOverdue
                        ? colors.error
                        : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            Money.formatWhole(due.amount),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: onPaid,
            icon: const Icon(Icons.check_rounded, size: 16),
            label: const Text(DashboardStrings.markPaid),
          ),
        ],
      ),
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  final DashboardSummary summary;

  const _UpcomingCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: DashboardStrings.upcomingMaturities,
            description: DashboardStrings.upcomingWindow(maturityWindowDays),
          ),
          const SizedBox(height: 12),
          if (summary.upcoming.isEmpty)
            EmptyState(
              icon: Icons.event_available_outlined,
              title: DashboardStrings.noUpcomingMaturities,
              message: summary.hasAnything
                  ? DashboardStrings.nothingMaturingIn(maturityWindowDays)
                  : DashboardStrings.noDepositsYet,
              expand: false,
            )
          else
            for (var i = 0; i < summary.upcoming.length; i++) ...[
              if (i > 0) Divider(height: 1, color: colors.outlineVariant),
              _MaturityRow(item: summary.upcoming[i]),
            ],
        ],
      ),
    );
  }
}

class _MaturityRow extends ConsumerWidget {
  final MaturityItem item;

  const _MaturityRow({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final daysRemaining = DateTimeService.daysFromToday(item.maturityDate);

    final (icon, tag) = switch (item.kind) {
      MaturityKind.fixedDeposit => (
          Icons.account_balance_outlined,
          DashboardStrings.fdTag,
        ),
      MaturityKind.recurringDeposit => (
          Icons.calendar_month_outlined,
          DashboardStrings.rdTag,
        ),
      MaturityKind.ppf => (Icons.savings_outlined, DashboardStrings.ppfTag),
      MaturityKind.insurance => (
          Icons.shield_outlined,
          DashboardStrings.insuranceTag,
        ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          AppCardIcon(icon: icon, size: 36),
          const SizedBox(width: 12),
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
                    const SizedBox(width: 8),
                    StatusBadge(label: tag),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  CommonStrings.joinDetails([
                    DateTimeService.formatLong(item.maturityDate),
                    item.detail,
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Money.formatWhole(item.amount),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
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
          if (item.fixedDeposit case final deposit?) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: () => renewFixedDeposit(context, ref, deposit),
              icon: const Icon(Icons.autorenew_rounded, size: 16),
              label: const Text(FixedDepositStrings.renew),
            ),
          ],
        ],
      ),
    );
  }
}

class _TdsWatchCard extends StatelessWidget {
  final List<TdsAlert> alerts;

  const _TdsWatchCard({required this.alerts});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: DashboardStrings.tdsWatch,
            description: DashboardStrings.tdsWatchHint(
              FinancialYear.current().label,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < alerts.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      CommonStrings.joinDetails([
                        alerts[i].person,
                        alerts[i].bank.bankName,
                      ]),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    DashboardStrings.tdsInterest(
                      Money.formatWhole(alerts[i].bank.depositInterest),
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  StatusBadge(
                    label: alerts[i].bank.tdsStatus == TdsStatus.over
                        ? InterestStrings.tdsOver
                        : InterestStrings.tdsNearing,
                    tone: StatusTone.alert,
                  ),
                ],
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
  final Widget? action;

  const _Notice({required this.message, this.isError = false, this.action});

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
            child: Text(message, style: TextStyle(fontSize: 12, color: tone)),
          ),
          if (action != null) ...[const SizedBox(width: 10), action!],
        ],
      ),
    );
  }
}
