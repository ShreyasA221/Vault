import 'package:material_ui/material_ui.dart';

import '../../../app/services/date_time_service.dart';
import '../../../constants/app_strings.dart';
import '../../../models/app_bank.dart';
import '../../../shared/form_dialog.dart';

class BankFormDialog extends StatefulWidget {
  final Bank? bank;

  const BankFormDialog({super.key, this.bank});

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

    _bankNameController = TextEditingController(text: bank?.bankName ?? '');
    _shortNameController = TextEditingController(text: bank?.shortName ?? '');
    _branchNameController = TextEditingController(
      text: bank?.branchName ?? '',
    );
    _ifscController = TextEditingController(text: bank?.ifscCode ?? '');
    _notesController = TextEditingController(text: bank?.notes ?? '');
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

    final now = DateTimeService.timestamp();
    final notes = _notesController.text.trim();

    final bank = Bank(
      id: widget.bank?.id,
      bankName: _bankNameController.text.trim(),
      shortName: _shortNameController.text.trim(),
      branchName: _branchNameController.text.trim(),
      ifscCode: _ifscController.text.trim().toUpperCase(),
      notes: notes.isEmpty ? null : notes,
      createdAt: widget.bank?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.of(context).pop(bank);
  }

  String? _required(String? value, String field) {
    return value == null || value.trim().isEmpty
        ? FormStrings.required(field)
        : null;
  }

  String? _validateIfsc(String? value) {
    final missing = _required(value, BankStrings.ifscCode);

    if (missing != null) return missing;

    final ifsc = value!.trim().toUpperCase();

    // Four letters, a zero, then six alphanumerics.
    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(ifsc)) {
      return BankStrings.invalidIfsc;
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FormDialogShell(
      title: _isEditing ? BankStrings.editTitle : BankStrings.addTitle,
      description: BankStrings.formDescription,
      width: 520,
      formKey: _formKey,
      onCancel: () => Navigator.of(context).pop(),
      onSubmit: _save,
      submitLabel:
          _isEditing ? CommonStrings.saveChanges : BankStrings.addSubmit,
      children: [
        FormRow(
          children: [
            TextFormField(
              controller: _bankNameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: BankStrings.bankName,
                prefixIcon: Icon(Icons.account_balance_outlined, size: 19),
              ),
              validator: (value) => _required(value, BankStrings.bankName),
            ),
            TextFormField(
              controller: _shortNameController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: BankStrings.shortName,
                prefixIcon: Icon(Icons.short_text_rounded, size: 19),
              ),
              validator: (value) => _required(value, BankStrings.shortName),
            ),
          ],
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _branchNameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: BankStrings.branchName,
                prefixIcon: Icon(Icons.location_on_outlined, size: 19),
              ),
              validator: (value) =>
                  _required(value, BankStrings.branchName),
            ),
            TextFormField(
              controller: _ifscController,
              textCapitalization: TextCapitalization.characters,
              maxLength: 11,
              decoration: const InputDecoration(
                labelText: BankStrings.ifscCode,
                counterText: '',
                prefixIcon: Icon(Icons.tag_rounded, size: 19),
              ),
              validator: _validateIfsc,
            ),
          ],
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
