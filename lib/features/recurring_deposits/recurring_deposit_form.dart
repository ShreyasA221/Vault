
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/recurring_deposit.dart';
import '../../../models/app_bank.dart';
import '../../../models/app_user.dart';
import '../../../models/savings_account.dart';

import '../../data/providers/bank_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../data/providers/savings_accounts_provider.dart';


class RecurringDepositFormResult {
  final RecurringDeposit deposit;
  final List<int> holderIds;

  const RecurringDepositFormResult({
    required this.deposit,
    required this.holderIds,
  });
}

class RecurringDepositFormDialog extends ConsumerStatefulWidget {
  final RecurringDeposit? deposit;
  final List<int> initialHolderIds;

  const RecurringDepositFormDialog({
    super.key,
    this.deposit,
    this.initialHolderIds = const [],
  });

  @override
  ConsumerState<RecurringDepositFormDialog> createState() =>
      _RecurringDepositFormDialogState();
}

class _RecurringDepositFormDialogState
    extends ConsumerState<RecurringDepositFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _numberController;
  late final TextEditingController _installmentController;
  late final TextEditingController _rateController;
  late final TextEditingController _maturityAmountController;
  late final TextEditingController _installmentDayController;
  late final TextEditingController _notesController;

  int? _bankId;
  int? _linkedAccountId;

  DateTime? _startDate;
  DateTime? _maturityDate;

  bool _autoDebit = false;
  final Set<int> _selectedHolderIds = {};

  @override
  void initState() {
    super.initState();

    final deposit = widget.deposit;

    _nameController = TextEditingController(text: deposit?.rdName ?? '');
    _numberController = TextEditingController(text: deposit?.rdNumber ?? '');
    _installmentController = TextEditingController(
      text: deposit == null ? '' : _rupees(deposit.monthlyInstallment),
    );
    _rateController = TextEditingController(
      text: deposit?.interestRate.toString() ?? '',
    );
    _maturityAmountController = TextEditingController(
      text: deposit == null ? '' : _rupees(deposit.maturityAmount),
    );
    _installmentDayController = TextEditingController(
      text: deposit?.installmentDay?.toString() ?? '',
    );
    _notesController = TextEditingController(text: deposit?.notes ?? '');

    _bankId = deposit?.bankId;
    _linkedAccountId = deposit?.linkedSavingsAccountId;
    _startDate = deposit?.startDate;
    _maturityDate = deposit?.maturityDate;
    _autoDebit = deposit?.autoDebit ?? false;

    _selectedHolderIds.addAll(widget.initialHolderIds);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _installmentController.dispose();
    _rateController.dispose();
    _maturityAmountController.dispose();
    _installmentDayController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _rupees(int paise) => (paise / 100).toStringAsFixed(2);

  int? _toPaise(String value) {
    final amount = double.tryParse(value.trim());
    if (amount == null || amount <= 0) return null;
    return (amount * 100).round();
  }

  String? _requiredAmount(String? value) {
    if (_toPaise(value ?? '') == null) {
      return 'Enter a valid amount';
    }
    return null;
  }

  String? _requiredRate(String? value) {
    final rate = double.tryParse(value?.trim() ?? '');
    if (rate == null || rate < 0 || rate > 100) {
      return 'Enter a rate between 0 and 100';
    }
    return null;
  }

  String? _validateInstallmentDay(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    final day = int.tryParse(value.trim());

    if (day == null || day < 1 || day > 31) {
      return 'Enter a day between 1 and 31';
    }

    return null;
  }

  Future<void> _pickDate({required bool isStartDate}) async {
    final selected = isStartDate ? _startDate : _maturityDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: selected ?? DateTime.now(),
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    setState(() {
      if (isStartDate) {
        _startDate = picked;
      } else {
        _maturityDate = picked;
      }
    });
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Select date';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    if (_bankId == null ||
        _startDate == null ||
        _maturityDate == null) {
      return;
    }

    if (!_maturityDate!.isAfter(_startDate!) &&
        !_sameDate(_maturityDate!, _startDate!)) {
      _showError('Maturity date must be on or after the start date.');
      return;
    }

    if (_selectedHolderIds.isEmpty) {
      _showError('Select at least one deposit holder.');
      return;
    }

    final now = DateTime.now().toIso8601String();
    final existing = widget.deposit;

    final installmentDayText = _installmentDayController.text.trim();

    final deposit = RecurringDeposit(
      id: existing?.id,
      rdName: _nameController.text.trim(),
      bankId: _bankId!,
      rdNumber: _numberController.text.trim().isEmpty
          ? null
          : _numberController.text.trim(),
      monthlyInstallment: _toPaise(_installmentController.text)!,
      interestRate: double.parse(_rateController.text.trim()),
      startDate: _startDate!,
      maturityDate: _maturityDate!,
      maturityAmount: _toPaise(_maturityAmountController.text)!,
      installmentDay: installmentDayText.isEmpty
          ? null
          : int.parse(installmentDayText),
      linkedSavingsAccountId: _linkedAccountId,
      autoDebit: _autoDebit,
      status: existing?.status ?? RecurringDepositStatus.active,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.pop(
      context,
      RecurringDepositFormResult(
        deposit: deposit,
        holderIds: _selectedHolderIds.toList(),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final banksAsync = ref.watch(banksProvider);
    final usersAsync = ref.watch(usersProvider);
    final accountsAsync = ref.watch(savingsAccountsProvider);

    if (banksAsync.isLoading ||
        usersAsync.isLoading ||
        accountsAsync.isLoading) {
      return const AlertDialog(
        content: SizedBox(
          height: 100,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (banksAsync.hasError ||
        usersAsync.hasError ||
        accountsAsync.hasError) {
      return AlertDialog(
        title: const Text('Unable to load form data'),
        content: const Text(
          'Please check your banks, family members and savings accounts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      );
    }

    final banks = banksAsync.value ?? <Bank>[];
    final users = usersAsync.value ?? <AppUser>[];
    final accounts = accountsAsync.value ?? <SavingsAccount>[];

    return AlertDialog(
      title: Text(
        widget.deposit == null
            ? 'Add Recurring Deposit'
            : 'Edit Recurring Deposit',
      ),
      content: SizedBox(
        width: 540,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _field(
                  'Deposit name',
                  _nameController,
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter a deposit name'
                          : null,
                ),
                const SizedBox(height: 14),
                _field('RD number (optional)', _numberController),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  value: _bankId,
                  decoration: const InputDecoration(
                    labelText: 'Bank',
                    border: OutlineInputBorder(),
                  ),
                  items: banks.map((bank) {
                    return DropdownMenuItem(
                      value: bank.id!,
                      child: Text(
                        '${bank.shortName} - ${bank.branchName}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _bankId = value),
                  validator: (value) =>
                      value == null ? 'Select a bank' : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        'Monthly installment (₹)',
                        _installmentController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: _requiredAmount,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(
                        'Interest rate (%)',
                        _rateController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: _requiredRate,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _dateField(
                        'Start date',
                        _startDate,
                        () => _pickDate(isStartDate: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dateField(
                        'Maturity date',
                        _maturityDate,
                        () => _pickDate(isStartDate: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _field(
                  'Maturity amount (₹)',
                  _maturityAmountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: _requiredAmount,
                ),
                const SizedBox(height: 14),
                _field(
                  'Installment due day (optional)',
                  _installmentDayController,
                  keyboardType: TextInputType.number,
                  validator: _validateInstallmentDay,
                ),
                const SizedBox(height: 6),
                Text(
                  'Leave blank to use the start date day for each month.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int?>(
                  value: _linkedAccountId,
                  decoration: const InputDecoration(
                    labelText: 'Linked savings account (optional)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('None'),
                    ),
                    ...accounts.map(
                      (account) => DropdownMenuItem<int?>(
                        value: account.id,
                        child: Text(
                          '${account.accountName} • '
                          '•••• ${_lastFour(account.accountNumber)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() => _linkedAccountId = value);
                  },
                ),
                const SizedBox(height: 14),
                _holderSelector(users),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto debit'),
                  value: _autoDebit,
                  onChanged: (value) {
                    setState(() => _autoDebit = value);
                  },
                ),
                const SizedBox(height: 8),
                _field(
                  'Notes (optional)',
                  _notesController,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _dateField(
    String label,
    DateTime? date,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
        ).copyWith(labelText: label),
        child: Text(_formatDate(date)),
      ),
    );
  }

  Widget _holderSelector(List<AppUser> users) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Deposit holders',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: users.map((user) {
            return FilterChip(
              label: Text(user.name),
              selected: _selectedHolderIds.contains(user.id),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedHolderIds.add(user.id);
                  } else {
                    _selectedHolderIds.remove(user.id);
                  }
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  String _lastFour(String number) {
    if (number.length <= 4) return number;
    return number.substring(number.length - 4);
  }
}
