import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/savings_account.dart';
import '../../shared/feedback.dart';
import '../../shared/form_dialog.dart';
import '../../shared/vault_dropdown.dart';

class SavingsAccountFormResult {
  final SavingsAccount account;
  final List<int> holderIds;

  const SavingsAccountFormResult({
    required this.account,
    required this.holderIds,
  });
}

class SavingsAccountFormDialog extends ConsumerStatefulWidget {
  final SavingsAccount? account;
  final List<int> initialHolderIds;

  const SavingsAccountFormDialog({
    super.key,
    this.account,
    this.initialHolderIds = const [],
  });

  @override
  ConsumerState<SavingsAccountFormDialog> createState() =>
      _SavingsAccountFormDialogState();
}

class _SavingsAccountFormDialogState
    extends ConsumerState<SavingsAccountFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _accountNameController;
  late final TextEditingController _accountNumberController;
  late final TextEditingController _interestRateController;
  late final TextEditingController _notesController;

  late final Set<int> _selectedHolderIds;

  int? _selectedBankId;
  SavingsAccountType _accountType = SavingsAccountType.savings;
  DateTime? _openedOn;

  bool get _isEditing => widget.account != null;

  @override
  void initState() {
    super.initState();

    final account = widget.account;

    _accountNameController = TextEditingController(
      text: account?.accountName ?? '',
    );

    _accountNumberController = TextEditingController(
      text: account?.accountNumber ?? '',
    );

    _interestRateController = TextEditingController(
      text: account?.interestRate?.toString() ?? '',
    );

    _notesController = TextEditingController(text: account?.notes ?? '');

    _selectedBankId = account?.bankId;
    _accountType = account?.accountType ?? SavingsAccountType.savings;
    _openedOn = account?.openedOn;

    _selectedHolderIds = widget.initialHolderIds.toSet();
  }

  @override
  void dispose() {
    _accountNameController.dispose();
    _accountNumberController.dispose();
    _interestRateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _toggleHolder(int userId, bool selected) {
    setState(() {
      if (selected) {
        _selectedHolderIds.add(userId);
      } else {
        _selectedHolderIds.remove(userId);
      }
    });
  }

  Future<void> _selectOpeningDate() async {
    final today = DateTimeService.today();

    final selected = await showDatePicker(
      context: context,
      initialDate: _openedOn ?? today,
      firstDate: DateTime(1900),
      lastDate: today,
    );

    if (selected != null) {
      setState(() => _openedOn = selected);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBankId == null) return;

    if (_selectedHolderIds.isEmpty) {
      showAppMessage(context, AccountStrings.selectHolder);
      return;
    }

    final now = DateTimeService.timestamp();

    final account = SavingsAccount(
      id: widget.account?.id,
      accountName: _accountNameController.text.trim(),
      bankId: _selectedBankId!,
      accountNumber: _accountNumberController.text.trim(),
      accountType: _accountType,
      openedOn: _openedOn,
      closedOn: widget.account?.closedOn,
      status: widget.account?.status ?? SavingsAccountStatus.active,
      interestRate: _interestRateController.text.trim().isEmpty
          ? null
          : double.parse(_interestRateController.text.trim()),
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: widget.account?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.of(context).pop(
      SavingsAccountFormResult(
        account: account,
        holderIds: _selectedHolderIds.toList(),
      ),
    );
  }

  String? _validateInterestRate(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    final rate = double.tryParse(value.trim());

    return rate == null || rate < 0 || rate > 100
        ? DepositStrings.invalidRate
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final banksAsync = ref.watch(banksProvider);
    final usersAsync = ref.watch(usersProvider);

    final banks = banksAsync.value;
    final users = usersAsync.value;

    if (banks == null || users == null) {
      return FormDialogShell.pending(
        hasError: banksAsync.hasError || usersAsync.hasError,
        errorMessage: FormStrings.loadBanksMembersFailed,
      );
    }

    return FormDialogShell(
      title: _isEditing ? AccountStrings.editTitle : AccountStrings.addTitle,
      description: AccountStrings.formDescription,
      onCancel: () => Navigator.of(context).pop(),
      onSubmit: _save,
      submitLabel:
          _isEditing ? CommonStrings.saveChanges : AccountStrings.addSubmit,
      formKey: _formKey,
      children: [
        TextFormField(
          controller: _accountNameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: AccountStrings.accountName,
            prefixIcon: Icon(Icons.badge_outlined, size: 19),
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? FormStrings.required(AccountStrings.accountName)
              : null,
        ),
        FormRow(
          children: [
            VaultDropdownField<int>(
              initialValue: _selectedBankId,
              decoration: const InputDecoration(
                labelText: DepositStrings.bank,
                prefixIcon: Icon(Icons.account_balance_outlined, size: 19),
              ),
              items: banks
                  .where((bank) => bank.id != null)
                  .map(
                    (bank) => VaultDropdownItem(
                      value: bank.id!,
                      label: '${bank.shortName} - ${bank.branchName}',
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _selectedBankId = value),
              validator: (value) =>
                  value == null ? DepositStrings.selectBank : null,
            ),
            ChoiceFormField<SavingsAccountType>(
              label: AccountStrings.accountType,
              value: _accountType,
              options: SavingsAccountType.options,
              onChanged: (value) => setState(() => _accountType = value),
            ),
          ],
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _accountNumberController,
              decoration: const InputDecoration(
                labelText: AccountStrings.accountNumber,
                prefixIcon: Icon(Icons.numbers_rounded, size: 19),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? FormStrings.required(AccountStrings.accountNumber)
                  : null,
            ),
            TextFormField(
              controller: _interestRateController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: DepositStrings.interestRate,
                hintText: CommonStrings.optional,
                suffixText: '%',
              ),
              validator: _validateInterestRate,
            ),
          ],
        ),
        DateFormField(
          label: AccountStrings.openedOn,
          value: _openedOn,
          placeholder: CommonStrings.optional,
          onTap: _selectOpeningDate,
        ),
        HolderSelector(
          label: AccountStrings.accountHolders,
          users: users,
          selectedIds: _selectedHolderIds,
          onChanged: _toggleHolder,
        ),
        TextFormField(
          controller: _notesController,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: CommonStrings.notes,
            hintText: CommonStrings.optional,
          ),
        ),
      ],
    );
  }
}
