
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/bank_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../../models/app_user.dart';
import '../../../models/app_bank.dart';
import '../../../models/savings_account.dart';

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
  String _accountType = 'Savings';
  DateTime? _openedOn;

  bool get _isEditing => widget.account != null;

  static const List<String> _accountTypes = [
    'Savings',
    'Salary',
    'Current',
    'NRE',
    'NRO',
    'Other',
  ];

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

    _notesController = TextEditingController(
      text: account?.notes ?? '',
    );

    _selectedBankId = account?.bankId;
    _accountType = account?.accountType ?? 'Savings';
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
    final now = DateTime.now();

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _openedOn ?? now,
      firstDate: DateTime(1900),
      lastDate: now,
    );

    if (selectedDate != null) {
      setState(() {
        _openedOn = selectedDate;
      });
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedBankId == null) return;

    if (_selectedHolderIds.isEmpty) {
      _showMessage('Select at least one account holder.');
      return;
    }

    final now = DateTime.now().toIso8601String();

    final account = SavingsAccount(
      id: widget.account?.id,
      accountName: _accountNameController.text.trim(),
      bankId: _selectedBankId!,
      accountNumber: _accountNumberController.text.trim(),
      accountType: _accountType,
      openedOn: _openedOn,
      closedOn: widget.account?.closedOn,
      status: widget.account?.status ?? 'Active',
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String? _requiredValidator(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return '$field is required';
    }

    return null;
  }

  String? _validateInterestRate(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    final rate = double.tryParse(value.trim());

    if (rate == null || rate < 0 || rate > 100) {
      return 'Enter a valid interest rate (0–100)';
    }

    return null;
  }

  InputDecoration _decoration(
    String label,
    IconData icon,
  ) {
    final colors = Theme.of(context).colorScheme;

    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 19),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: colors.primary,
          width: 1.5,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
    );
  }

  Widget _buildHolderSelection(
    List<AppUser> users,
    Color textColor,
  ) {
    if (users.isEmpty) {
      return Text(
        'Add family members in Configuration first.',
        style: TextStyle(
          fontSize: 12,
          color: textColor,
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: users.map((user) {
        final selected = _selectedHolderIds.contains(user.id);

        return FilterChip(
          label: Text(user.name),
          selected: selected,
          onSelected: (value) {
            _toggleHolder(user.id, value);
          },
        );
      }).toList(),
    );
  }

  Widget _buildForm(
    List<Bank> banks,
    List<AppUser> users,
  ) {
    final colors = Theme.of(context).colorScheme;

    final hasSelectedBank = banks.any(
      (bank) => bank.id == _selectedBankId,
    );

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _isEditing ? 'Edit Savings Account' : 'Add Savings Account',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Enter account details and select its holders.',
            style: TextStyle(
              fontSize: 13,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),

          TextFormField(
            controller: _accountNameController,
            decoration: _decoration(
              'Account Name',
              Icons.account_balance_wallet_outlined,
            ),
            validator: (value) =>
                _requiredValidator(value, 'Account name'),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 16),

          DropdownButtonFormField<int>(
            value: hasSelectedBank ? _selectedBankId : null,
            isExpanded: true,
            decoration: _decoration(
              'Bank / Branch',
              Icons.account_balance_outlined,
            ),
            items: banks.map((bank) {
              return DropdownMenuItem<int>(
                value: bank.id!,
                child: Text(
                  '${bank.shortName} - ${bank.branchName}',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedBankId = value;
              });
            },
            validator: (value) =>
                value == null ? 'Select a bank branch' : null,
          ),

          if (banks.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Add a bank branch in Configuration first.',
              style: TextStyle(
                fontSize: 11,
                color: colors.error,
              ),
            ),
          ],

          const SizedBox(height: 16),

          TextFormField(
            controller: _accountNumberController,
            decoration: _decoration(
              'Account Number',
              Icons.numbers_rounded,
            ),
            validator: (value) =>
                _requiredValidator(value, 'Account number'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),

          DropdownButtonFormField<String>(
            value: _accountType,
            isExpanded: true,
            decoration: _decoration(
              'Account Type',
              Icons.category_outlined,
            ),
            items: _accountTypes.map((type) {
              return DropdownMenuItem(
                value: type,
                child: Text(type),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _accountType = value;
                });
              }
            },
          ),
          const SizedBox(height: 16),

          OutlinedButton.icon(
            onPressed: _selectOpeningDate,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(
              _openedOn == null
                  ? 'Select Opening Date (Optional)'
                  : 'Opened on: ${_openedOn!.day.toString().padLeft(2, '0')}/'
                      '${_openedOn!.month.toString().padLeft(2, '0')}/'
                      '${_openedOn!.year}',
            ),
          ),
          const SizedBox(height: 16),

          TextFormField(
            controller: _interestRateController,
            decoration: _decoration(
              'Interest Rate % (Optional)',
              Icons.percent_rounded,
            ),
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            validator: _validateInterestRate,
          ),
          const SizedBox(height: 22),

          Text(
            'Account Holders',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Select one or more family members.',
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),

          _buildHolderSelection(
            users,
            colors.onSurfaceVariant,
          ),

          const SizedBox(height: 20),

          TextFormField(
            controller: _notesController,
            decoration: _decoration(
              'Notes (Optional)',
              Icons.notes_rounded,
            ),
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
          ),

          const SizedBox(height: 24),

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _save,
                child: Text(
                  _isEditing ? 'Save Changes' : 'Add Account',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final banksAsync = ref.watch(banksProvider);
    final usersAsync = ref.watch(usersProvider);
    final colors = Theme.of(context).colorScheme;

    if (banksAsync.isLoading || usersAsync.isLoading) {
      return const Dialog(
        child: SizedBox(
          width: 420,
          height: 220,
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    if (banksAsync.hasError || usersAsync.hasError) {
      return Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: colors.error,
                size: 36,
              ),
              const SizedBox(height: 12),
              const Text('Unable to load banks or family members.'),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      );
    }

    final banks = banksAsync.value ?? <Bank>[];
    final users = usersAsync.value ?? <AppUser>[];

    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _buildForm(banks, users),
        ),
      ),
    );
  }
}
