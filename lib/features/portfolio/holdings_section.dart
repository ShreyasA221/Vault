import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../models/app_bank.dart';
import '../../app/services/investment_value.dart';
import '../../data/providers/investments_provider.dart';
import '../../models/fixed_deposit.dart';
import '../../models/investment.dart';
import '../investments/investment_editors.dart';
import '../../models/recurring_deposit.dart';
import '../../models/savings_account.dart';
import '../../shared/app_card.dart';
import '../../shared/money.dart';
import '../../shared/record_card.dart';
import '../../shared/record_editors.dart';
import '../../shared/record_table.dart';
import '../../shared/status_badge.dart';
import '../../data/providers/account_balances_provider.dart';

/// The records behind one portfolio row, as compact editable lines.
///
/// A drill-down wants the whole holding on one screen, so these are lines
/// rather than the full cards the list pages use. Every line opens the same
/// form the list pages open, through [record_editors], so a change made here
/// behaves exactly as it would there.
class HoldingsSection extends ConsumerWidget {
  final String title;
  final int count;
  final int total;
  final List<Widget> rows;

  const HoldingsSection({
    super.key,
    required this.title,
    required this.count,
    required this.total,
    required this.rows,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    if (rows.isEmpty) return const SizedBox.shrink();

    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      PortfolioStrings.recordCount(count),
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                Money.format(total),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final row in rows) ...[
            Divider(height: 1, color: colors.outlineVariant),
            row,
          ],
        ],
      ),
    );
  }
}

/// One savings account, with the actions the accounts page offers.
class AccountHoldingRow extends ConsumerWidget {
  final SavingsAccount account;
  final Bank? bank;

  const AccountHoldingRow({
    super.key,
    required this.account,
    required this.bank,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(accountBalancesProvider).value?[account.id];

    return _HoldingRow(
      title: account.accountName,
      notes: account.notes,
      subtitle: CommonStrings.joinDetails([
        bank?.shortName ?? DepositStrings.unknownBank,
        account.maskedAccountNumber,
        account.accountType.label,
      ]),
      amount: balance?.balance,
      amountMissing: BalanceStrings.notRecorded,
      badge: StatusBadge(
        label: account.status.label,
        tone: account.isActive ? StatusTone.active : StatusTone.closed,
      ),
      actions: [
        const RecordAction(
          value: 'edit',
          label: CommonStrings.edit,
          icon: Icons.edit_outlined,
        ),
        if (account.isActive)
          const RecordAction(
            value: 'close',
            label: AccountStrings.closeConfirm,
            icon: Icons.lock_outline_rounded,
          ),
        const RecordAction(
          value: 'delete',
          label: CommonStrings.delete,
          icon: Icons.delete_outline,
          isDestructive: true,
          separatorBefore: true,
        ),
      ],
      onSelected: (value) => switch (value) {
        'edit' => editSavingsAccount(context, ref, account: account),
        'close' => closeSavingsAccount(context, ref, account),
        _ => deleteSavingsAccount(context, ref, account),
      },
      onTap: () => editSavingsAccount(context, ref, account: account),
    );
  }
}

/// One fixed deposit, with the actions the deposits page offers.
class FixedDepositHoldingRow extends ConsumerWidget {
  final FixedDeposit deposit;
  final Bank? bank;

  const FixedDepositHoldingRow({
    super.key,
    required this.deposit,
    required this.bank,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = switch (deposit.status) {
      FixedDepositStatus.active => StatusTone.active,
      FixedDepositStatus.matured => StatusTone.complete,
      FixedDepositStatus.prematurelyClosed => StatusTone.closed,
    };

    return _HoldingRow(
      title: deposit.fdName,
      notes: deposit.notes,
      subtitle: CommonStrings.joinDetails([
        bank?.shortName ?? DepositStrings.unknownBank,
        '${deposit.interestRate.toStringAsFixed(2)}%',
        DepositStrings.maturesOn(
          DateTimeService.formatLong(deposit.maturityDate),
        ),
      ]),
      amount: deposit.principalAmount,
      badge: StatusBadge(label: deposit.status.label, tone: tone),
      isOverdue: deposit.isActive &&
          DateTimeService.isBeforeToday(deposit.maturityDate),
      actions: [
        const RecordAction(
          value: 'edit',
          label: CommonStrings.edit,
          icon: Icons.edit_outlined,
        ),
        if (deposit.status != FixedDepositStatus.prematurelyClosed)
          const RecordAction(
            value: 'renew',
            label: FixedDepositStrings.renew,
            icon: Icons.autorenew_rounded,
          ),
        if (deposit.isActive)
          const RecordAction(
            value: 'matured',
            label: DepositStrings.markMatured,
            icon: Icons.task_alt_rounded,
          ),
        if (!deposit.isActive)
          const RecordAction(
            value: 'active',
            label: DepositStrings.reopenActive,
            icon: Icons.undo_rounded,
          ),
        const RecordAction(
          value: 'delete',
          label: CommonStrings.delete,
          icon: Icons.delete_outline,
          isDestructive: true,
          separatorBefore: true,
        ),
      ],
      onSelected: (value) => switch (value) {
        'edit' => editFixedDeposit(context, ref, deposit: deposit),
        'renew' => renewFixedDeposit(context, ref, deposit),
        'matured' => changeFixedDepositStatus(
            context,
            ref,
            deposit,
            FixedDepositStatus.matured,
          ),
        'active' => changeFixedDepositStatus(
            context,
            ref,
            deposit,
            FixedDepositStatus.active,
          ),
        _ => removeFixedDeposit(context, ref, deposit),
      },
      onTap: () => editFixedDeposit(context, ref, deposit: deposit),
    );
  }
}

/// One recurring deposit, with the actions the deposits page offers.
class RecurringDepositHoldingRow extends ConsumerWidget {
  final RecurringDeposit deposit;
  final Bank? bank;
  final int paidSoFar;

  const RecurringDepositHoldingRow({
    super.key,
    required this.deposit,
    required this.bank,
    required this.paidSoFar,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = switch (deposit.status) {
      RecurringDepositStatus.active => StatusTone.active,
      RecurringDepositStatus.matured => StatusTone.complete,
      _ => StatusTone.closed,
    };

    return _HoldingRow(
      title: deposit.rdName,
      notes: deposit.notes,
      subtitle: CommonStrings.joinDetails([
        bank?.shortName ?? DepositStrings.unknownBank,
        '${deposit.interestRate.toStringAsFixed(2)}%',
        RecurringDepositStrings.perMonth(
          Money.formatWhole(deposit.monthlyInstallment),
        ),
      ]),
      amount: paidSoFar,
      badge: StatusBadge(label: deposit.status.label, tone: tone),
      isOverdue: deposit.isActive &&
          DateTimeService.isBeforeToday(deposit.maturityDate),
      actions: [
        const RecordAction(
          value: 'edit',
          label: CommonStrings.edit,
          icon: Icons.edit_outlined,
        ),
        if (deposit.isActive)
          const RecordAction(
            value: 'matured',
            label: DepositStrings.markMatured,
            icon: Icons.task_alt_rounded,
          ),
        if (!deposit.isActive)
          const RecordAction(
            value: 'active',
            label: DepositStrings.reopenActive,
            icon: Icons.undo_rounded,
          ),
        const RecordAction(
          value: 'delete',
          label: CommonStrings.delete,
          icon: Icons.delete_outline,
          isDestructive: true,
          separatorBefore: true,
        ),
      ],
      onSelected: (value) => switch (value) {
        'edit' => editRecurringDeposit(context, ref, deposit: deposit),
        'matured' => changeRecurringDepositStatus(
            context,
            ref,
            deposit,
            RecurringDepositStatus.matured,
          ),
        'active' => changeRecurringDepositStatus(
            context,
            ref,
            deposit,
            RecurringDepositStatus.active,
          ),
        _ => removeRecurringDeposit(context, ref, deposit),
      },
      onTap: () => editRecurringDeposit(context, ref, deposit: deposit),
    );
  }
}

/// One PPF, EPF, policy or piece of gold or silver.
class InvestmentHoldingRow extends ConsumerWidget {
  final Investment investment;

  const InvestmentHoldingRow({super.key, required this.investment});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = investment;
    final rates = ref.watch(metalRatesProvider).value ?? const MetalRates();

    return _HoldingRow(
      title: i.name,
      notes: i.notes,
      subtitle: CommonStrings.joinDetails([
        i.kind == InvestmentKind.metal
            ? '${i.metal?.label ?? ''} ${i.purity?.databaseValue ?? ''}'
            : i.kind.label,
        if (i.institution != null) i.institution!,
        if (i.weightGrams != null) InvestmentStrings.grams(i.weightGrams!),
        if (i.maturityDate != null)
          DepositStrings.maturesOn(DateTimeService.formatLong(i.maturityDate!)),
      ]),
      amount: InvestmentValue.worth(i, rates),
      badge: StatusBadge(
        label: i.status.label,
        tone: i.isActive ? StatusTone.active : StatusTone.closed,
      ),
      actions: [
        const RecordAction(
          value: 'edit',
          label: CommonStrings.edit,
          icon: Icons.edit_outlined,
        ),
        const RecordAction(
          value: 'delete',
          label: CommonStrings.delete,
          icon: Icons.delete_outline,
          isDestructive: true,
          separatorBefore: true,
        ),
      ],
      onSelected: (value) => switch (value) {
        'edit' => editInvestment(context, ref, investment: i),
        _ => removeInvestment(context, ref, i),
      },
      onTap: () => editInvestment(context, ref, investment: i),
    );
  }
}

/// The shared line: name, where it sits, what it holds, and its actions.
class _HoldingRow extends StatelessWidget {
  final String title;
  final String subtitle;

  /// Shown as a note marker beside the title, in full on hover.
  final String? notes;

  /// `null` renders [amountMissing] instead of a figure.
  final int? amount;
  final String? amountMissing;

  final StatusBadge badge;
  final bool isOverdue;
  final List<RecordAction> actions;
  final ValueChanged<String> onSelected;
  final VoidCallback onTap;

  const _HoldingRow({
    required this.title,
    required this.subtitle,
    this.notes,
    required this.amount,
    this.amountMissing,
    required this.badge,
    this.isOverdue = false,
    required this.actions,
    required this.onSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              flex: 4,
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
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (notes?.trim().isNotEmpty == true) ...[
                        const SizedBox(width: 10),
                        Flexible(child: NotesCell(notes)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: isOverdue ? colors.error : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Text(
                amount == null
                    ? (amountMissing ?? CommonStrings.emptyValue)
                    : Money.format(amount!),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: amount == null
                      ? FontWeight.w400
                      : FontWeight.w600,
                  color: amount == null
                      ? colors.onSurfaceVariant
                      : colors.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 96,
              child: Align(alignment: Alignment.centerRight, child: badge),
            ),
            RecordActionsMenu(actions: actions, onSelected: onSelected),
          ],
        ),
      ),
    );
  }
}
