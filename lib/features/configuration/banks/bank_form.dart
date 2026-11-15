
import 'package:material_ui/material_ui.dart';

import '../../../models/app_bank.dart';

class BankFormDialog extends StatefulWidget {
  final Bank? bank;

  const BankFormDialog({
    super.key,
    this.bank,
  });

  @override
  State<BankFormDialog> createState() => _BankFormDialogState();
}

class _BankFormDialogState extends State<BankFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _bankNameController;
  late final TextEditingController _shortNameController;
  late final TextEditingController _branchNameController;
  late final TextEditingController _ifscController;
  late final TextEditingController _notesController;

  bool get _isEditing => widget.bank != null;

  @override
  void initState() {
    super.initState();

    final bank = widget.bank;

    _bankNameController = TextEditingController(
      text: bank?.bankName ?? '',
    );
    _shortNameController = TextEditingController(
      text: bank?.shortName ?? '',
    );
    _branchNameController = TextEditingController(
      text: bank?.branchName ?? '',
    );
    _ifscController = TextEditingController(
      text: bank?.ifscCode ?? '',
    );
    _notesController = TextEditingController(
      text: bank?.notes ?? '',
    );
  }

  @override
  void dispose() {
    _bankNameController.dispose();
    _shortNameController.dispose();
    _branchNameController.dispose();
    _ifscController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final now = DateTime.now().toIso8601String();

    final bank = Bank(
      id: widget.bank?.id,
      bankName: _bankNameController.text.trim(),
      shortName: _shortNameController.text.trim(),
      branchName: _branchNameController.text.trim(),
      ifscCode: _ifscController.text.trim().toUpperCase(),
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: widget.bank?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.of(context).pop(bank);
  }

  String? _requiredValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }

    return null;
  }

  String? _validateIfsc(String? value) {
    final requiredError = _requiredValidator(value, 'IFSC code');

    if (requiredError != null) return requiredError;

    final ifsc = value!.trim().toUpperCase();

    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(ifsc)) {
      return 'Enter a valid 11-character IFSC code';
    }

    return null;
  }

  InputDecoration _decoration(String label, IconData icon) {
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
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditing ? 'Edit Bank' : 'Add Bank',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Enter the bank and branch details.',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),

                TextFormField(
                  controller: _bankNameController,
                  decoration: _decoration(
                    'Bank Name',
                    Icons.account_balance_outlined,
                  ),
                  validator: (value) =>
                      _requiredValidator(value, 'Bank name'),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _shortNameController,
                  decoration: _decoration(
                    'Short Name',
                    Icons.short_text_rounded,
                  ),
                  validator: (value) =>
                      _requiredValidator(value, 'Short name'),
                  textCapitalization: TextCapitalization.characters,
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _branchNameController,
                  decoration: _decoration(
                    'Branch Name',
                    Icons.location_on_outlined,
                  ),
                  validator: (value) =>
                      _requiredValidator(value, 'Branch name'),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _ifscController,
                  decoration: _decoration(
                    'IFSC Code',
                    Icons.tag_rounded,
                  ),
                  validator: _validateIfsc,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 11,
                ),
                const SizedBox(height: 8),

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
                      child: Text(_isEditing ? 'Save Changes' : 'Add Bank'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
