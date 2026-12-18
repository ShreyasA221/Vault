import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/savings_account.dart';
import '../../shared/feedback.dart';
import '../../shared/form_dialog.dart';
import '../../shared/form_memory.dart';
import '../../shared/money.dart';
import '../../shared/record_editors.dart';

class SavingsAccountFormResult {
  final SavingsAccount account;
  final List<int> holderIds;

  /// The user chose "Save & add another".
  final bool addAnother;

  const SavingsAccountFormResult({
    required this.account,
    required this.holderIds,
    this.addAnother = false,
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

  /// New records take the last bank and holders once the lists load.
  late bool _defaultsApplied;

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
    _defaultsApplied = account != null;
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

  Future<void> _addBank() async {
    final id = await editBank(context, ref);

    if (id != null && mounted) setState(() => _selectedBankId = id);
  }

  Future<void> _addMember() async {
    final id = await addFamilyMember(context, ref);

    if (id != null && mounted) _toggleHolder(id, true);
  }

  void _save({bool addAnother = false}) {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBankId == null) return;

    if (_selectedHolderIds.isEmpty) {
      showAppMessage(context, AccountStrings.selectHolder);
      return;
    }

    final now = DateTimeService.timestamp();
    final number = _accountNumberController.text.trim();

    // A name is optional: one is made from the bank, type and last digits.
    final bank = ref
        .read(banksProvider)
        .value
        ?.where((bank) => bank.id == _selectedBankId)
        .firstOrNull;
    final typedName = _accountNameController.text.trim();
    final lastDigits =
        number.length > 4 ? number.substring(number.length - 4) : number;
    final name = typedName.isNotEmpty
        ? typedName
        : AccountStrings.defaultName(
            bank?.shortName ?? '',
            _accountType.label,
            lastDigits,
          );

    final account = SavingsAccount(
      id: widget.account?.id,
      accountName: name,
      bankId: _selectedBankId!,
      accountNumber: _accountNumberController.text.trim(),
      accountType: _accountType,
      openedOn: _openedOn,
      closedOn: widget.account?.closedOn,
      status: widget.account?.status ?? SavingsAccountStatus.active,
      interestRate: _interestRateController.text.trim().isEmpty
          ? null
          : Money.parseRate(_interestRateController.text),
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
        addAnother: addAnother,
      ),
    );
  }

  String? _validateInterestRate(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    return Money.parseRate(value) == null ? DepositStrings.invalidRate : null;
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

    if (!_defaultsApplied) {
      _defaultsApplied = true;
      _selectedBankId ??= FormMemory.defaultBank(
        banks.where((bank) => bank.id != null).map((bank) => bank.id!),
      );

      if (_selectedHolderIds.isEmpty) {
        _selectedHolderIds.addAll(
          FormMemory.defaultHolders(users.map((user) => user.id)),
        );
      }
    }

    return FormDialogShell(
      title: _isEditing ? AccountStrings.editTitle : AccountStrings.addTitle,
      description: AccountStrings.formDescription,
      onCancel: () => Navigator.of(context).pop(),
      onSubmit: _save,
      onSubmitAndAddAnother:
          _isEditing ? null : () => _save(addAnother: true),
      submitLabel:
          _isEditing ? CommonStrings.saveChanges : AccountStrings.addSubmit,
      formKey: _formKey,
      children: [
        BankPickerField(
          banks: banks,
          value: _selectedBankId,
          onChanged: (value) => setState(() => _selectedBankId = value),
          onAddBank: _addBank,
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _accountNumberController,
              autofocus: !_isEditing,
              decoration: const InputDecoration(
                labelText: AccountStrings.accountNumber,
                prefixIcon: Icon(Icons.numbers_rounded, size: 19),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? FormStrings.required(AccountStrings.accountNumber)
                  : null,
            ),
            ChoiceFormField<SavingsAccountType>(
              label: AccountStrings.accountType,
              value: _accountType,
              options: SavingsAccountType.optionsFor(_accountType),
              onChanged: (value) => setState(() => _accountType = value),
            ),
          ],
        ),
        HolderSelector(
          label: AccountStrings.accountHolders,
          users: users,
          selectedIds: _selectedHolderIds,
          onChanged: _toggleHolder,
          onAddMember: _addMember,
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _accountNameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: AccountStrings.accountName,
                hintText: FormStrings.nameOptionalHint,
                prefixIcon: Icon(Icons.badge_outlined, size: 19),
              ),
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
          hintText: CommonStrings.optional,
          lastDate: DateTimeService.today(),
          onChanged: (value) => setState(() => _openedOn = value),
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
