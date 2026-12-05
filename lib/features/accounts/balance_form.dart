import 'package:material_ui/material_ui.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../models/account_balance.dart';
import '../../models/savings_account.dart';
import '../../shared/form_dialog.dart';
import '../../shared/money.dart';

/// What the balance dialog returns.
class BalanceFormResult {
  final int balance;

  /// `yyyy-MM`, the month this balance describes.
  final String month;

  final DateTime recordedDate;
  final String? notes;

  const BalanceFormResult({
    required this.balance,
    required this.month,
    required this.recordedDate,
    this.notes,
  });
}

/// Records what a savings account held, as of a given month.
class BalanceFormDialog extends StatefulWidget {
  final SavingsAccount account;

  /// The balance already recorded for the chosen month, if any.
  final AccountBalance? existing;

  /// True when [existing] is the entry being corrected rather than just a
  /// starting point. The month is then fixed, because changing it would
  /// silently overwrite a different month's entry.
  final bool isEditing;

  const BalanceFormDialog({
    super.key,
    required this.account,
    this.existing,
    this.isEditing = false,
  });

  @override
  State<BalanceFormDialog> createState() => _BalanceFormDialogState();
}

class _BalanceFormDialogState extends State<BalanceFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  late DateTime _asOf;

  @override
  void initState() {
    super.initState();

    final existing = widget.existing;

    _amountController = TextEditingController(
      text: existing == null ? '' : Money.toRupeeInput(existing.balance),
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');

    // An edit reopens the month it belongs to; a fresh entry starts today
    // rather than on the month the last balance happened to describe.
    _asOf = widget.isEditing
        ? existing!.monthStart
        : DateTimeService.today();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Zero is a legitimate balance, so this is not [Money.parseToPaise].
  int? _parseBalance(String value) {
    final amount = double.tryParse(value.trim());

    if (amount == null || amount < 0) return null;

    return (amount * 100).round();
  }

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _asOf,
      firstDate: DateTime(1900),
      lastDate: DateTimeService.today(),
      helpText: BalanceStrings.asOfMonth,
    );

    if (picked != null) {
      setState(() => _asOf = picked);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final notes = _notesController.text.trim();

    Navigator.of(context).pop(
      BalanceFormResult(
        balance: _parseBalance(_amountController.text)!,
        month: DateTimeService.monthKey(_asOf.year, _asOf.month),
        recordedDate: _asOf,
        notes: notes.isEmpty ? null : notes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormDialogShell(
      title: widget.isEditing
          ? BalanceStrings.editTitle
          : BalanceStrings.recordTitle,
      description: BalanceStrings.recordDescription,
      width: 480,
      formKey: _formKey,
      onCancel: () => Navigator.of(context).pop(),
      onSubmit: _save,
      submitLabel: BalanceStrings.submit,
      children: [
        TextFormField(
          initialValue: widget.account.accountName,
          readOnly: true,
          enabled: false,
          decoration: const InputDecoration(
            labelText: AccountStrings.accountName,
            prefixIcon: Icon(
              Icons.account_balance_wallet_outlined,
              size: 19,
            ),
          ),
        ),
        FormRow(
          children: [
            TextFormField(
              controller: _amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: BalanceStrings.amount,
                prefixText: '₹ ',
              ),
              validator: (value) => _parseBalance(value ?? '') == null
                  ? BalanceStrings.invalidAmount
                  : null,
              onFieldSubmitted: (_) => _save(),
            ),
            DateFormField(
              label: BalanceStrings.asOfMonth,
              value: _asOf,
              onTap: widget.isEditing ? null : _pickMonth,
            ),
          ],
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
