
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/bank_provider.dart';
import '../../../../models/app_bank.dart';
import 'bank_form.dart';

class BanksPage extends ConsumerWidget {
  const BanksPage({super.key});

  Future<void> _showBankDialog(
    BuildContext context,
    WidgetRef ref, {
    Bank? bank,
  }) async {
    final result = await showDialog<Bank>(
      context: context,
      builder: (_) => BankFormDialog(bank: bank),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(banksProvider.notifier);

      final duplicate = await notifier.isIfscInUse(
        result.ifscCode,
        excludeBankId: result.id,
      );

      if (duplicate) {
        _showMessage(
          context,
          'A bank with this IFSC code already exists.',
          isError: true,
        );
        return;
      }

      if (result.id == null) {
        await notifier.addBank(result);
      } else {
        await notifier.updateBank(result);
      }

      if (!context.mounted) return;

      _showMessage(
        context,
        result.id == null
            ? 'Bank added successfully.'
            : 'Bank updated successfully.',
      );
    } catch (e) {
      if (!context.mounted) return;

      _showMessage(
        context,
        'Could not save bank. Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _deleteBank(
    BuildContext context,
    WidgetRef ref,
    Bank bank,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          backgroundColor: colors.surface,
          title: const Text('Delete Bank'),
          content: Text(
            'Are you sure you want to delete '
            '${bank.bankName} - ${bank.branchName}?',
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
      await ref.read(banksProvider.notifier).deleteBank(bank.id!);

      if (!context.mounted) return;

      _showMessage(context, 'Bank deleted successfully.');
    } catch (e) {
      if (!context.mounted) return;

      _showMessage(
        context,
        'This bank cannot be deleted because it is linked '
        'to a financial record.',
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
    final banksAsync = ref.watch(banksProvider);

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
                    'Registered Banks',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage your bank branches and IFSC details.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => _showBankDialog(context, ref),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Bank'),
            ),
          ],
        ),
        const SizedBox(height: 20),

        Expanded(
          child: banksAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(),
            ),
            error: (error, stackTrace) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 36,
                    color: colors.error,
                  ),
                  const SizedBox(height: 12),
                  const Text('Unable to load banks.'),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(banksProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (banks) {
              if (banks.isEmpty) {
                return _EmptyBanksState(
                  onAdd: () => _showBankDialog(context, ref),
                );
              }

              return ListView.separated(
                itemCount: banks.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final bank = banks[index];

                  return _BankCard(
                    bank: bank,
                    onEdit: () => _showBankDialog(
                      context,
                      ref,
                      bank: bank,
                    ),
                    onDelete: () => _deleteBank(
                      context,
                      ref,
                      bank,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BankCard extends StatelessWidget {
  final Bank bank;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _BankCard({
    required this.bank,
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

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 15,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.account_balance_outlined,
              color: colors.primary,
              size: 21,
            ),
          ),
          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bank.bankName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${bank.shortName}  •  ${bank.branchName}',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'IFSC: ${bank.ifscCode}',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Edit bank',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 19),
          ),
          IconButton(
            tooltip: 'Delete bank',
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
}

class _EmptyBanksState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyBanksState({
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
            Icons.account_balance_outlined,
            size: 48,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          const Text(
            'No banks added yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add your first bank branch to get started.',
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Bank'),
          ),
        ],
      ),
    );
  }
}
