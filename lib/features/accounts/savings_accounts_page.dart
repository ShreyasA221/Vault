
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../../../models/savings_account.dart';
import '../../../../models/app_bank.dart';
import '../../../../models/app_user.dart';

import 'savings_accounts_form.dart';

class SavingsAccountsPage extends ConsumerWidget {
  const SavingsAccountsPage({super.key});

  Future<void> _showAccountDialog(
    BuildContext context,
    WidgetRef ref, {
    SavingsAccount? account,
  }) async {
    List<int> holderIds = [];

    if (account != null) {
      holderIds = await ref
          .read(savingsAccountsProvider.notifier)
          .getAccountHolderIds(account.id!);

      if (!context.mounted) return;
    }

    final result = await showDialog<SavingsAccountFormResult>(
      context: context,
      builder: (_) => SavingsAccountFormDialog(
        account: account,
        initialHolderIds: holderIds,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(savingsAccountsProvider.notifier);

      if (result.account.id == null) {
        await notifier.addAccount(
          result.account,
          result.holderIds,
        );
      } else {
        await notifier.updateAccount(
          result.account,
          result.holderIds,
        );
      }

      if (!context.mounted) return;

      _showMessage(
        context,
        result.account.id == null
            ? 'Savings account added successfully.'
            : 'Savings account updated successfully.',
      );
    } catch (e) {
      if (!context.mounted) return;

      _showMessage(
        context,
        'Could not save savings account.',
        isError: true,
      );
    }
  }

  Future<void> _closeAccount(
    BuildContext context,
    WidgetRef ref,
    SavingsAccount account,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Close Account'),
          content: Text(
            'Are you sure you want to close '
            '${account.accountName}?\n\n'
            'Its balance history will be retained.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Close Account'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(savingsAccountsProvider.notifier)
          .closeAccount(account.id!);

      if (!context.mounted) return;

      _showMessage(context, 'Account closed successfully.');
    } catch (e) {
      if (!context.mounted) return;

      _showMessage(
        context,
        'Could not close account.',
        isError: true,
      );
    }
  }

  Future<void> _deleteAccount(
    BuildContext context,
    WidgetRef ref,
    SavingsAccount account,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          backgroundColor: colors.surface,
          title: const Text('Delete Account'),
          content: Text(
            'Delete ${account.accountName} permanently?\n\n'
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(savingsAccountsProvider.notifier)
          .deleteAccount(account.id!);

      if (!context.mounted) return;

      _showMessage(context, 'Account deleted successfully.');
    } catch (e) {
      if (!context.mounted) return;

      _showMessage(
        context,
        'This account cannot be deleted because it has '
        'financial history or linked deposits.',
        isError: true,
      );
    }
  }

  void _showMessage(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final colors = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? colors.error : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final accountsAsync = ref.watch(savingsAccountsProvider);
    final banksAsync = ref.watch(banksProvider);
    final usersAsync = ref.watch(usersProvider);

    if (accountsAsync.isLoading ||
        banksAsync.isLoading ||
        usersAsync.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (accountsAsync.hasError ||
        banksAsync.hasError ||
        usersAsync.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 36,
              color: colors.error,
            ),
            const SizedBox(height: 12),
            const Text('Unable to load savings accounts.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                ref.invalidate(savingsAccountsProvider);
                ref.invalidate(banksProvider);
                ref.invalidate(usersProvider);
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final accounts = accountsAsync.value ?? <SavingsAccount>[];
    final banks = banksAsync.value ?? <Bank>[];
    final users = usersAsync.value ?? <AppUser>[];

    final bankMap = {
      for (final bank in banks) bank.id!: bank,
    };

    final userMap = {
      for (final user in users) user.id: user,
    };

    final activeCount = accounts.where((a) => a.isActive).length;
    final closedCount = accounts.length - activeCount;

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Savings Accounts',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$activeCount active  •  $closedCount closed',
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showAccountDialog(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Account'),
              ),
            ],
          ),

          const SizedBox(height: 28),

          Expanded(
            child: accounts.isEmpty
                ? _EmptyAccountsState(
                    onAdd: () => _showAccountDialog(context, ref),
                  )
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: accounts.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final account = accounts[index];

                      return _SavingsAccountCard(
                        account: account,
                        bank: bankMap[account.bankId],
                        userMap: userMap,
                        getHolderIds: () => ref
                            .read(savingsAccountsProvider.notifier)
                            .getAccountHolderIds(account.id!),
                        onEdit: () => _showAccountDialog(
                          context,
                          ref,
                          account: account,
                        ),
                        onClose: () => _closeAccount(
                          context,
                          ref,
                          account,
                        ),
                        onDelete: () => _deleteAccount(
                          context,
                          ref,
                          account,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _SavingsAccountCard extends StatelessWidget {
  final SavingsAccount account;
  final Bank? bank;
  final Map<int, AppUser> userMap;
  final Future<List<int>> Function() getHolderIds;
  final VoidCallback onEdit;
  final VoidCallback onClose;
  final VoidCallback onDelete;

  const _SavingsAccountCard({
    required this.account,
    required this.bank,
    required this.userMap,
    required this.getHolderIds,
    required this.onEdit,
    required this.onClose,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final borderColor = theme.brightness == Brightness.dark
        ? const Color(0xFF343A40)
        : const Color(0xFFE8EAEC);

    final isActive = account.isActive;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 18,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.account_balance_wallet_outlined,
              color: colors.primary,
              size: 22,
            ),
          ),

          const SizedBox(width: 18),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        account.accountName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 12),
                    _StatusLabel(isActive: isActive),
                  ],
                ),

                const SizedBox(height: 8),

                Text(
                  '${account.accountType}  •  '
                  '•••• ${_lastFour(account.accountNumber)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  bank == null
                      ? 'Bank information unavailable'
                      : '${bank?.shortName ?? "Unknown Bank"}  •  '
                          '${bank?.branchName ?? "Unknown Branch"}',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 7),

                FutureBuilder<List<int>>(
                  future: getHolderIds(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return Text(
                        'Loading holders...',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Text(
                        'Unable to load holders',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.error,
                        ),
                      );
                    }

                    final names = (snapshot.data ?? [])
                        .map((id) => userMap[id]?.name)
                        .whereType<String>()
                        .toList();

                    return Text(
                      names.isEmpty
                          ? 'No holders found'
                          : 'Holders: ${names.join(', ')}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          IconButton(
            tooltip: 'Edit account',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 19),
          ),

          if (isActive)
            IconButton(
              tooltip: 'Close account',
              onPressed: onClose,
              icon: Icon(
                Icons.lock_outline_rounded,
                size: 19,
                color: colors.onSurfaceVariant,
              ),
            ),

          IconButton(
            tooltip: 'Delete account',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 19,
              color: colors.error,
            ),
          ),
        ],
      ),
    );
  }

  String _lastFour(String accountNumber) {
    if (accountNumber.length <= 4) return accountNumber;
    return accountNumber.substring(accountNumber.length - 4);
  }
}

class _StatusLabel extends StatelessWidget {
  final bool isActive;

  const _StatusLabel({
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: isActive
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isActive ? 'Active' : 'Closed',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isActive
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _EmptyAccountsState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyAccountsState({
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 48,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          const Text(
            'No savings accounts yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add your first savings account to get started.',
            style: TextStyle(
              fontSize: 13,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Account'),
          ),
        ],
      ),
    );
  }
}
