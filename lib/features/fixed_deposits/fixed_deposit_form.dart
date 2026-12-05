import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/fixed_deposit.dart';
import '../../shared/feedback.dart';
import '../../shared/form_dialog.dart';
import '../../shared/linked_account_field.dart';
import '../../shared/money.dart';
import '../../shared/vault_dropdown.dart';

class FixedDepositFormResult {
  final FixedDeposit deposit;
  final List<int> holderIds;

  const FixedDepositFormResult({
    required this.deposit,
    required this.holderIds,
  });
}

class FixedDepositFormDialog extends ConsumerStatefulWidget {
  final FixedDeposit? deposit;
  final List<int> initialHolderIds;

  const FixedDepositFormDialog({
    super.key,
    this.deposit,
    this.initialHolderIds = const [],
  });

  @override
  ConsumerState<FixedDepositFormDialog> createState() =>
      _FixedDepositFormDialogState();
}

class _FixedDepositFormDialogState
    extends ConsumerState<FixedDepositFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _numberController;
  late final TextEditingController _principalController;
  late final TextEditingController _rateController;
  late final TextEditingController _maturityAmountController;
  late final TextEditingController _notesController;

  int? _bankId;
  int? _linkedAccountId;

  DateTime? _startDate;
  DateTime? _maturityDate;

  InterestPayout _interestPayout = InterestPayout.onMaturity;
  CompoundingFrequency _compounding = CompoundingFrequency.quarterly;

  bool _autoRenewal = false;
  final Set<int> _selectedHolderIds = {};

  /// Set after a failed submit, so the date fields can show the problem.
  String? _dateError;

  bool get _isEditing => widget.deposit != null;

  @override
  void initState() {
    super.initState();

    final deposit = widget.deposit;

    _nameController = TextEditingController(text: deposit?.fdName ?? '');
    _numberController = TextEditingController(text: deposit?.fdNumber ?? '');
    _principalController = TextEditingController(
      text: deposit == null ? '' : Money.toRupeeInput(deposit.principalAmount),
    );
    _rateController = TextEditingController(
      text: deposit?.interestRate.toString() ?? '',
    );
    _maturityAmountController = TextEditingController(
      text: deposit == null ? '' : Money.toRupeeInput(deposit.maturityAmount),
    );
    _notesController = TextEditingController(text: deposit?.notes ?? '');

    _bankId = deposit?.bankId;
    _linkedAccountId = deposit?.linkedSavingsAccountId;
    _startDate = deposit?.startDate;
    _maturityDate = deposit?.maturityDate;
    _interestPayout = deposit?.interestPayout ?? InterestPayout.onMaturity;
    _compounding =
        deposit?.compoundingFrequency ?? CompoundingFrequency.quarterly;
    _autoRenewal = deposit?.autoRenewal ?? false;

    _selectedHolderIds.addAll(widget.initialHolderIds);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _principalController.dispose();
    _rateController.dispose();
    _maturityAmountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String? _requiredAmount(String? value) {
    return Money.parseToPaise(value ?? '') == null
        ? DepositStrings.invalidAmount
        : null;
  }

  String? _requiredRate(String? value) {
    final rate = double.tryParse(value?.trim() ?? '');

    return rate == null || rate < 0 || rate > 100
        ? DepositStrings.invalidRate
        : null;
  }

  Future<void> _pickDate({required bool isStartDate}) async {
    final selected = isStartDate ? _startDate : _maturityDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: selected ?? DateTimeService.today(),
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    setState(() {
      _dateError = null;

      if (isStartDate) {
        _startDate = picked;
      } else {
        _maturityDate = picked;
      }
    });
  }

  /// Holder changes can invalidate the linked account, so it is cleared when
  /// the account is no longer held by anyone on this deposit.
  void _toggleHolder(int userId, bool selected) {
    setState(() {
      if (selected) {
        _selectedHolderIds.add(userId);
      } else {
        _selectedHolderIds.remove(userId);
      }

      final holdersByAccount =
          ref.read(savingsAccountHoldersMapProvider).value ??
              const <int, List<int>>{};

      final accounts = ref.read(savingsAccountsProvider).value ?? const [];

      final stillSelectable = LinkedAccountField.selectableFor(
        accounts: accounts,
        holdersByAccount: holdersByAccount,
        selectedHolderIds: _selectedHolderIds,
      ).any((account) => account.id == _linkedAccountId);

      if (!stillSelectable) _linkedAccountId = null;
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    if (_startDate == null || _maturityDate == null) {
      setState(() => _dateError = DepositStrings.dateRequired);
      return;
    }

    if (_maturityDate!.isBefore(_startDate!) &&
        !DateTimeService.isSameDate(_maturityDate!, _startDate!)) {
      setState(() => _dateError = DepositStrings.maturityBeforeStart);
      return;
    }

    if (_selectedHolderIds.isEmpty) {
      showAppMessage(context, DepositStrings.selectHolder);
      return;
    }

    final now = DateTimeService.timestamp();
    final existing = widget.deposit;

    final deposit = FixedDeposit(
      id: existing?.id,
      fdName: _nameController.text.trim(),
      bankId: _bankId!,
      fdNumber: _numberController.text.trim().isEmpty
          ? null
          : _numberController.text.trim(),
      principalAmount: Money.parseToPaise(_principalController.text)!,
      interestRate: double.parse(_rateController.text.trim()),
      startDate: _startDate!,
      maturityDate: _maturityDate!,
      maturityAmount: Money.parseToPaise(_maturityAmountController.text)!,
      interestPayout: _interestPayout,
      compoundingFrequency: _compounding,
      linkedSavingsAccountId: _linkedAccountId,
      autoRenewal: _autoRenewal,
      status: existing?.status ?? FixedDepositStatus.active,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.pop(
      context,
      FixedDepositFormResult(
        deposit: deposit,
        holderIds: _selectedHolderIds.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final banksAsync = ref.watch(banksProvider);
    final usersAsync = ref.watch(usersProvider);
    final accountsAsync = ref.watch(savingsAccountsProvider);
    final holdersAsync = ref.watch(savingsAccountHoldersMapProvider);

    final banks = banksAsync.value;
    final users = usersAsync.value;
    final accounts = accountsAsync.value;

    if (banks == null || users == null || accounts == null) {
      return FormDialogShell.pending(
        hasError: banksAsync.hasError ||
            usersAsync.hasError ||
            accountsAsync.hasError,
        errorMessage: FormStrings.loadFormDataFailed,
      );
    }

    final bankMap = {
      for (final bank in banks)
        if (bank.id != null) bank.id!: bank,
    };

    return FormDialogShell(
      title: _isEditing
          ? FixedDepositStrings.editTitle
          : FixedDepositStrings.addTitle,
      description: FixedDepositStrings.formDescription,
      formKey: _formKey,
      onCancel: () => Navigator.pop(context),
      onSubmit: _save,
      submitLabel: _isEditing
          ? CommonStrings.saveChanges
          : FixedDepositStrings.addSubmit,
      children: [
        FormRow(
          children: [
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: DepositStrings.depositName,
                prefixIcon: Icon(Icons.badge_outlined, size: 19),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? DepositStrings.enterDepositName
                  : null,
            ),
            TextFormField(
              controller: _numberController,
              decoration: const InputDecoration(
                labelText: FixedDepositStrings.number,
                hintText: CommonStrings.optional,
                prefixIcon: Icon(Icons.numbers_rounded, size: 19),
              ),
            ),
          ],
        ),
        VaultDropdownField<int>(
          initialValue: _bankId,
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
          onChanged: (value) => setState(() => _bankId = value),
          validator: (value) =>
              value == null ? DepositStrings.selectBank : null,
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _principalController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: FixedDepositStrings.principal,
                prefixText: '₹ ',
              ),
              validator: _requiredAmount,
            ),
            TextFormField(
              controller: _maturityAmountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: DepositStrings.maturityAmount,
                prefixText: '₹ ',
              ),
              validator: _requiredAmount,
            ),
            TextFormField(
              controller: _rateController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: DepositStrings.interestRate,
                suffixText: '%',
              ),
              validator: _requiredRate,
            ),
          ],
        ),
        FormRow(
          children: [
            DateFormField(
              label: DepositStrings.startDate,
              value: _startDate,
              onTap: () => _pickDate(isStartDate: true),
              errorText: _dateError == null ? null : ' ',
            ),
            DateFormField(
              label: DepositStrings.maturityDate,
              value: _maturityDate,
              onTap: () => _pickDate(isStartDate: false),
              errorText: _dateError,
            ),
          ],
        ),
        FormRow(
          children: [
            ChoiceFormField<InterestPayout>(
              label: FixedDepositStrings.payout,
              value: _interestPayout,
              options: InterestPayout.options,
              onChanged: (value) => setState(() => _interestPayout = value),
            ),
            ChoiceFormField<CompoundingFrequency>(
              label: FixedDepositStrings.compounding,
              value: _compounding,
              options: CompoundingFrequency.options,
              onChanged: (value) => setState(() => _compounding = value),
            ),
          ],
        ),
        HolderSelector(
          label: DepositStrings.depositHolders,
          users: users,
          selectedIds: _selectedHolderIds,
          onChanged: _toggleHolder,
        ),
        LinkedAccountField(
          accounts: accounts,
          banks: bankMap,
          holdersByAccount:
              holdersAsync.value ?? const <int, List<int>>{},
          selectedHolderIds: _selectedHolderIds,
          value: _linkedAccountId,
          onChanged: (value) => setState(() => _linkedAccountId = value),
        ),
        SwitchFormField(
          label: FixedDepositStrings.autoRenewal,
          description: FixedDepositStrings.autoRenewalHint,
          value: _autoRenewal,
          onChanged: (value) => setState(() => _autoRenewal = value),
        ),
        TextFormField(
          controller: _notesController,
          maxLines: 2,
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
