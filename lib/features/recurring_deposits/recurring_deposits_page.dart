import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/app_bank.dart';
import '../../models/app_user.dart';
import '../../models/recurring_deposit.dart';
import '../../shared/feedback.dart';
import '../../shared/info_field.dart';
import '../../shared/list_toolbar.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/record_editors.dart';
import '../../shared/record_card.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';

final _sortOptions = <SortOption<RecurringDeposit>>[
  SortOption(
    label: DepositStrings.maturityDate,
    compare: (a, b) => a.maturityDate.compareTo(b.maturityDate),
  ),
  SortOption(
    label: RecurringDepositStrings.monthlyInstallment,
    compare: (a, b) => a.monthlyInstallment.compareTo(b.monthlyInstallment),
    defaultAscending: false,
  ),
  SortOption(
    label: DepositStrings.fieldMaturityValue,
    compare: (a, b) => a.maturityAmount.compareTo(b.maturityAmount),
    defaultAscending: false,
  ),
  SortOption(
    label: DepositStrings.interestRate,
    compare: (a, b) => a.interestRate.compareTo(b.interestRate),
    defaultAscending: false,
  ),
  SortOption(
    label: DepositStrings.startDate,
    compare: (a, b) => a.startDate.compareTo(b.startDate),
    defaultAscending: false,
  ),
  SortOption(
    label: SortStrings.name,
    compare: (a, b) =>
        a.rdName.toLowerCase().compareTo(b.rdName.toLowerCase()),
  ),
];

class RecurringDepositsPage extends ConsumerStatefulWidget {
  const RecurringDepositsPage({super.key});

  @override
  ConsumerState<RecurringDepositsPage> createState() =>
      _RecurringDepositsPageState();
}

class _RecurringDepositsPageState
    extends ConsumerState<RecurringDepositsPage> {
  SortState<RecurringDeposit> _sort = const SortState();
  bool _showInactive = false;

  Future<void> _showDepositDialog({RecurringDeposit? deposit}) =>
      editRecurringDeposit(context, ref, deposit: deposit);

  Future<void> _changeStatus(
    RecurringDeposit deposit,
    RecurringDepositStatus status,
  ) =>
      changeRecurringDepositStatus(context, ref, deposit, status);

  Future<void> _deleteDeposit(RecurringDeposit deposit) =>
      removeRecurringDeposit(context, ref, deposit);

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

    final activeCount = deposits.where((d) => d.isActive).length;

    final visible = _sort.apply(
      _showInactive
          ? deposits
          : deposits.where((d) => d.isActive).toList(),
      _sortOptions,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListToolbar<RecurringDeposit>(
          summary: DepositStrings.summary(
            visible.length,
            activeCount,
            deposits.length,
          ),
          sortOptions: _sortOptions,
          sortState: _sort,
          onSortChanged: (state) => setState(() => _sort = state),
          filterLabel: DepositStrings.showInactive,
          filterValue: _showInactive,
          onFilterChanged: (value) => setState(() => _showInactive = value),
        ),
        Expanded(
          child: visible.isEmpty
              ? EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: CommonStrings.nothingMatchesFilter,
                  message: DepositStrings.allHidden(
                    activeCount,
                    DepositStrings.showInactive,
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final deposit = visible[index];

                    return _RecurringDepositCard(
                      key: ValueKey(deposit.id),
                      deposit: deposit,
                      bank: bankMap[deposit.bankId],
                      users: userMap,
                      onEdit: () => _showDepositDialog(deposit: deposit),
                      onDelete: () => _deleteDeposit(deposit),
                      onStatusChanged: (status) =>
                          _changeStatus(deposit, status),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _RecurringDepositCard extends ConsumerStatefulWidget {
  final RecurringDeposit deposit;
  final Bank? bank;
  final Map<int, AppUser> users;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<RecurringDepositStatus> onStatusChanged;

  const _RecurringDepositCard({
    super.key,
    required this.deposit,
    required this.bank,
    required this.users,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChanged,
  });

  @override
  ConsumerState<_RecurringDepositCard> createState() =>
      _RecurringDepositCardState();
}

class _RecurringDepositCardState
    extends ConsumerState<_RecurringDepositCard> {
  Future<List<RDInstallment>>? _installments;

  void _loadInstallments() {
    setState(() {
      _installments = ref
          .read(recurringDepositsProvider.notifier)
          .getInstallments(widget.deposit.id!);
    });
  }

  Future<void> _toggleInstallment(RDInstallment installment) async {
    try {
      final notifier = ref.read(recurringDepositsProvider.notifier);

      if (installment.isPaid) {
        await notifier.markInstallmentPending(installment.id!);
      } else {
        await notifier.markInstallmentPaid(installment.id!);
      }

      if (!mounted) return;

      _loadInstallments();
    } catch (e) {
      if (!mounted) return;

      showAppMessage(
        context,
        RecurringDepositStrings.installmentFailed(e),
        isError: true,
      );
    }
  }

  StatusTone get _tone => switch (widget.deposit.status) {
        RecurringDepositStatus.active => StatusTone.active,
        RecurringDepositStatus.matured => StatusTone.complete,
        RecurringDepositStatus.closed => StatusTone.closed,
        RecurringDepositStatus.prematurelyClosed => StatusTone.closed,
      };

  @override
  Widget build(BuildContext context) {
    final deposit = widget.deposit;

    final holderIds =
        ref.watch(recurringDepositHolderIdsProvider(deposit.id!)).value ??
            const <int>[];

    final holderNames = holderIds
        .map((id) => widget.users[id]?.name)
        .whereType<String>()
        .toList();

    final isOverdue = deposit.isActive &&
        DateTimeService.isBeforeToday(deposit.maturityDate);

    final footnote = CommonStrings.joinDetails([
      if (holderNames.isNotEmpty)
        DepositStrings.holders(holderNames.join(', ')),
      if (deposit.rdNumber?.isNotEmpty == true)
        RecurringDepositStrings.numberFootnote(deposit.rdNumber!),
    ]);

    return RecordCard(
      icon: Icons.calendar_month_outlined,
      title: deposit.rdName,
      subtitle: widget.bank == null
          ? DepositStrings.unknownBank
          : CommonStrings.joinDetails([
              widget.bank!.shortName,
              widget.bank!.branchName,
            ]),
      badge: StatusBadge(label: deposit.status.label, tone: _tone),
      fields: [
        InfoField(
          label: RecurringDepositStrings.fieldMonthly,
          value: Money.format(deposit.monthlyInstallment),
        ),
        InfoField(
          label: DepositStrings.fieldMaturityValue,
          value: Money.format(deposit.maturityAmount),
          emphasised: true,
        ),
        InfoField(
          label: DepositStrings.fieldInterest,
          value: '${deposit.interestRate.toStringAsFixed(2)}%',
        ),
        InfoField(
          label: DepositStrings.fieldMatures,
          value: DateTimeService.formatLong(deposit.maturityDate),
        ),
      ],
      footnote: footnote.isEmpty ? null : footnote,
      warning: isOverdue ? DepositStrings.overdueWarning : null,
      expandableTitle: RecurringDepositStrings.installments,
      expandableSubtitle: RecurringDepositStrings.installmentsHint,
      onExpansionChanged: (expanded) {
        if (expanded && _installments == null) _loadInstallments();
      },
      expandable: _InstallmentList(
        future: _installments,
        onToggle: _toggleInstallment,
      ),
      actions: [
        RecordActionsMenu(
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
                widget.onEdit();
              case 'matured':
                widget.onStatusChanged(RecurringDepositStatus.matured);
              case 'closed':
                widget.onStatusChanged(RecurringDepositStatus.closed);
              case 'premature':
                widget.onStatusChanged(
                  RecurringDepositStatus.prematurelyClosed,
                );
              case 'active':
                widget.onStatusChanged(RecurringDepositStatus.active);
              case 'delete':
                widget.onDelete();
            }
          },
        ),
      ],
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
