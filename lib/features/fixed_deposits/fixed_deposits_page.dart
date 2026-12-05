import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/fixed_deposits_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/app_bank.dart';
import '../../models/app_user.dart';
import '../../models/fixed_deposit.dart';
import '../../shared/info_field.dart';
import '../../shared/list_toolbar.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/record_editors.dart';
import '../../shared/record_card.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';

final _sortOptions = <SortOption<FixedDeposit>>[
  SortOption(
    label: DepositStrings.maturityDate,
    compare: (a, b) => a.maturityDate.compareTo(b.maturityDate),
  ),
  SortOption(
    label: DepositStrings.fieldPrincipal,
    compare: (a, b) => a.principalAmount.compareTo(b.principalAmount),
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
        a.fdName.toLowerCase().compareTo(b.fdName.toLowerCase()),
  ),
];

class FixedDepositsPage extends ConsumerStatefulWidget {
  const FixedDepositsPage({super.key});

  @override
  ConsumerState<FixedDepositsPage> createState() => _FixedDepositsPageState();
}

class _FixedDepositsPageState extends ConsumerState<FixedDepositsPage> {
  SortState<FixedDeposit> _sort = const SortState();
  bool _showInactive = false;

  Future<void> _showDepositDialog({FixedDeposit? deposit}) =>
      editFixedDeposit(context, ref, deposit: deposit);

  Future<void> _changeStatus(
    FixedDeposit deposit,
    FixedDepositStatus status,
  ) =>
      changeFixedDepositStatus(context, ref, deposit, status);

  Future<void> _deleteDeposit(FixedDeposit deposit) =>
      removeFixedDeposit(context, ref, deposit);

  @override
  Widget build(BuildContext context) {
    final depositsAsync = ref.watch(fixedDepositsProvider);
    final banksAsync = ref.watch(banksProvider);
    final usersAsync = ref.watch(usersProvider);

    final deposits = depositsAsync.value;
    final banks = banksAsync.value;
    final users = usersAsync.value;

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
          Expanded(
            child: _buildBody(deposits, banks, users),
          ),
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
        ListToolbar<FixedDeposit>(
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

                    return _FixedDepositCard(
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

class _FixedDepositCard extends ConsumerWidget {
  final FixedDeposit deposit;
  final Bank? bank;
  final Map<int, AppUser> users;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<FixedDepositStatus> onStatusChanged;

  const _FixedDepositCard({
    super.key,
    required this.deposit,
    required this.bank,
    required this.users,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChanged,
  });

  StatusTone get _tone => switch (deposit.status) {
        FixedDepositStatus.active => StatusTone.active,
        FixedDepositStatus.matured => StatusTone.complete,
        FixedDepositStatus.prematurelyClosed => StatusTone.closed,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holderIds =
        ref.watch(fixedDepositHolderIdsProvider(deposit.id!)).value ??
            const <int>[];

    final holderNames = holderIds
        .map((id) => users[id]?.name)
        .whereType<String>()
        .toList();

    final isOverdue = deposit.isActive &&
        DateTimeService.isBeforeToday(deposit.maturityDate);

    final footnote = CommonStrings.joinDetails([
      if (holderNames.isNotEmpty)
        DepositStrings.holders(holderNames.join(', ')),
      if (deposit.fdNumber?.isNotEmpty == true)
        FixedDepositStrings.numberFootnote(deposit.fdNumber!),
    ]);

    return RecordCard(
      icon: Icons.account_balance_outlined,
      title: deposit.fdName,
      subtitle: bank == null
          ? DepositStrings.unknownBank
          : CommonStrings.joinDetails([
              bank!.shortName,
              bank!.branchName,
            ]),
      badge: StatusBadge(label: deposit.status.label, tone: _tone),
      fields: [
        InfoField(
          label: DepositStrings.fieldPrincipal,
          value: Money.format(deposit.principalAmount),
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
                onEdit();
              case 'matured':
                onStatusChanged(FixedDepositStatus.matured);
              case 'closed':
                onStatusChanged(FixedDepositStatus.prematurelyClosed);
              case 'active':
                onStatusChanged(FixedDepositStatus.active);
              case 'delete':
                onDelete();
            }
          },
        ),
      ],
    );
  }
}
