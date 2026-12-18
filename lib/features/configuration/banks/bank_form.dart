import 'package:material_ui/material_ui.dart';

import '../../../app/services/date_time_service.dart';
import '../../../constants/app_strings.dart';
import '../../../constants/indian_banks.dart';
import '../../../models/app_bank.dart';
import '../../../shared/form_dialog.dart';

class BankFormDialog extends StatefulWidget {
  final Bank? bank;

  /// Names of banks already in Vault, suggested ahead of the built-in list
  /// so a second branch of a bank is spelt the same as the first.
  final List<String> existingNames;

  const BankFormDialog({
    super.key,
    this.bank,
    this.existingNames = const [],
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

  /// Whether the short name was typed by hand. Until it is, it follows the
  /// bank name.
  late bool _shortNameEdited;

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

    _shortNameEdited = bank != null;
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

  void _onBankNameChanged(String name) {
    if (_shortNameEdited) return;

    _shortNameController.text = name.trim().isEmpty ? '' : shortNameFor(name);
  }

  Iterable<String> _suggestions(TextEditingValue value) {
    final query = value.text.trim().toLowerCase();

    if (query.isEmpty) return const [];

    final names = <String>{
      ...widget.existingNames,
      ...indianBanks.keys,
    };

    bool matches(String name) {
      final lower = name.toLowerCase();

      return lower.contains(query) ||
          (indianBanks[name]?.toLowerCase().startsWith(query) ?? false);
    }

    final starts = names.where(
      (name) => name.toLowerCase().startsWith(query),
    );
    final others = names.where(
      (name) => matches(name) && !name.toLowerCase().startsWith(query),
    );

    return [...starts, ...others].take(8);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final now = DateTimeService.timestamp();
    final name = _bankNameController.text.trim();
    final shortName = _shortNameController.text.trim();
    final ifsc = _ifscController.text.trim().toUpperCase();
    final notes = _notesController.text.trim();

    final bank = Bank(
      id: widget.bank?.id,
      bankName: name,
      shortName: shortName.isEmpty ? shortNameFor(name) : shortName,
      branchName: _branchNameController.text.trim(),
      ifscCode: ifsc.isEmpty ? null : ifsc,
      notes: notes.isEmpty ? null : notes,
      createdAt: widget.bank?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.of(context).pop(bank);
  }

  String? _validateIfsc(String? value) {
    final ifsc = value?.trim().toUpperCase() ?? '';

    if (ifsc.isEmpty) return null;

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
        Autocomplete<String>(
          initialValue: TextEditingValue(text: _bankNameController.text),
          optionsBuilder: _suggestions,
          onSelected: (name) {
            _bankNameController.text = name;
            _onBankNameChanged(name);
          },
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
            // Autocomplete owns this controller. Typing is mirrored into ours
            // here; picking a suggestion is mirrored in onSelected.
            return TextFormField(
              onChanged: (text) {
                _bankNameController.text = text;
                _onBankNameChanged(text);
              },
              controller: controller,
              focusNode: focusNode,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: BankStrings.bankName,
                hintText: BankStrings.bankNameHint,
                prefixIcon: Icon(Icons.account_balance_outlined, size: 19),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? FormStrings.required(BankStrings.bankName)
                  : null,
              onFieldSubmitted: (_) => onSubmitted(),
            );
          },
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _shortNameController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: BankStrings.shortName,
                hintText: BankStrings.shortNameHint,
                prefixIcon: Icon(Icons.short_text_rounded, size: 19),
              ),
              onChanged: (_) => _shortNameEdited = true,
            ),
            TextFormField(
              controller: _branchNameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: BankStrings.branchName,
                hintText: CommonStrings.optional,
                prefixIcon: Icon(Icons.location_on_outlined, size: 19),
              ),
            ),
          ],
        ),
        TextFormField(
          controller: _ifscController,
          textCapitalization: TextCapitalization.characters,
          maxLength: 11,
          decoration: const InputDecoration(
            labelText: BankStrings.ifscCode,
            hintText: CommonStrings.optional,
            counterText: '',
            prefixIcon: Icon(Icons.tag_rounded, size: 19),
          ),
          validator: _validateIfsc,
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
