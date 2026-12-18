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
import '../../shared/list_toolbar.dart';
import '../../shared/page_layout.dart';
import '../../shared/record_editors.dart';
import '../../shared/record_card.dart';
import '../../shared/record_table.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';
import '../../shared/money.dart';
import 'balance_form.dart';

class SavingsAccountsPage extends ConsumerStatefulWidget {
  const SavingsAccountsPage({super.key});

  @override
  ConsumerState<SavingsAccountsPage> createState() =>
      _SavingsAccountsPageState();
}

class _SavingsAccountsPageState extends ConsumerState<SavingsAccountsPage> {
  bool _showClosed = false;
  String _search = '';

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

    final holders =
        ref.watch(savingsAccountHoldersMapProvider).value ?? const {};

    String holderNames(SavingsAccount a) => (holders[a.id] ?? const <int>[])
        .map((id) => userMap[id]?.name)
        .whereType<String>()
        .join(', ');

    final activeCount = accounts.where((a) => a.isActive).length;

    final balances =
        ref.watch(accountBalancesProvider).value ?? const {};

    final visible = accounts
        .where((a) => _showClosed || a.isActive)
        .where(
          (a) => matchesSearch(_search, [
            a.accountName,
            a.accountNumber,
            a.accountType.label,
            bankMap[a.bankId]?.bankName,
            bankMap[a.bankId]?.displayName,
            holderNames(a),
            a.notes,
          ]),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListToolbar<SavingsAccount>(
          summary: DepositStrings.summary(
            visible.length,
            activeCount,
            accounts.length,
          ),
          onSearchChanged: (value) => setState(() => _search = value),
          filterLabel: AccountStrings.showClosed,
          filterValue: _showClosed,
          onFilterChanged: (value) => setState(() => _showClosed = value),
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
                    AccountStrings.showClosed,
                  ),
                )
              : RecordTable<SavingsAccount>(
                  rows: visible,
                  rowKey: (a) => a.id!,
                  initialSortColumn: 0,
                  onOpen: (a) => _showAccountDialog(account: a),
                  isMuted: (a) => !a.isActive,
                  isFlagged: (a) => a.isActive && balances[a.id] == null,
                  columns: [
                    TableColumn(
                      label: ColumnStrings.name,
                      flex: 3,
                      sortValue: (a) => a.accountName.toLowerCase(),
                      cell: (a) => TwoLineCell(
                        primary: a.accountName,
                        secondary: a.maskedAccountNumber,
                        bold: true,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.bank,
                      sortValue: (a) =>
                          bankMap[a.bankId]?.shortName.toLowerCase(),
                      cell: (a) => TwoLineCell(
                        primary: bankMap[a.bankId]?.shortName ??
                            DepositStrings.unknownBank,
                        secondary: bankMap[a.bankId]?.branchName,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.holders,
                      sortValue: (a) => holderNames(a).toLowerCase(),
                      cell: (a) => TextCell(holderNames(a)),
                    ),
                    TableColumn(
                      label: ColumnStrings.type,
                      flex: 1,
                      sortValue: (a) => a.accountType.label,
                      cell: (a) => TextCell(a.accountType.label),
                    ),
                    TableColumn(
                      label: ColumnStrings.rate,
                      flex: 1,
                      numeric: true,
                      sortValue: (a) => a.interestRate,
                      cell: (a) => Text(
                        a.interestRate == null
                            ? CommonStrings.emptyValue
                            : '${a.interestRate!.toStringAsFixed(2)}%',
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.balance,
                      numeric: true,
                      sortValue: (a) => balances[a.id]?.balance,
                      cell: (a) {
                        final balance = balances[a.id];

                        if (balance == null) {
                          return TwoLineCell(
                            primary: CommonStrings.emptyValue,
                            secondary: BalanceStrings.notRecorded,
                            secondaryColor:
                                Theme.of(context).colorScheme.error,
                          );
                        }

                        return TwoLineCell(
                          primary: Money.formatWhole(balance.balance),
                          secondary: BalanceStrings.asOf(
                            DateTimeService.formatMonth(balance.monthStart),
                          ),
                          bold: true,
                        );
                      },
                      total: (rows) => Money.formatWhole(
                        rows.where((a) => a.isActive).fold(
                              0,
                              (sum, a) => sum + (balances[a.id]?.balance ?? 0),
                            ),
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.status,
                      flex: 1,
                      sortValue: (a) => a.status.index,
                      cell: (a) => StatusBadge(
                        label: a.status.label,
                        tone: a.isActive
                            ? StatusTone.active
                            : StatusTone.closed,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.notes,
                      flex: 3,
                      sortValue: (a) => a.notes?.toLowerCase(),
                      cell: (a) => NotesCell(a.notes),
                    ),
                  ],
                  details: (a) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DetailFacts({
                        ColumnStrings.accountNumber: a.accountNumber,
                        ColumnStrings.openedOn: a.openedOn == null
                            ? CommonStrings.emptyValue
                            : DateTimeService.formatLong(a.openedOn!),
                        if (a.closedOn != null)
                          ColumnStrings.closedOn:
                              DateTimeService.formatLong(a.closedOn!),
                      }),
                      const SizedBox(height: 12),
                      NotesDetail(a.notes),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text(
                            BalanceStrings.history,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          if (a.isActive)
                            TextButton.icon(
                              onPressed: () => _recordBalance(a),
                              icon: const Icon(Icons.savings_outlined, size: 16),
                              label: const Text(BalanceStrings.updateBalance),
                            ),
                        ],
                      ),
                      _BalanceHistoryList(
                        accountId: a.id!,
                        enabled: true,
                        currentId: balances[a.id]?.id,
                        onEdit: (entry) => _recordBalance(a, existing: entry),
                        onDelete: _deleteBalance,
                      ),
                    ],
                  ),
                  actions: (a) => RecordActionsMenu(
                    actions: [
                      if (a.isActive)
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
                      if (a.isActive)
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
                          _recordBalance(a);
                        case 'edit':
                          _showAccountDialog(account: a);
                        case 'close':
                          _closeAccount(a);
                        case 'delete':
                          _deleteAccount(a);
                      }
                    },
                  ),
                ),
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
