import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/fixed_deposits_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/app_bank.dart';
import '../../models/app_user.dart';
import '../../models/fixed_deposit.dart';
import '../../shared/list_toolbar.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/record_card.dart';
import '../../shared/record_editors.dart';
import '../../shared/record_table.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';

class FixedDepositsPage extends ConsumerStatefulWidget {
  const FixedDepositsPage({super.key});

  @override
  ConsumerState<FixedDepositsPage> createState() => _FixedDepositsPageState();
}

class _FixedDepositsPageState extends ConsumerState<FixedDepositsPage> {
  bool _showInactive = false;
  String _search = '';

  Future<void> _showDepositDialog({FixedDeposit? deposit}) =>
      editFixedDeposit(context, ref, deposit: deposit);

  @override
  Widget build(BuildContext context) {
    final deposits = ref.watch(fixedDepositsProvider).value;
    final banks = ref.watch(banksProvider).value;
    final users = ref.watch(usersProvider).value;

    return PageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeaderBar(
            description: FixedDepositStrings.pageDescription,
            action: FilledButton.icon(
              onPressed: () => _showDepositDialog(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text(FixedDepositStrings.addButton),
            ),
          ),
          Expanded(child: _buildBody(deposits, banks, users)),
        ],
      ),
    );
  }

  Widget _buildBody(
    List<FixedDeposit>? deposits,
    List<Bank>? banks,
    List<AppUser>? users,
  ) {
    if (deposits == null || banks == null || users == null) {
      final failed = ref.watch(fixedDepositsProvider).hasError ||
          ref.watch(banksProvider).hasError ||
          ref.watch(usersProvider).hasError;

      if (failed) {
        return ErrorStateView(
          title: FixedDepositStrings.loadFailed,
          onRetry: () {
            ref.invalidate(fixedDepositsProvider);
            ref.invalidate(banksProvider);
            ref.invalidate(usersProvider);
          },
        );
      }

      return const LoadingStateView();
    }

    if (deposits.isEmpty) {
      return EmptyState(
        icon: Icons.account_balance_outlined,
        title: FixedDepositStrings.emptyTitle,
        message: FixedDepositStrings.emptyMessage,
        actionLabel: FixedDepositStrings.addButton,
        onAction: () => _showDepositDialog(),
      );
    }

    final bankMap = {
      for (final bank in banks)
        if (bank.id != null) bank.id!: bank,
    };
    final userMap = {for (final user in users) user.id: user};
    final holders =
        ref.watch(fixedDepositHoldersMapProvider).value ?? const {};
    final accounts = {
      for (final account
          in ref.watch(savingsAccountsProvider).value ?? const [])
        account.id: account,
    };

    String holderNames(FixedDeposit d) => (holders[d.id] ?? const <int>[])
        .map((id) => userMap[id]?.name)
        .whereType<String>()
        .join(', ');

    final activeCount = deposits.where((d) => d.isActive).length;

    final visible = deposits
        .where((d) => _showInactive || d.isActive)
        .where(
          (d) => matchesSearch(_search, [
            d.fdName,
            d.fdNumber,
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
        ListToolbar<FixedDeposit>(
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
              : RecordTable<FixedDeposit>(
                  rows: visible,
                  rowKey: (d) => d.id!,
                  initialSortColumn: 5,
                  onOpen: (d) => _showDepositDialog(deposit: d),
                  isMuted: (d) => !d.isActive,
                  isFlagged: (d) =>
                      d.isActive &&
                      DateTimeService.isBeforeToday(d.maturityDate),
                  columns: [
                    TableColumn(
                      label: ColumnStrings.name,
                      flex: 3,
                      sortValue: (d) => d.fdName.toLowerCase(),
                      cell: (d) => TwoLineCell(
                        primary: d.fdName,
                        secondary: d.fdNumber,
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
                      label: ColumnStrings.principal,
                      numeric: true,
                      sortValue: (d) => d.principalAmount,
                      cell: (d) => Text(Money.formatWhole(d.principalAmount)),
                      total: (rows) => Money.formatWhole(
                        rows
                            .where((d) => d.isActive)
                            .fold(0, (sum, d) => sum + d.principalAmount),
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
                            d.fdNumber ?? CommonStrings.emptyValue,
                        ColumnStrings.payout: d.interestPayout.label,
                        FixedDepositStrings.compounding:
                            d.compoundingFrequency.label,
                        ColumnStrings.linkedAccount:
                            accounts[d.linkedSavingsAccountId]?.accountName ??
                                CommonStrings.emptyValue,
                        ColumnStrings.autoRenewal: d.autoRenewal
                            ? ColumnStrings.yes
                            : ColumnStrings.no,
                        if (d.closedOn != null)
                          ColumnStrings.closedOn:
                              DateTimeService.formatLong(d.closedOn!),
                      }),
                      const SizedBox(height: 12),
                      NotesDetail(d.notes),
                    ],
                  ),
                  actions: (d) => _FixedDepositActions(deposit: d),
                ),
        ),
      ],
    );
  }
}

StatusTone _toneOf(FixedDepositStatus status) => switch (status) {
      FixedDepositStatus.active => StatusTone.active,
      FixedDepositStatus.matured => StatusTone.complete,
      FixedDepositStatus.prematurelyClosed => StatusTone.closed,
    };

class _FixedDepositActions extends ConsumerWidget {
  final FixedDeposit deposit;

  const _FixedDepositActions({required this.deposit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RecordActionsMenu(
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
        if (!deposit.isMatured)
          const RecordAction(
            value: 'matured',
            label: DepositStrings.markMatured,
            icon: Icons.task_alt_rounded,
          ),
        if (deposit.isActive)
          const RecordAction(
            value: 'closed',
            label: DepositStrings.markPrematurelyClosed,
            icon: Icons.lock_clock_outlined,
          ),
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
            editFixedDeposit(context, ref, deposit: deposit);
          case 'renew':
            renewFixedDeposit(context, ref, deposit);
          case 'matured':
            changeFixedDepositStatus(
              context,
              ref,
              deposit,
              FixedDepositStatus.matured,
            );
          case 'closed':
            changeFixedDepositStatus(
              context,
              ref,
              deposit,
              FixedDepositStatus.prematurelyClosed,
            );
          case 'active':
            changeFixedDepositStatus(
              context,
              ref,
              deposit,
              FixedDepositStatus.active,
            );
          case 'delete':
            removeFixedDeposit(context, ref, deposit);
        }
      },
    );
  }
}
