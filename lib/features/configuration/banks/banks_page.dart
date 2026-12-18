import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../constants/app_strings.dart';
import '../../../data/providers/bank_provider.dart';
import '../../../models/app_bank.dart';
import '../../../shared/feedback.dart';
import '../../../shared/list_toolbar.dart';
import '../../../shared/page_layout.dart';
import '../../../shared/record_card.dart';
import '../../../shared/record_editors.dart';
import '../../../shared/record_table.dart';
import '../../../shared/state_views.dart';

class BanksPage extends ConsumerStatefulWidget {
  const BanksPage({super.key});

  @override
  ConsumerState<BanksPage> createState() => _BanksPageState();
}

class _BanksPageState extends ConsumerState<BanksPage> {
  String _search = '';

  Future<void> _showBankDialog({Bank? bank}) async {
    await editBank(context, ref, bank: bank);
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

              final visible = banks
                  .where(
                    (bank) => matchesSearch(_search, [
                      bank.bankName,
                      bank.shortName,
                      bank.branchName,
                      bank.ifscCode,
                      bank.notes,
                    ]),
                  )
                  .toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListToolbar<Bank>(
                    summary: BankStrings.branchCount(banks.length),
                    onSearchChanged: (value) =>
                        setState(() => _search = value),
                  ),
                  Expanded(
                    child: RecordTable<Bank>(
                      rows: visible,
                      rowKey: (bank) => bank.id!,
                      onOpen: (bank) => _showBankDialog(bank: bank),
                      columns: [
                        TableColumn(
                          label: ColumnStrings.bank,
                          flex: 3,
                          sortValue: (bank) => bank.bankName.toLowerCase(),
                          cell: (bank) => TwoLineCell(
                            primary: bank.bankName,
                            secondary: bank.shortName,
                            bold: true,
                          ),
                        ),
                        TableColumn(
                          label: ColumnStrings.branch,
                          sortValue: (bank) => bank.branchName.toLowerCase(),
                          cell: (bank) => TextCell(
                            bank.branchName.isEmpty
                                ? CommonStrings.emptyValue
                                : bank.branchName,
                          ),
                        ),
                        TableColumn(
                          label: ColumnStrings.ifsc,
                          sortValue: (bank) => bank.ifscCode,
                          cell: (bank) => TextCell(
                            bank.ifscCode ?? CommonStrings.emptyValue,
                          ),
                        ),
                        TableColumn(
                          label: ColumnStrings.notes,
                          flex: 4,
                          sortValue: (bank) => bank.notes?.toLowerCase(),
                          cell: (bank) => NotesCell(bank.notes),
                        ),
                      ],
                      actions: (bank) => RecordActionsMenu(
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
