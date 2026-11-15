
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recurring_deposit.dart';
import '../../models/app_bank.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';

import 'recurring_deposit_form.dart';

class RecurringDepositsPage extends ConsumerWidget {
  const RecurringDepositsPage({super.key});

  Future<void> _showDepositDialog(
    BuildContext context,
    WidgetRef ref, {
    RecurringDeposit? deposit,
  }) async {
    List<int> holderIds = [];

    if (deposit != null) {
      holderIds = await ref
          .read(recurringDepositsProvider.notifier)
          .getHolderIds(deposit.id!);

      if (!context.mounted) return;
    }

    final result = await showDialog<RecurringDepositFormResult>(
      context: context,
      builder: (_) => RecurringDepositFormDialog(
        deposit: deposit,
        initialHolderIds: holderIds,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(recurringDepositsProvider.notifier);

      if (result.deposit.id == null) {
        await notifier.addRecurringDeposit(
          result.deposit,
          result.holderIds,
        );
      } else {
        await notifier.updateRecurringDeposit(
          result.deposit,
          result.holderIds,
        );
      }

      if (!context.mounted) return;

      _showMessage(
        context,
        result.deposit.id == null
            ? 'Recurring deposit added successfully.'
            : 'Recurring deposit updated successfully.',
      );
    } catch (e) {
      if (!context.mounted) return;
      _showMessage(
        context,
        'Could not save recurring deposit: $e',
        isError: true,
      );
    }
  }

  Future<void> _deleteDeposit(
    BuildContext context,
    WidgetRef ref,
    RecurringDeposit deposit,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Recurring Deposit'),
          content: Text(
            'Delete ${deposit.rdName} permanently?\n\n'
            'Its installment history will also be deleted.',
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
          .read(recurringDepositsProvider.notifier)
          .deleteRecurringDeposit(deposit.id!);

      if (!context.mounted) return;
      _showMessage(context, 'Recurring deposit deleted successfully.');
    } catch (e) {
      if (!context.mounted) return;
      _showMessage(
        context,
        'Could not delete recurring deposit: $e',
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
    final colors = Theme.of(context).colorScheme;

    final depositsAsync = ref.watch(recurringDepositsProvider);
    final banksAsync = ref.watch(banksProvider);

    if (depositsAsync.isLoading || banksAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (depositsAsync.hasError || banksAsync.hasError) {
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
            const Text('Unable to load recurring deposits.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                ref.invalidate(recurringDepositsProvider);
                ref.invalidate(banksProvider);
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final deposits = depositsAsync.value ?? <RecurringDeposit>[];
    final banks = banksAsync.value ?? <Bank>[];

    final bankMap = {
      for (final bank in banks)
        if (bank.id != null) bank.id!: bank,
    };

    final activeCount = deposits
        .where((d) => d.status == RecurringDepositStatus.active)
        .length;
    final maturedCount = deposits
        .where((d) => d.status == RecurringDepositStatus.matured)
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
                    'Recurring Deposits',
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
              label: const Text('Add RD'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Expanded(
          child: deposits.isEmpty
              ? _EmptyRecurringDepositsState(
                  onAdd: () => _showDepositDialog(context, ref),
                )
              : ListView.separated(
                  itemCount: deposits.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final deposit = deposits[index];

                    return _RecurringDepositCard(
                      key: ValueKey(deposit.id),
                      deposit: deposit,
                      bank: bankMap[deposit.bankId],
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

class _RecurringDepositCard extends ConsumerStatefulWidget {
  final RecurringDeposit deposit;
  final Bank? bank;
  final String Function(int) money;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RecurringDepositCard({
    super.key,
    required this.deposit,
    required this.bank,
    required this.money,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  ConsumerState<_RecurringDepositCard> createState() =>
      _RecurringDepositCardState();
}

class _RecurringDepositCardState
    extends ConsumerState<_RecurringDepositCard> {
  Future<List<RDInstallment>>? _installmentsFuture;

  Future<void> _loadInstallments() async {
    setState(() {
      _installmentsFuture = ref
          .read(recurringDepositsProvider.notifier)
          .getInstallments(widget.deposit.id!);
    });
  }

  Future<void> _changeInstallmentStatus(
    RDInstallment installment,
  ) async {
    try {
      final notifier = ref.read(recurringDepositsProvider.notifier);

      if (installment.isPaid) {
        await notifier.markInstallmentPending(installment.id!);
      } else {
        await notifier.markInstallmentPaid(installment.id!);
      }

      if (!mounted) return;

      setState(() {
        _installmentsFuture = notifier.getInstallments(
          widget.deposit.id!,
        );
      });
    } catch (e) {
      if (!mounted) return;

      final colors = Theme.of(context).colorScheme;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update installment: $e'),
          backgroundColor: colors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final borderColor = theme.brightness == Brightness.dark
        ? const Color(0xFF343A40)
        : const Color(0xFFE8EAEC);

    final deposit = widget.deposit;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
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
                    Icons.calendar_month_outlined,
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
                              deposit.rdName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _RDStatusLabel(
                            status: deposit.status.databaseValue,
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${widget.bank?.shortName ?? 'Unknown bank'}'
                        '${widget.bank?.branchName.isNotEmpty == true ? ' • ${widget.bank!.branchName}' : ''}',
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
                          _RDInfoItem(
                            label: 'Monthly installment',
                            value: widget.money(deposit.monthlyInstallment),
                          ),
                          _RDInfoItem(
                            label: 'Maturity value',
                            value: widget.money(deposit.maturityAmount),
                          ),
                          _RDInfoItem(
                            label: 'Interest',
                            value:
                                '${deposit.interestRate.toStringAsFixed(2)}%',
                          ),
                          _RDInfoItem(
                            label: 'Maturity date',
                            value: _formatDate(deposit.maturityDate),
                          ),
                        ],
                      ),
                      if (deposit.rdNumber?.isNotEmpty == true) ...[
                        const SizedBox(height: 7),
                        Text(
                          'RD No. ${deposit.rdNumber}',
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More actions',
                  onSelected: (value) {
                    if (value == 'edit') widget.onEdit();
                    if (value == 'delete') widget.onDelete();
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
          ),
          Divider(height: 1, color: borderColor),
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 18),
            childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            leading: Icon(
              Icons.receipt_long_outlined,
              color: colors.primary,
              size: 20,
            ),
            title: const Text(
              'Installments',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: const Text(
              'View and update monthly payments',
              style: TextStyle(fontSize: 11),
            ),
            onExpansionChanged: (expanded) {
              if (expanded && _installmentsFuture == null) {
                _loadInstallments();
              }
            },
            children: [
              if (_installmentsFuture == null)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Expand to load installments.'),
                )
              else
                FutureBuilder<List<RDInstallment>>(
                  future: _installmentsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(18),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Unable to load installments: ${snapshot.error}',
                          style: TextStyle(color: colors.error),
                        ),
                      );
                    }

                    final installments =
                        snapshot.data ?? <RDInstallment>[];

                    if (installments.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('No installments found.'),
                      );
                    }

                    final paidCount =
                        installments.where((i) => i.isPaid).length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(
                            top: 8,
                            bottom: 12,
                          ),
                          child: Text(
                            '$paidCount of ${installments.length} installments paid',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        ...installments.map(
                          (installment) => _InstallmentRow(
                            installment: installment,
                            money: widget.money,
                            onToggle: () =>
                                _changeInstallmentStatus(installment),
                          ),
                        ),
                      ],
                    );
                  },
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

class _InstallmentRow extends StatelessWidget {
  final RDInstallment installment;
  final String Function(int) money;
  final VoidCallback onToggle;

  const _InstallmentRow({
    required this.installment,
    required this.money,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final status = installment.isPaid
        ? 'Paid'
        : installment.isMissed
            ? 'Missed'
            : 'Pending';

    final statusColor = installment.isPaid
        ? colors.primary
        : installment.isMissed
            ? colors.error
            : colors.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(
            installment.isPaid
                ? Icons.check_circle_outline
                : installment.isMissed
                    ? Icons.warning_amber_rounded
                    : Icons.schedule_outlined,
            size: 19,
            color: statusColor,
          ),
          const SizedBox(width: 10),
          Expanded(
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
                  'Due ${_formatDate(installment.dueDate)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            money(installment.amountDue),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 76,
            child: Text(
              status,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 11,
                color: statusColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: installment.isPaid
                ? 'Mark as pending'
                : 'Mark as paid',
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

  static String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}

class _RDInfoItem extends StatelessWidget {
  final String label;
  final String value;

  const _RDInfoItem({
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

class _RDStatusLabel extends StatelessWidget {
  final String status;

  const _RDStatusLabel({required this.status});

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

class _EmptyRecurringDepositsState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyRecurringDepositsState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.calendar_month_outlined,
            size: 42,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          const Text(
            'No recurring deposits yet',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          Text(
            'Add your first recurring deposit to get started.',
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Recurring Deposit'),
          ),
        ],
      ),
    );
  }
}
