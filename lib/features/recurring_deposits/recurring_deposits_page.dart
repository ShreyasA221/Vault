import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/app_bank.dart';
import '../../models/app_user.dart';
import '../../models/recurring_deposit.dart';
import '../../shared/feedback.dart';
import '../../shared/list_toolbar.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/record_card.dart';
import '../../shared/record_editors.dart';
import '../../shared/record_table.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';

class RecurringDepositsPage extends ConsumerStatefulWidget {
  const RecurringDepositsPage({super.key});

  @override
  ConsumerState<RecurringDepositsPage> createState() =>
      _RecurringDepositsPageState();
}

class _RecurringDepositsPageState
    extends ConsumerState<RecurringDepositsPage> {
  bool _showInactive = false;
  String _search = '';

  Future<void> _showDepositDialog({RecurringDeposit? deposit}) =>
      editRecurringDeposit(context, ref, deposit: deposit);

  @override
  Widget build(BuildContext context) {
    final deposits = ref.watch(recurringDepositsProvider).value;
    final banks = ref.watch(banksProvider).value;
    final users = ref.watch(usersProvider).value;

    return PageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeaderBar(
            description: RecurringDepositStrings.pageDescription,
            action: FilledButton.icon(
              onPressed: () => _showDepositDialog(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text(RecurringDepositStrings.addButton),
            ),
          ),
          Expanded(child: _buildBody(deposits, banks, users)),
        ],
      ),
    );
  }

  Widget _buildBody(
    List<RecurringDeposit>? deposits,
    List<Bank>? banks,
    List<AppUser>? users,
  ) {
    if (deposits == null || banks == null || users == null) {
      final failed = ref.watch(recurringDepositsProvider).hasError ||
          ref.watch(banksProvider).hasError ||
          ref.watch(usersProvider).hasError;

      if (failed) {
        return ErrorStateView(
          title: RecurringDepositStrings.loadFailed,
          onRetry: () {
            ref.invalidate(recurringDepositsProvider);
            ref.invalidate(banksProvider);
            ref.invalidate(usersProvider);
          },
        );
      }

      return const LoadingStateView();
    }

    if (deposits.isEmpty) {
      return EmptyState(
        icon: Icons.calendar_month_outlined,
        title: RecurringDepositStrings.emptyTitle,
        message: RecurringDepositStrings.emptyMessage,
        actionLabel: RecurringDepositStrings.addButton,
        onAction: () => _showDepositDialog(),
      );
    }

    final bankMap = {
      for (final bank in banks)
        if (bank.id != null) bank.id!: bank,
    };
    final userMap = {for (final user in users) user.id: user};
    final holders =
        ref.watch(recurringDepositHoldersMapProvider).value ?? const {};
    final progress =
        ref.watch(recurringDepositProgressProvider).value ?? const {};
    final accounts = {
      for (final account
          in ref.watch(savingsAccountsProvider).value ?? const [])
        account.id: account,
    };

    String holderNames(RecurringDeposit d) =>
        (holders[d.id] ?? const <int>[])
            .map((id) => userMap[id]?.name)
            .whereType<String>()
            .join(', ');

    RecurringDepositProgress progressOf(RecurringDeposit d) =>
        progress[d.id] ?? RecurringDepositProgress.empty;

    int paidOf(RecurringDeposit d) => progressOf(d).paidAmount;

    final activeCount = deposits.where((d) => d.isActive).length;

    final visible = deposits
        .where((d) => _showInactive || d.isActive)
        .where(
          (d) => matchesSearch(_search, [
            d.rdName,
            d.rdNumber,
            bankMap[d.bankId]?.bankName,
            bankMap[d.bankId]?.displayName,
            holderNames(d),
            d.notes,
          ]),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListToolbar<RecurringDeposit>(
          summary: DepositStrings.summary(
            visible.length,
            activeCount,
            deposits.length,
          ),
          onSearchChanged: (value) => setState(() => _search = value),
          filterLabel: DepositStrings.showInactive,
          filterValue: _showInactive,
          onFilterChanged: (value) => setState(() => _showInactive = value),
        ),
        Expanded(
          child: visible.isEmpty
              ? EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: _search.isEmpty
                      ? CommonStrings.nothingMatchesFilter
                      : CommonStrings.noMatches(_search),
                  message: DepositStrings.allHidden(
                    activeCount,
                    DepositStrings.showInactive,
                  ),
                )
              : RecordTable<RecurringDeposit>(
                  rows: visible,
                  rowKey: (d) => d.id!,
                  initialSortColumn: 6,
                  onOpen: (d) => _showDepositDialog(deposit: d),
                  isMuted: (d) => !d.isActive,
                  isFlagged: (d) =>
                      d.isActive &&
                      DateTimeService.isBeforeToday(d.maturityDate),
                  columns: [
                    TableColumn(
                      label: ColumnStrings.name,
                      flex: 3,
                      sortValue: (d) => d.rdName.toLowerCase(),
                      cell: (d) => TwoLineCell(
                        primary: d.rdName,
                        secondary: d.rdNumber,
                        bold: true,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.bank,
                      sortValue: (d) =>
                          bankMap[d.bankId]?.shortName.toLowerCase(),
                      cell: (d) => TwoLineCell(
                        primary: bankMap[d.bankId]?.shortName ??
                            DepositStrings.unknownBank,
                        secondary: bankMap[d.bankId]?.branchName,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.holders,
                      sortValue: (d) => holderNames(d).toLowerCase(),
                      cell: (d) => TextCell(holderNames(d)),
                    ),
                    TableColumn(
                      label: ColumnStrings.monthly,
                      numeric: true,
                      sortValue: (d) => d.monthlyInstallment,
                      cell: (d) => Text(Money.formatWhole(d.monthlyInstallment)),
                      total: (rows) => Money.formatWhole(
                        rows
                            .where((d) => d.isActive)
                            .fold(0, (sum, d) => sum + d.monthlyInstallment),
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.rate,
                      flex: 1,
                      numeric: true,
                      sortValue: (d) => d.interestRate,
                      cell: (d) =>
                          Text('${d.interestRate.toStringAsFixed(2)}%'),
                    ),
                    TableColumn(
                      label: ColumnStrings.paidSoFar,
                      numeric: true,
                      sortValue: paidOf,
                      cell: (d) {
                        final p = progressOf(d);

                        return TwoLineCell(
                          primary: Money.formatWhole(p.paidAmount),
                          secondary: RecurringDepositStrings.progressLine(
                            p.paidCount,
                            p.totalCount,
                            p.missedCount,
                          ),
                          secondaryColor: d.isActive && p.missedCount > 0
                              ? Theme.of(context).colorScheme.error
                              : null,
                        );
                      },
                      total: (rows) => Money.formatWhole(
                        rows
                            .where((d) => d.isActive)
                            .fold(0, (sum, d) => sum + paidOf(d)),
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.nextInstallment,
                      sortValue: (d) =>
                          d.isActive ? progressOf(d).nextDueDate : null,
                      cell: (d) {
                        final p = progressOf(d);
                        final next = p.nextDueDate;

                        if (!d.isActive || next == null) {
                          return TextCell(
                            p.isComplete
                                ? RecurringDepositStrings.allPaid
                                : CommonStrings.emptyValue,
                          );
                        }

                        return TwoLineCell(
                          primary: RecurringDepositStrings.nextDue(
                            Money.formatWhole(p.nextDueAmount ?? 0),
                            DateTimeService.formatDayMonth(next),
                          ),
                          secondary: d.autoDebit
                              ? RecurringDepositStrings.autoDebitTag
                              : RecurringDepositStrings.manualTag,
                        );
                      },
                    ),
                    TableColumn(
                      label: ColumnStrings.matures,
                      sortValue: (d) => d.maturityDate,
                      cell: (d) => MaturityCell(
                        date: d.maturityDate,
                        isActive: d.isActive,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.maturityValue,
                      numeric: true,
                      sortValue: (d) => d.maturityAmount,
                      cell: (d) => Text(
                        Money.formatWhole(d.maturityAmount),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      total: (rows) => Money.formatWhole(
                        rows
                            .where((d) => d.isActive)
                            .fold(0, (sum, d) => sum + d.maturityAmount),
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.status,
                      sortValue: (d) => d.status.index,
                      cell: (d) => StatusBadge(
                        label: d.status.label,
                        tone: _toneOf(d.status),
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.notes,
                      flex: 3,
                      sortValue: (d) => d.notes?.toLowerCase(),
                      cell: (d) => NotesCell(d.notes),
                    ),
                  ],
                  details: (d) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DetailFacts({
                        ColumnStrings.started:
                            DateTimeService.formatLong(d.startDate),
                        ColumnStrings.number:
                            d.rdNumber ?? CommonStrings.emptyValue,
                        ColumnStrings.dueDay:
                            '${d.installmentDay ?? d.startDate.day}',
                        ColumnStrings.linkedAccount:
                            accounts[d.linkedSavingsAccountId]?.accountName ??
                                CommonStrings.emptyValue,
                        ColumnStrings.autoDebit:
                            d.autoDebit ? ColumnStrings.yes : ColumnStrings.no,
                        if (d.closedOn != null)
                          ColumnStrings.closedOn:
                              DateTimeService.formatLong(d.closedOn!),
                      }),
                      const SizedBox(height: 12),
                      NotesDetail(d.notes),
                      const SizedBox(height: 14),
                      _InstallmentsPanel(deposit: d),
                    ],
                  ),
                  actions: (d) => _RecurringDepositActions(deposit: d),
                ),
        ),
      ],
    );
  }
}

StatusTone _toneOf(RecurringDepositStatus status) => switch (status) {
      RecurringDepositStatus.active => StatusTone.active,
      RecurringDepositStatus.matured => StatusTone.complete,
      RecurringDepositStatus.closed => StatusTone.closed,
      RecurringDepositStatus.prematurelyClosed => StatusTone.closed,
    };

class _RecurringDepositActions extends ConsumerWidget {
  final RecurringDeposit deposit;

  const _RecurringDepositActions({required this.deposit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void setStatus(RecurringDepositStatus status) =>
        changeRecurringDepositStatus(context, ref, deposit, status);

    return RecordActionsMenu(
      actions: [
        const RecordAction(
          value: 'edit',
          label: CommonStrings.edit,
          icon: Icons.edit_outlined,
        ),
        if (!deposit.isMatured)
          const RecordAction(
            value: 'matured',
            label: DepositStrings.markMatured,
            icon: Icons.task_alt_rounded,
          ),
        if (deposit.isActive) ...[
          const RecordAction(
            value: 'closed',
            label: DepositStrings.markClosed,
            icon: Icons.do_not_disturb_on_outlined,
          ),
          const RecordAction(
            value: 'premature',
            label: DepositStrings.markPrematurelyClosed,
            icon: Icons.lock_clock_outlined,
          ),
        ],
        if (!deposit.isActive)
          const RecordAction(
            value: 'active',
            label: DepositStrings.reopenActive,
            icon: Icons.restart_alt_rounded,
          ),
        const RecordAction(
          value: 'delete',
          label: CommonStrings.delete,
          icon: Icons.delete_outline,
          isDestructive: true,
          separatorBefore: true,
        ),
      ],
      onSelected: (value) {
        switch (value) {
          case 'edit':
            editRecurringDeposit(context, ref, deposit: deposit);
          case 'matured':
            setStatus(RecurringDepositStatus.matured);
          case 'closed':
            setStatus(RecurringDepositStatus.closed);
          case 'premature':
            setStatus(RecurringDepositStatus.prematurelyClosed);
          case 'active':
            setStatus(RecurringDepositStatus.active);
          case 'delete':
            removeRecurringDeposit(context, ref, deposit);
        }
      },
    );
  }
}

/// An RD's installments, loaded when its row is opened, with paid/unpaid
/// toggles.
class _InstallmentsPanel extends ConsumerStatefulWidget {
  final RecurringDeposit deposit;

  const _InstallmentsPanel({required this.deposit});

  @override
  ConsumerState<_InstallmentsPanel> createState() => _InstallmentsPanelState();
}

class _InstallmentsPanelState extends ConsumerState<_InstallmentsPanel> {
  late Future<List<RDInstallment>> _installments = _load();

  Future<List<RDInstallment>> _load() => ref
      .read(recurringDepositsProvider.notifier)
      .getInstallments(widget.deposit.id!);

  Future<void> _toggleInstallment(RDInstallment installment) async {
    try {
      final notifier = ref.read(recurringDepositsProvider.notifier);

      if (installment.isPaid) {
        await notifier.markInstallmentPending(installment.id!);
      } else {
        // Interest is estimated from the day the money went in, which is
        // often not today when catching up on past installments.
        final today = DateTimeService.today();
        final due = installment.dueDate;
        final start = DateTimeService.dateOnly(widget.deposit.startDate);

        final paidOn = await showDatePicker(
          context: context,
          helpText: RecurringDepositStrings.paidOnPrompt,
          initialDate: due.isAfter(today) ? today : due,
          firstDate: start.isAfter(today) ? today : start,
          lastDate: today,
          initialEntryMode: DatePickerEntryMode.input,
        );

        if (paidOn == null || !mounted) return;

        await notifier.markInstallmentPaid(installment.id!, paidOn);
      }

      if (!mounted) return;

      setState(() => _installments = _load());
    } catch (e) {
      if (!mounted) return;

      showAppMessage(
        context,
        RecurringDepositStrings.installmentFailed(e),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _InstallmentList(
      future: _installments,
      onToggle: _toggleInstallment,
    );
  }
}

class _InstallmentList extends StatelessWidget {
  final Future<List<RDInstallment>>? future;
  final ValueChanged<RDInstallment> onToggle;

  const _InstallmentList({
    required this.future,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    if (future == null) return const LoadingStateView(expand: false);

    return FutureBuilder<List<RDInstallment>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingStateView(expand: false);
        }

        if (snapshot.hasError) {
          return ErrorStateView(
            title: RecurringDepositStrings.installmentsLoadFailed,
            detail: '${snapshot.error}',
            expand: false,
          );
        }

        final installments = snapshot.data ?? const <RDInstallment>[];

        if (installments.isEmpty) {
          return const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: RecurringDepositStrings.noInstallments,
            message: RecurringDepositStrings.noInstallmentsHint,
            expand: false,
          );
        }

        final paid = installments.where((i) => i.isPaid).length;
        final missed = installments.where((i) => i.isMissed).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      RecurringDepositStrings.installmentProgress(
                        paid,
                        installments.length,
                        missed,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: missed > 0
                            ? colors.error
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 120,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: paid / installments.length,
                        minHeight: 5,
                        backgroundColor: colors.surfaceContainerHighest,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final installment in installments)
              _InstallmentRow(
                installment: installment,
                onToggle: () => onToggle(installment),
              ),
          ],
        );
      },
    );
  }
}

class _InstallmentRow extends StatelessWidget {
  final RDInstallment installment;
  final VoidCallback onToggle;

  const _InstallmentRow({
    required this.installment,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final (label, tone, icon) = installment.isPaid
        ? (
            RDInstallmentStatus.paid.label,
            StatusTone.complete,
            Icons.check_circle_outline,
          )
        : installment.isMissed
            ? (
                RecurringDepositStrings.missed,
                StatusTone.alert,
                Icons.warning_amber_rounded,
              )
            : (
                RDInstallmentStatus.pending.label,
                StatusTone.closed,
                Icons.schedule_outlined,
              );

    final accent = switch (tone) {
      StatusTone.complete => colors.primary,
      StatusTone.alert => colors.error,
      _ => colors.onSurfaceVariant,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 19, color: accent),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  installment.installmentMonth,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  RecurringDepositStrings.installmentDue(
                    DateTimeService.formatLong(installment.dueDate),
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              Money.format(installment.amountDue),
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 74,
            child: Align(
              alignment: Alignment.centerRight,
              child: StatusBadge(label: label, tone: tone),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: installment.isPaid
                ? RecurringDepositStrings.markPending
                : RecurringDepositStrings.markPaid,
            visualDensity: VisualDensity.compact,
            onPressed: onToggle,
            icon: Icon(
              installment.isPaid
                  ? Icons.undo_rounded
                  : Icons.check_circle_outline,
              size: 19,
            ),
          ),
        ],
      ),
    );
  }
}
