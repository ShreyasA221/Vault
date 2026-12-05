import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/account_balances_provider.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/account_balance.dart';
import '../../models/app_bank.dart';
import '../../models/app_user.dart';
import '../../models/savings_account.dart';
import '../../shared/feedback.dart';
import '../../shared/info_field.dart';
import '../../shared/list_toolbar.dart';
import '../../shared/page_layout.dart';
import '../../shared/record_editors.dart';
import '../../shared/record_card.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';
import '../../shared/money.dart';
import 'balance_form.dart';

/// Built per frame because sorting by balance needs the recorded balances,
/// which live outside the account itself.
List<SortOption<SavingsAccount>> _sortOptionsFor(
  Map<int, AccountBalance> balances,
) {
  int balanceOf(SavingsAccount account) =>
      balances[account.id]?.balance ?? 0;

  return [
    SortOption(
      label: SortStrings.name,
      compare: (a, b) =>
          a.accountName.toLowerCase().compareTo(b.accountName.toLowerCase()),
    ),
    SortOption(
      label: BalanceStrings.balance,
      compare: (a, b) => balanceOf(a).compareTo(balanceOf(b)),
      defaultAscending: false,
    ),
    SortOption(
      label: AccountStrings.accountType,
      compare: (a, b) => a.accountType.label.compareTo(b.accountType.label),
    ),
    SortOption(
      label: DepositStrings.interestRate,
      compare: (a, b) => (a.interestRate ?? 0).compareTo(b.interestRate ?? 0),
      defaultAscending: false,
    ),
    SortOption(
      label: AccountStrings.openedOn,
      compare: (a, b) => (a.openedOn ?? DateTime(1900))
          .compareTo(b.openedOn ?? DateTime(1900)),
      defaultAscending: false,
    ),
  ];
}

class SavingsAccountsPage extends ConsumerStatefulWidget {
  const SavingsAccountsPage({super.key});

  @override
  ConsumerState<SavingsAccountsPage> createState() =>
      _SavingsAccountsPageState();
}

class _SavingsAccountsPageState extends ConsumerState<SavingsAccountsPage> {
  SortState<SavingsAccount> _sort = const SortState();
  bool _showClosed = false;

  Future<void> _showAccountDialog({SavingsAccount? account}) =>
      editSavingsAccount(context, ref, account: account);

  /// Records a balance, or edits [existing] when one is being corrected.
  ///
  /// Passing the entry matters: the dialog seeds its amount and month from
  /// it, so editing March shows March's figure rather than the latest one.
  Future<void> _recordBalance(
    SavingsAccount account, {
    AccountBalance? existing,
  }) async {
    final seed =
        existing ?? ref.read(accountBalancesProvider).value?[account.id];

    final result = await showDialog<BalanceFormResult>(
      context: context,
      builder: (_) => BalanceFormDialog(
        account: account,
        existing: seed,
        isEditing: existing != null,
      ),
    );

    if (result == null || !mounted) return;

    try {
      await ref.read(accountBalancesProvider.notifier).recordBalance(
            savingsAccountId: account.id!,
            balance: result.balance,
            month: result.month,
            recordedDate: result.recordedDate,
            notes: result.notes,
          );

      if (!mounted) return;

      showAppMessage(
        context,
        existing == null ? BalanceStrings.saved : BalanceStrings.updated,
      );
    } catch (e) {
      if (!mounted) return;

      showAppMessage(
        context,
        BalanceStrings.saveFailed(e),
        isError: true,
      );
    }
  }

  Future<void> _deleteBalance(AccountBalance entry) async {
    final confirmed = await confirm(
      context,
      title: BalanceStrings.deleteTitle,
      message: BalanceStrings.deleteMessage(
        DateTimeService.formatLong(entry.monthStart),
      ),
      confirmLabel: CommonStrings.delete,
      isDestructive: true,
    );

    if (!confirmed || !mounted) return;

    try {
      await ref
          .read(accountBalancesProvider.notifier)
          .deleteBalance(entry.id!);

      if (!mounted) return;

      showAppMessage(context, BalanceStrings.deleted);
    } catch (e) {
      if (!mounted) return;

      showAppMessage(
        context,
        BalanceStrings.deleteFailed(e),
        isError: true,
      );
    }
  }

  Future<void> _closeAccount(SavingsAccount account) =>
      closeSavingsAccount(context, ref, account);

  Future<void> _deleteAccount(SavingsAccount account) =>
      deleteSavingsAccount(context, ref, account);

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(savingsAccountsProvider).value;
    final banks = ref.watch(banksProvider).value;
    final users = ref.watch(usersProvider).value;

    return PageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeaderBar(
            description: AccountStrings.pageDescription,
            action: FilledButton.icon(
              onPressed: () => _showAccountDialog(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text(AccountStrings.addButton),
            ),
          ),
          Expanded(child: _buildBody(accounts, banks, users)),
        ],
      ),
    );
  }

  Widget _buildBody(
    List<SavingsAccount>? accounts,
    List<Bank>? banks,
    List<AppUser>? users,
  ) {
    if (accounts == null || banks == null || users == null) {
      final failed = ref.watch(savingsAccountsProvider).hasError ||
          ref.watch(banksProvider).hasError ||
          ref.watch(usersProvider).hasError;

      if (failed) {
        return ErrorStateView(
          title: AccountStrings.loadFailed,
          onRetry: () {
            ref.invalidate(savingsAccountsProvider);
            ref.invalidate(banksProvider);
            ref.invalidate(usersProvider);
          },
        );
      }

      return const LoadingStateView();
    }

    if (accounts.isEmpty) {
      return EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: AccountStrings.emptyTitle,
        message: AccountStrings.emptyMessage,
        actionLabel: AccountStrings.addButton,
        onAction: () => _showAccountDialog(),
      );
    }

    final bankMap = {
      for (final bank in banks)
        if (bank.id != null) bank.id!: bank,
    };

    final userMap = {for (final user in users) user.id: user};

    final activeCount = accounts.where((a) => a.isActive).length;

    final balances =
        ref.watch(accountBalancesProvider).value ?? const {};

    final sortOptions = _sortOptionsFor(balances);

    final visible = _sort.apply(
      _showClosed ? accounts : accounts.where((a) => a.isActive).toList(),
      sortOptions,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListToolbar<SavingsAccount>(
          summary: DepositStrings.summary(
            visible.length,
            activeCount,
            accounts.length,
          ),
          sortOptions: sortOptions,
          sortState: _sort,
          onSortChanged: (state) => setState(() => _sort = state),
          filterLabel: AccountStrings.showClosed,
          filterValue: _showClosed,
          onFilterChanged: (value) => setState(() => _showClosed = value),
        ),
        Expanded(
          child: visible.isEmpty
              ? EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: CommonStrings.nothingMatchesFilter,
                  message: DepositStrings.allHidden(
                    activeCount,
                    AccountStrings.showClosed,
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final account = visible[index];

                    return _SavingsAccountCard(
                      key: ValueKey(account.id),
                      account: account,
                      bank: bankMap[account.bankId],
                      users: userMap,
                      onRecordBalance: () => _recordBalance(account),
                      onEditBalance: (entry) =>
                          _recordBalance(account, existing: entry),
                      onDeleteBalance: _deleteBalance,
                      onEdit: () => _showAccountDialog(account: account),
                      onClose: () => _closeAccount(account),
                      onDelete: () => _deleteAccount(account),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _SavingsAccountCard extends ConsumerStatefulWidget {
  final SavingsAccount account;
  final Bank? bank;
  final Map<int, AppUser> users;
  final VoidCallback onRecordBalance;
  final ValueChanged<AccountBalance> onEditBalance;
  final ValueChanged<AccountBalance> onDeleteBalance;
  final VoidCallback onEdit;
  final VoidCallback onClose;
  final VoidCallback onDelete;

  const _SavingsAccountCard({
    super.key,
    required this.account,
    required this.bank,
    required this.users,
    required this.onRecordBalance,
    required this.onEditBalance,
    required this.onDeleteBalance,
    required this.onEdit,
    required this.onClose,
    required this.onDelete,
  });

  @override
  ConsumerState<_SavingsAccountCard> createState() =>
      _SavingsAccountCardState();
}

class _SavingsAccountCardState extends ConsumerState<_SavingsAccountCard> {
  /// The history drawer builds eagerly inside its tile, so the query is held
  /// back until the drawer is actually opened. Otherwise every card on the
  /// page would read its history on first paint.
  bool _historyOpened = false;

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final bank = widget.bank;
    final users = widget.users;

    final holdersAsync =
        ref.watch(savingsAccountHolderIdsProvider(account.id!));

    final balance = ref.watch(accountBalancesProvider).value?[account.id];

    final holderNames = (holdersAsync.value ?? const <int>[])
        .map((id) => users[id]?.name)
        .whereType<String>()
        .toList();

    final holderText = holdersAsync.isLoading
        ? AccountStrings.loadingHolders
        : holderNames.isEmpty
            ? AccountStrings.noHolders
            : DepositStrings.holders(holderNames.join(', '));

    final footnote = CommonStrings.joinDetails([
      holderText,
      if (balance != null)
        BalanceStrings.asOf(
          DateTimeService.formatLong(balance.monthStart),
        ),
    ]);

    return RecordCard(
      icon: Icons.account_balance_wallet_outlined,
      title: account.accountName,
      subtitle: bank == null
          ? DepositStrings.unknownBank
          : CommonStrings.joinDetails([
              bank.shortName,
              bank.branchName,
            ]),
      badge: StatusBadge(
        label: account.status.label,
        tone: account.isActive ? StatusTone.active : StatusTone.closed,
      ),
      fields: [
        InfoField(
          label: BalanceStrings.balance,
          value: balance == null
              ? CommonStrings.emptyValue
              : Money.format(balance.balance),
          emphasised: balance != null,
        ),
        InfoField(
          label: AccountStrings.accountNumber,
          value: account.maskedAccountNumber,
        ),
        InfoField(
          label: AccountStrings.type,
          value: account.accountType.label,
        ),
        InfoField(
          label: DepositStrings.fieldInterest,
          value: account.interestRate == null
              ? CommonStrings.emptyValue
              : '${account.interestRate!.toStringAsFixed(2)}%',
        ),
        InfoField(
          label: account.isActive
              ? AccountStrings.opened
              : AccountStrings.closed,
          value: account.isActive
              ? (account.openedOn == null
                  ? CommonStrings.emptyValue
                  : DateTimeService.formatLong(account.openedOn!))
              : (account.closedOn == null
                  ? CommonStrings.emptyValue
                  : DateTimeService.formatLong(account.closedOn!)),
        ),
      ],
      footnote: footnote,
      warning: account.isActive && balance == null
          ? BalanceStrings.notRecorded
          : null,
      expandableIcon: Icons.timeline_rounded,
      expandableTitle: BalanceStrings.history,
      expandableSubtitle: BalanceStrings.historyHint,
      onExpansionChanged: (expanded) {
        if (expanded && !_historyOpened) {
          setState(() => _historyOpened = true);
        }
      },
      expandable: _BalanceHistoryList(
        accountId: account.id!,
        enabled: _historyOpened,
        currentId: balance?.id,
        onEdit: widget.onEditBalance,
        onDelete: widget.onDeleteBalance,
      ),
      actions: [
        RecordActionsMenu(
          actions: [
            if (account.isActive)
              const RecordAction(
                value: 'balance',
                label: BalanceStrings.updateBalance,
                icon: Icons.savings_outlined,
              ),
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
          onSelected: (value) {
            switch (value) {
              case 'balance':
                widget.onRecordBalance();
              case 'edit':
                widget.onEdit();
              case 'close':
                widget.onClose();
              case 'delete':
                widget.onDelete();
            }
          },
        ),
      ],
    );
  }
}

/// Every balance recorded against one account, newest month first.
///
/// [enabled] stays false until the drawer is opened, so a page of cards does
/// not run one history query each on first paint.
class _BalanceHistoryList extends ConsumerWidget {
  final int accountId;
  final bool enabled;

  /// The entry that counts as the account's current balance.
  final int? currentId;

  final ValueChanged<AccountBalance> onEdit;
  final ValueChanged<AccountBalance> onDelete;

  const _BalanceHistoryList({
    required this.accountId,
    required this.enabled,
    required this.currentId,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!enabled) return const SizedBox.shrink();

    final historyAsync = ref.watch(accountBalanceHistoryProvider(accountId));

    return historyAsync.when(
      loading: () => const LoadingStateView(expand: false),
      error: (error, _) => ErrorStateView(
        title: BalanceStrings.historyLoadFailed,
        detail: '$error',
        onRetry: () => ref.invalidate(
          accountBalanceHistoryProvider(accountId),
        ),
        expand: false,
      ),
      data: (history) {
        if (history.isEmpty) {
          return const EmptyState(
            icon: Icons.timeline_rounded,
            title: BalanceStrings.noHistory,
            message: BalanceStrings.noHistoryHint,
            expand: false,
          );
        }

        return Column(
          children: [
            for (final entry in history)
              _BalanceHistoryRow(
                entry: entry,
                isCurrent: entry.id == currentId,
                onEdit: () => onEdit(entry),
                onDelete: () => onDelete(entry),
              ),
          ],
        );
      },
    );
  }
}

class _BalanceHistoryRow extends StatelessWidget {
  final AccountBalance entry;
  final bool isCurrent;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _BalanceHistoryRow({
    required this.entry,
    required this.isCurrent,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            Icons.circle,
            size: 8,
            color: isCurrent ? colors.primary : colors.outlineVariant,
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateTimeService.formatMonth(entry.monthStart),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  CommonStrings.joinDetails([
                    BalanceStrings.recordedOn,
                    DateTimeService.formatLong(entry.recordedDate),
                    if (entry.notes != null) entry.notes!,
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
          Expanded(
            flex: 2,
            child: Text(
              Money.format(entry.balance),
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 64,
            child: Align(
              alignment: Alignment.centerRight,
              child: isCurrent
                  ? const StatusBadge(
                      label: BalanceStrings.latest,
                      tone: StatusTone.active,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: BalanceStrings.editEntry,
            visualDensity: VisualDensity.compact,
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 17),
          ),
          IconButton(
            tooltip: BalanceStrings.deleteEntry,
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline,
              size: 17,
              color: colors.error,
            ),
          ),
        ],
      ),
    );
  }
}
