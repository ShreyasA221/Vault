
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/fixed_deposit.dart';
import '../../models/app_bank.dart';
import '../../models/app_user.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../data/providers/fixed_deposits_provider.dart';

import 'fixed_deposit_form.dart';

class FixedDepositsPage extends ConsumerWidget {
  const FixedDepositsPage({super.key});

  Future<void> _showDepositDialog(
    BuildContext context,
    WidgetRef ref, {
    FixedDeposit? deposit,
  }) async {
    List<int> holderIds = [];

    if (deposit != null) {
      holderIds = await ref
          .read(fixedDepositsProvider.notifier)
          .getHolderIds(deposit.id!);

      if (!context.mounted) return;
    }

    final result = await showDialog<FixedDepositFormResult>(
      context: context,
      builder: (_) => FixedDepositFormDialog(
        deposit: deposit,
        initialHolderIds: holderIds,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(fixedDepositsProvider.notifier);

      if (result.deposit.id == null) {
        await notifier.addFixedDeposit(
          result.deposit,
          result.holderIds,
        );
      } else {
        await notifier.updateFixedDeposit(
          result.deposit,
          result.holderIds,
        );
      }

      if (!context.mounted) return;

      _showMessage(
        context,
        result.deposit.id == null
            ? 'Fixed deposit added successfully.'
            : 'Fixed deposit updated successfully.',
      );
    } catch (e) {
      if (!context.mounted) return;
      _showMessage(
        context,
        'Could not save fixed deposit: $e',
        isError: true,
      );
    }
  }

  Future<void> _deleteDeposit(
    BuildContext context,
    WidgetRef ref,
    FixedDeposit deposit,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Fixed Deposit'),
          content: Text(
            'Delete ${deposit.fdName} permanently?\n\n'
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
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
          .read(fixedDepositsProvider.notifier)
          .deleteFixedDeposit(deposit.id!);

      if (!context.mounted) return;
      _showMessage(context, 'Fixed deposit deleted successfully.');
    } catch (e) {
      if (!context.mounted) return;
      _showMessage(
        context,
        'Could not delete fixed deposit: $e',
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

  String _money(int paise) {
    return '₹${(paise / 100).toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final depositsAsync = ref.watch(fixedDepositsProvider);
    final banksAsync = ref.watch(banksProvider);
    final usersAsync = ref.watch(usersProvider);

    if (depositsAsync.isLoading ||
        banksAsync.isLoading ||
        usersAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (depositsAsync.hasError ||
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
            const Text('Unable to load fixed deposits.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                ref.invalidate(fixedDepositsProvider);
                ref.invalidate(banksProvider);
                ref.invalidate(usersProvider);
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final deposits = depositsAsync.value ?? <FixedDeposit>[];
    final banks = banksAsync.value ?? <Bank>[];
    final users = usersAsync.value ?? <AppUser>[];

    final bankMap = {
      for (final bank in banks)
        if (bank.id != null) bank.id!: bank,
    };

    final userMap = {
      for (final user in users) user.id: user,
    };

    final activeCount = deposits
        .where((d) => d.status == FixedDepositStatus.active)
        .length;
    final maturedCount = deposits
        .where((d) => d.status == FixedDepositStatus.matured)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Fixed Deposits',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$activeCount active  •  $maturedCount matured  •  '
                    '${deposits.length} total',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => _showDepositDialog(context, ref),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add FD'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Expanded(
          child: deposits.isEmpty
              ? _EmptyDepositsState(
                  onAdd: () => _showDepositDialog(context, ref),
                )
              : ListView.separated(
                  itemCount: deposits.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final deposit = deposits[index];

                    return _FixedDepositCard(
                      deposit: deposit,
                      bank: bankMap[deposit.bankId],
                      holders: userMap,
                      money: _money,
                      onEdit: () => _showDepositDialog(
                        context,
                        ref,
                        deposit: deposit,
                      ),
                      onDelete: () => _deleteDeposit(
                        context,
                        ref,
                        deposit,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FixedDepositCard extends StatelessWidget {
  final FixedDeposit deposit;
  final Bank? bank;
  final Map<int, AppUser> holders;
  final String Function(int) money;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _FixedDepositCard({
    required this.deposit,
    required this.bank,
    required this.holders,
    required this.money,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final borderColor = theme.brightness == Brightness.dark
        ? const Color(0xFF343A40)
        : const Color(0xFFE8EAEC);

    final status = deposit.status.databaseValue;
    final holderNames = holders.values
        .where((user) => false)
        .map((user) => user.name)
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.account_balance_outlined,
              color: colors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        deposit.fdName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusLabel(status: status),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${bank?.shortName ?? 'Unknown bank'}'
                  '${bank?.branchName.isNotEmpty == true ? ' • ${bank!.branchName}' : ''}',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 20,
                  runSpacing: 6,
                  children: [
                    _InfoItem(
                      label: 'Principal',
                      value: money(deposit.principalAmount),
                    ),
                    _InfoItem(
                      label: 'Maturity value',
                      value: money(deposit.maturityAmount),
                    ),
                    _InfoItem(
                      label: 'Interest',
                      value: '${deposit.interestRate.toStringAsFixed(2)}%',
                    ),
                    _InfoItem(
                      label: 'Maturity date',
                      value: _formatDate(deposit.maturityDate),
                    ),
                  ],
                ),
                if (deposit.fdNumber?.isNotEmpty == true) ...[
                  const SizedBox(height: 7),
                  Text(
                    'FD No. ${deposit.fdNumber}',
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Edit'),
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.delete_outline),
                  title: Text('Delete'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}

class _InfoItem extends StatelessWidget {
  final String label;
  final String value;

  const _InfoItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatusLabel extends StatelessWidget {
  final String status;

  const _StatusLabel({required this.status});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 10,
          color: colors.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyDepositsState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyDepositsState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.account_balance_outlined,
            size: 42,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          const Text(
            'No fixed deposits yet',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          Text(
            'Add your first fixed deposit to get started.',
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Fixed Deposit'),
          ),
        ],
      ),
    );
  }
}
