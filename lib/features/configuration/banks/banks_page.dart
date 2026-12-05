import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../constants/app_strings.dart';
import '../../../data/providers/bank_provider.dart';
import '../../../models/app_bank.dart';
import '../../../shared/feedback.dart';
import '../../../shared/info_field.dart';
import '../../../shared/list_toolbar.dart';
import '../../../shared/page_layout.dart';
import '../../../shared/record_card.dart';
import '../../../shared/state_views.dart';
import 'bank_form.dart';

final _sortOptions = <SortOption<Bank>>[
  SortOption(
    label: BankStrings.bankName,
    compare: (a, b) =>
        a.bankName.toLowerCase().compareTo(b.bankName.toLowerCase()),
  ),
  SortOption(
    label: BankStrings.branch,
    compare: (a, b) =>
        a.branchName.toLowerCase().compareTo(b.branchName.toLowerCase()),
  ),
  SortOption(
    label: BankStrings.ifscCode,
    compare: (a, b) => a.ifscCode.compareTo(b.ifscCode),
  ),
];

class BanksPage extends ConsumerStatefulWidget {
  const BanksPage({super.key});

  @override
  ConsumerState<BanksPage> createState() => _BanksPageState();
}

class _BanksPageState extends ConsumerState<BanksPage> {
  SortState<Bank> _sort = const SortState();

  Future<void> _showBankDialog({Bank? bank}) async {
    final result = await showDialog<Bank>(
      context: context,
      builder: (_) => BankFormDialog(bank: bank),
    );

    if (result == null || !mounted) return;

    try {
      final notifier = ref.read(banksProvider.notifier);

      final duplicate = await notifier.isIfscInUse(
        result.ifscCode,
        excludeBankId: result.id,
      );

      if (!mounted) return;

      if (duplicate) {
        showAppMessage(
          context,
          BankStrings.duplicateIfsc,
          isError: true,
        );
        return;
      }

      final isNew = result.id == null;

      if (isNew) {
        await notifier.addBank(result);
      } else {
        await notifier.updateBank(result);
      }

      if (!mounted) return;

      showAppMessage(
        context,
        isNew ? BankStrings.added : BankStrings.updated,
      );
    } catch (e) {
      if (!mounted) return;

      showAppMessage(context, BankStrings.saveFailed(e), isError: true);
    }
  }

  Future<void> _deleteBank(Bank bank) async {
    final confirmed = await confirm(
      context,
      title: BankStrings.deleteTitle,
      message: BankStrings.deleteMessage(bank.bankName, bank.branchName),
      confirmLabel: CommonStrings.delete,
      isDestructive: true,
    );

    if (!confirmed || !mounted) return;

    try {
      await ref.read(banksProvider.notifier).deleteBank(bank.id!);

      if (!mounted) return;

      showAppMessage(context, BankStrings.deleted);
    } catch (e) {
      if (!mounted) return;

      showAppMessage(
        context,
        BankStrings.deleteFailed,
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final banksAsync = ref.watch(banksProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeaderBar(
          description: BankStrings.pageDescription,
          action: FilledButton.icon(
            onPressed: () => _showBankDialog(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text(BankStrings.addButton),
          ),
        ),
        Expanded(
          child: AsyncListView<List<Bank>>(
            value: banksAsync,
            errorTitle: BankStrings.loadFailed,
            onRetry: () => ref.invalidate(banksProvider),
            builder: (banks) {
              if (banks.isEmpty) {
                return EmptyState(
                  icon: Icons.account_balance_outlined,
                  title: BankStrings.emptyTitle,
                  message: BankStrings.emptyMessage,
                  actionLabel: BankStrings.addButton,
                  onAction: () => _showBankDialog(),
                );
              }

              final visible = _sort.apply(banks, _sortOptions);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListToolbar<Bank>(
                    summary: BankStrings.branchCount(banks.length),
                    sortOptions: _sortOptions,
                    sortState: _sort,
                    onSortChanged: (state) => setState(() => _sort = state),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final bank = visible[index];

                        return RecordCard(
                          key: ValueKey(bank.id),
                          icon: Icons.account_balance_outlined,
                          title: bank.bankName,
                          subtitle: bank.shortName,
                          fields: [
                            InfoField(
                              label: BankStrings.branch,
                              value: bank.branchName,
                            ),
                            InfoField(
                              label: BankStrings.ifscCode,
                              value: bank.ifscCode,
                            ),
                          ],
                          footnote: bank.notes?.isNotEmpty == true
                              ? bank.notes
                              : null,
                          actions: [
                            RecordActionsMenu(
                              actions: const [
                                RecordAction(
                                  value: 'edit',
                                  label: CommonStrings.edit,
                                  icon: Icons.edit_outlined,
                                ),
                                RecordAction(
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
                                    _showBankDialog(bank: bank);
                                  case 'delete':
                                    _deleteBank(bank);
                                }
                              },
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
