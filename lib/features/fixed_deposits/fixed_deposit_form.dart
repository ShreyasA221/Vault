import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../app/services/interest_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/fixed_deposit.dart';
import '../../shared/feedback.dart';
import '../../shared/form_dialog.dart';
import '../../shared/form_memory.dart';
import '../../shared/linked_account_field.dart';
import '../../shared/money.dart';
import '../../shared/record_editors.dart';
import '../../shared/term.dart';

class FixedDepositFormResult {
  final FixedDeposit deposit;
  final List<int> holderIds;

  /// The user chose "Save & add another".
  final bool addAnother;

  const FixedDepositFormResult({
    required this.deposit,
    required this.holderIds,
    this.addAnother = false,
  });
}

class FixedDepositFormDialog extends ConsumerStatefulWidget {
  final FixedDeposit? deposit;
  final List<int> initialHolderIds;

  /// When set, the form starts as this FD's renewal: same bank, holders,
  /// term and payout, starting on its maturity date with its maturity
  /// amount as the principal. Only the new rate needs typing.
  final FixedDeposit? renewalOf;

  const FixedDepositFormDialog({
    super.key,
    this.deposit,
    this.initialHolderIds = const [],
    this.renewalOf,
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
  late final TextEditingController _termController;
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

  /// Whether the maturity amount was typed by hand. Until it is, it is
  /// worked out from the principal, rate and dates as they change.
  late bool _maturityAmountEdited;

  /// New records take the last bank and holders once the lists load.
  bool _defaultsApplied = false;

  /// Set after a failed submit, so the date fields can show the problem.
  String? _dateError;

  bool get _isEditing => widget.deposit != null;

  bool get _isRenewal => !_isEditing && widget.renewalOf != null;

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
    _termController = TextEditingController(
      text: deposit == null
          ? ''
          : Term.describe(deposit.startDate, deposit.maturityDate),
    );
    _maturityAmountController = TextEditingController(
      text: deposit == null ? '' : Money.toRupeeInput(deposit.maturityAmount),
    );
    _notesController = TextEditingController(text: deposit?.notes ?? '');

    _bankId = deposit?.bankId;
    _linkedAccountId = deposit?.linkedSavingsAccountId;
    _startDate = deposit?.startDate ?? DateTimeService.today();
    _maturityDate = deposit?.maturityDate;
    _interestPayout = deposit?.interestPayout ?? InterestPayout.onMaturity;
    _compounding =
        deposit?.compoundingFrequency ?? CompoundingFrequency.quarterly;
    _autoRenewal = deposit?.autoRenewal ?? false;
    _maturityAmountEdited = deposit != null;

    _selectedHolderIds.addAll(widget.initialHolderIds);
    _defaultsApplied = deposit != null;

    final old = widget.renewalOf;

    if (deposit == null && old != null) {
      // Interest paid out along the way was not added to the deposit, so
      // only an on-maturity FD rolls its interest into the new principal.
      final principal = old.interestPayout == InterestPayout.onMaturity
          ? old.maturityAmount
          : old.principalAmount;
      final term = Term.describe(old.startDate, old.maturityDate);

      _bankId = old.bankId;
      _linkedAccountId = old.linkedSavingsAccountId;
      _principalController.text = Money.toRupeeInput(principal);
      _termController.text = term;
      _startDate = old.maturityDate;
      _maturityDate = Term.parse(term)?.maturityFrom(old.maturityDate);
      _interestPayout = old.interestPayout;
      _compounding = old.compoundingFrequency;
      _autoRenewal = old.autoRenewal;
      _defaultsApplied = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _principalController.dispose();
    _rateController.dispose();
    _termController.dispose();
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
    return Money.parseRate(value ?? '') == null
        ? DepositStrings.invalidRate
        : null;
  }

  /// Fills in the maturity amount, unless it was typed by hand.
  void _recalculate() {
    if (_maturityAmountEdited) return;

    final principal = Money.parseToPaise(_principalController.text);
    final rate = Money.parseRate(_rateController.text);
    final start = _startDate;
    final maturity = _maturityDate;

    if (principal == null ||
        rate == null ||
        start == null ||
        maturity == null ||
        maturity.isBefore(start)) {
      return;
    }

    final value = InterestService.fixedDepositMaturityValue(
      principal: principal,
      rate: rate,
      start: start,
      maturity: maturity,
      payout: _interestPayout,
      compounding: _compounding,
    );

    _maturityAmountController.text = Money.toRupeeInput(value);
  }

  void _onTermChanged(String text) {
    final term = Term.parse(text);
    final start = _startDate;

    if (term == null || start == null) return;

    setState(() {
      _dateError = null;
      _maturityDate = term.maturityFrom(start);
      _recalculate();
    });
  }

  void _onStartChanged(DateTime? value) {
    setState(() {
      _dateError = null;
      _startDate = value;

      // Keep the same term from the new start.
      final term = Term.parse(_termController.text);

      if (value != null && term != null) {
        _maturityDate = term.maturityFrom(value);
      }

      _recalculate();
    });
  }

  void _onMaturityChanged(DateTime? value) {
    setState(() {
      _dateError = null;
      _maturityDate = value;

      final start = _startDate;

      // Show the term the typed date amounts to.
      if (value != null && start != null && value.isAfter(start)) {
        _termController.text = Term.describe(start, value);
      }

      _recalculate();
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

  Future<void> _addBank() async {
    final id = await editBank(context, ref);

    if (id != null && mounted) setState(() => _bankId = id);
  }

  Future<void> _addMember() async {
    final id = await addFamilyMember(context, ref);

    if (id != null && mounted) _toggleHolder(id, true);
  }

  void _save({bool addAnother = false}) {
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
    final principal = Money.parseToPaise(_principalController.text)!;

    // A name is optional: one is made from the bank and amount.
    final bank = ref
        .read(banksProvider)
        .value
        ?.where((bank) => bank.id == _bankId)
        .firstOrNull;
    final typedName = _nameController.text.trim();
    final name = typedName.isNotEmpty
        ? typedName
        : FixedDepositStrings.defaultName(
            bank?.shortName ?? '',
            Money.formatWhole(principal),
          );

    final deposit = FixedDeposit(
      id: existing?.id,
      fdName: name,
      bankId: _bankId!,
      fdNumber: _numberController.text.trim().isEmpty
          ? null
          : _numberController.text.trim(),
      principalAmount: principal,
      interestRate: Money.parseRate(_rateController.text)!,
      startDate: _startDate!,
      maturityDate: _maturityDate!,
      maturityAmount: Money.parseToPaise(_maturityAmountController.text)!,
      interestPayout: _interestPayout,
      compoundingFrequency: _compounding,
      linkedSavingsAccountId: _linkedAccountId,
      autoRenewal: _autoRenewal,
      status: existing?.status ?? FixedDepositStatus.active,
      closedOn: existing?.closedOn,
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
        addAnother: addAnother,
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

    if (!_defaultsApplied) {
      _defaultsApplied = true;
      _bankId ??= FormMemory.defaultBank(bankMap.keys);

      if (_selectedHolderIds.isEmpty) {
        _selectedHolderIds.addAll(
          FormMemory.defaultHolders(users.map((user) => user.id)),
        );
      }
    }

    return FormDialogShell(
      title: _isEditing
          ? FixedDepositStrings.editTitle
          : _isRenewal
              ? FixedDepositStrings.renewTitle
              : FixedDepositStrings.addTitle,
      description: _isRenewal
          ? FixedDepositStrings.renewDescription(widget.renewalOf!.fdName)
          : FixedDepositStrings.formDescription,
      formKey: _formKey,
      onCancel: () => Navigator.pop(context),
      onSubmit: _save,
      onSubmitAndAddAnother: _isEditing || _isRenewal
          ? null
          : () => _save(addAnother: true),
      submitLabel: _isEditing
          ? CommonStrings.saveChanges
          : _isRenewal
              ? FixedDepositStrings.renewSubmit
              : FixedDepositStrings.addSubmit,
      children: [
        BankPickerField(
          banks: banks,
          value: _bankId,
          onChanged: (value) => setState(() => _bankId = value),
          onAddBank: _addBank,
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _principalController,
              autofocus: !_isEditing && !_isRenewal,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: FixedDepositStrings.principal,
                hintText: FormStrings.amountHint,
                prefixText: '₹ ',
              ),
              validator: _requiredAmount,
              onChanged: (_) => setState(_recalculate),
            ),
            TextFormField(
              controller: _rateController,
              autofocus: _isRenewal,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: DepositStrings.interestRate,
                suffixText: '%',
              ),
              validator: _requiredRate,
              onChanged: (_) => setState(_recalculate),
            ),
          ],
        ),
        FormRow(
          children: [
            DateFormField(
              label: DepositStrings.startDate,
              value: _startDate,
              isRequired: true,
              onChanged: _onStartChanged,
              errorText: _dateError == null ? null : ' ',
            ),
            TermFormField(
              controller: _termController,
              onChanged: _onTermChanged,
            ),
            DateFormField(
              label: DepositStrings.maturityDate,
              value: _maturityDate,
              isRequired: true,
              onChanged: _onMaturityChanged,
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
              onChanged: (value) => setState(() {
                _interestPayout = value;
                _recalculate();
              }),
            ),
            ChoiceFormField<CompoundingFrequency>(
              label: FixedDepositStrings.compounding,
              value: _compounding,
              options: CompoundingFrequency.options,
              onChanged: (value) => setState(() {
                _compounding = value;
                _recalculate();
              }),
            ),
          ],
        ),
        TextFormField(
          controller: _maturityAmountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: DepositStrings.maturityAmount,
            prefixText: '₹ ',
            helperText: _maturityAmountEdited
                ? null
                : FormStrings.maturityAmountCalculated,
          ),
          validator: _requiredAmount,
          onChanged: (text) => setState(() {
            _maturityAmountEdited = text.trim().isNotEmpty;
            _recalculate();
          }),
        ),
        HolderSelector(
          label: DepositStrings.depositHolders,
          users: users,
          selectedIds: _selectedHolderIds,
          onChanged: _toggleHolder,
          onAddMember: _addMember,
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: DepositStrings.depositName,
                hintText: FormStrings.nameOptionalHint,
                prefixIcon: Icon(Icons.badge_outlined, size: 19),
              ),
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
