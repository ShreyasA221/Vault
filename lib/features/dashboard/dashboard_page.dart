
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:vault/models/fixed_deposit.dart';
import 'package:vault/models/recurring_deposit.dart';
import 'package:vault/data/providers/fixed_deposits_provider.dart';
import 'package:vault/data/providers/recurring_deposits_provider.dart';

import 'summary_card.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixedDepositsAsync = ref.watch(fixedDepositsProvider);
    final recurringDepositsAsync = ref.watch(recurringDepositsProvider);

    return fixedDepositsAsync.when(
      loading: () => const _DashboardLoading(),
      error: (error, stack) => _DashboardError(
        message: 'Unable to load fixed deposits: $error',
      ),
      data: (fixedDeposits) {
        return recurringDepositsAsync.when(
          loading: () => const _DashboardLoading(),
          error: (error, stack) => _DashboardError(
            message: 'Unable to load recurring deposits: $error',
          ),
          data: (recurringDeposits) {
            return _DashboardContent(
              fixedDeposits: fixedDeposits,
              recurringDeposits: recurringDeposits,
            );
          },
        );
      },
    );
  }
}

class _DashboardContent extends StatelessWidget {
  final List<FixedDeposit> fixedDeposits;
  final List<RecurringDeposit> recurringDeposits;

  const _DashboardContent({
    required this.fixedDeposits,
    required this.recurringDeposits,
  });

  String _currency(int paise) {
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹ ',
      decimalDigits: 2,
    ).format(paise / 100);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final borderColor = theme.brightness == Brightness.dark
        ? const Color(0xFF343A40)
        : const Color(0xFFE8EAEC);

    final activeFDs = fixedDeposits
        .where((deposit) => deposit.status == FixedDepositStatus.active)
        .toList();

    final activeRDs = recurringDeposits
        .where((deposit) => deposit.status == RecurringDepositStatus.active)
        .toList();

    final fdPrincipal = activeFDs.fold<int>(
      0,
      (total, deposit) => total + deposit.principalAmount,
    );

    final fdMaturity = activeFDs.fold<int>(
      0,
      (total, deposit) => total + deposit.maturityAmount,
    );

    final fdExpectedInterest = fdMaturity - fdPrincipal;

    final rdMonthlyCommitment = activeRDs.fold<int>(
      0,
      (total, deposit) => total + deposit.monthlyInstallment,
    );

    final rdMaturity = activeRDs.fold<int>(
      0,
      (total, deposit) => total + deposit.maturityAmount,
    );

    final maturedFDs = fixedDeposits
        .where((deposit) => deposit.status == FixedDepositStatus.matured)
        .length;

    final maturedRDs = recurringDeposits
        .where((deposit) => deposit.status == RecurringDepositStatus.matured)
        .length;

    final today = DateUtils.dateOnly(DateTime.now());
    final thirtyDaysLater = today.add(const Duration(days: 30));

    final upcomingMaturities = <_MaturityItem>[
      ...activeFDs
          .where((deposit) {
            final date = DateUtils.dateOnly(deposit.maturityDate);
            return !date.isBefore(today) &&
                !date.isAfter(thirtyDaysLater);
          })
          .map(
            (deposit) => _MaturityItem(
              name: deposit.fdName,
              type: 'FD',
              maturityDate: deposit.maturityDate,
              amount: deposit.maturityAmount,
            ),
          ),
      ...activeRDs
          .where((deposit) {
            final date = DateUtils.dateOnly(deposit.maturityDate);
            return !date.isBefore(today) &&
                !date.isAfter(thirtyDaysLater);
          })
          .map(
            (deposit) => _MaturityItem(
              name: deposit.rdName,
              type: 'RD',
              maturityDate: deposit.maturityDate,
              amount: deposit.maturityAmount,
            ),
          ),
    ];

    upcomingMaturities.sort(
      (a, b) => a.maturityDate.compareTo(b.maturityDate),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Good evening',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Here is your family investment portfolio overview.',
            style: TextStyle(
              fontSize: 13,
              color: colors.onSurfaceVariant,
            ),
          ),

          const SizedBox(height: 30),

          Wrap(
            spacing: 18,
            runSpacing: 18,
            children: [
              SummaryCard(
                title: 'Total FD Principal',
                value: _currency(fdPrincipal),
                subtitle: 'Across active fixed deposits',
                icon: Icons.account_balance_wallet_outlined,
              ),
              SummaryCard(
                title: 'Expected FD Maturity',
                value: _currency(fdMaturity),
                subtitle: 'Principal + estimated interest',
                icon: Icons.trending_up_rounded,
              ),
              SummaryCard(
                title: 'Expected FD Interest',
                value: _currency(fdExpectedInterest),
                subtitle: 'Estimated interest on active FDs',
                icon: Icons.currency_rupee_rounded,
              ),
              SummaryCard(
                title: 'Active FDs',
                value: activeFDs.length.toString(),
                subtitle: 'Currently active fixed deposits',
                icon: Icons.receipt_long_outlined,
              ),
              SummaryCard(
                title: 'Monthly RD Commitment',
                value: _currency(rdMonthlyCommitment),
                subtitle: 'Total monthly installments',
                icon: Icons.calendar_month_outlined,
              ),
              SummaryCard(
                title: 'Expected RD Maturity',
                value: _currency(rdMaturity),
                subtitle: 'Across active recurring deposits',
                icon: Icons.savings_outlined,
              ),
              SummaryCard(
                title: 'Active RDs',
                value: activeRDs.length.toString(),
                subtitle: 'Currently active recurring deposits',
                icon: Icons.account_balance_outlined,
              ),
              SummaryCard(
                title: 'Upcoming Maturities',
                value: upcomingMaturities.length.toString(),
                subtitle: 'FDs and RDs within 30 days',
                icon: Icons.event_outlined,
              ),
              SummaryCard(
                title: 'Matured Deposits',
                value: (maturedFDs + maturedRDs).toString(),
                subtitle: '$maturedFDs FDs • $maturedRDs RDs',
                icon: Icons.task_alt_rounded,
              ),
            ],
          ),

          const SizedBox(height: 36),

          const Text(
            'Upcoming maturities',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Deposits maturing within the next 30 days',
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),

          const SizedBox(height: 14),

          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: upcomingMaturities.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_outlined,
                          size: 38,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No upcoming maturities',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          fixedDeposits.isEmpty && recurringDeposits.isEmpty
                              ? 'Your deposits will appear here once added.'
                              : 'There are no deposits maturing in the next 30 days.',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: upcomingMaturities.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      color: borderColor,
                    ),
                    itemBuilder: (context, index) {
                      final item = upcomingMaturities[index];

                      return _MaturityRow(
                        item: item,
                        currency: _currency,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _MaturityItem {
  final String name;
  final String type;
  final DateTime maturityDate;
  final int amount;

  const _MaturityItem({
    required this.name,
    required this.type,
    required this.maturityDate,
    required this.amount,
  });
}

class _MaturityRow extends StatelessWidget {
  final _MaturityItem item;
  final String Function(int) currency;

  const _MaturityRow({
    required this.item,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final daysRemaining = DateUtils.dateOnly(item.maturityDate)
        .difference(DateUtils.dateOnly(DateTime.now()))
        .inDays;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 15,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.account_balance_outlined,
              color: colors.primary,
              size: 20,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${item.type}  •  ${DateFormat('dd MMM yyyy').format(item.maturityDate)}',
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
                currency(item.amount),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                daysRemaining == 0
                    ? 'Matures today'
                    : daysRemaining == 1
                        ? 'Tomorrow'
                        : 'In $daysRemaining days',
                style: TextStyle(
                  fontSize: 11,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(),
    );
  }
}

class _DashboardError extends StatelessWidget {
  final String message;

  const _DashboardError({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 36,
              color: colors.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.error),
            ),
          ],
        ),
      ),
    );
  }
}
