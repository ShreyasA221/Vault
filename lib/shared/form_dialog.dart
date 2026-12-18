import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/services/date_time_service.dart';
import '../constants/app_strings.dart';
import '../models/app_bank.dart';
import '../models/app_user.dart';
import 'state_views.dart';
import 'term.dart';
import 'vault_dropdown.dart';

/// The shell every record form dialog sits in.
///
/// Owns the width, padding, heading, field spacing and the Cancel/Submit
/// row, so the three deposit and account forms stay identical in shape.
class FormDialogShell extends StatelessWidget {
  final String title;
  final String? description;

  /// Form fields, spaced evenly. No need for SizedBox between them.
  final List<Widget> children;

  final GlobalKey<FormState> formKey;
  final VoidCallback onCancel;
  final VoidCallback onSubmit;
  final String submitLabel;
  final double width;

  /// Optional second submit, "Save & add another", for entering several
  /// records in a row without returning to the list each time.
  final VoidCallback? onSubmitAndAddAnother;

  const FormDialogShell({
    super.key,
    required this.title,
    required this.children,
    required this.formKey,
    required this.onCancel,
    required this.onSubmit,
    required this.submitLabel,
    this.description,
    this.width = 580,
    this.onSubmitAndAddAnother,
  });

  /// The dialog shown while the data a form needs is still loading, or when
  /// it could not be loaded.
  static Widget pending({
    required bool hasError,
    required String errorMessage,
  }) {
    return Dialog(
      child: SizedBox(
        width: 420,
        height: 220,
        child: Builder(
          builder: (context) => hasError
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ErrorStateView(title: errorMessage, expand: false),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(CommonStrings.close),
                      ),
                    ],
                  ),
                )
              : const LoadingStateView(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // Ctrl+Enter saves from any field, so a form can be filled without
    // reaching for the mouse.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            onSubmit,
        const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
            onSubmit,
      },
      child: Dialog(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: width,
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 24, 26, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (description != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        description!,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(26, 22, 26, 8),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < children.length; i++) ...[
                          if (i > 0) const SizedBox(height: 16),
                          children[i],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 12, 26, 22),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      FormStrings.saveShortcutHint,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: onCancel,
                      child: const Text(CommonStrings.cancel),
                    ),
                    if (onSubmitAndAddAnother != null) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: onSubmitAndAddAnother,
                        child: const Text(FormStrings.saveAndAddAnother),
                      ),
                    ],
                    const SizedBox(width: 10),
                    FilledButton(onPressed: onSubmit, child: Text(submitLabel)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Places form fields side by side, each taking equal width.
class FormRow extends StatelessWidget {
  final List<Widget> children;

  const FormRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}

/// A date field you can type into, with a calendar button for when picking
/// is easier.
///
/// Typing accepts `15/1/2026`, `15-01-26`, `15012026`, `15 jan 2026` or
/// `today`; see [DateTimeService.parseTyped]. The text is tidied into
/// `dd/MM/yyyy` when the field loses focus.
class DateFormField extends StatefulWidget {
  final String label;
  final DateTime? value;

  /// Called with each date typed or picked, and with null when the field is
  /// cleared. `null` locks the field, for a date the form may not change.
  final ValueChanged<DateTime?>? onChanged;

  /// Shown when empty, e.g. "Optional".
  final String? hintText;

  /// Shown under the field when the date is not acceptable to the form,
  /// such as a maturity before the start.
  final String? errorText;

  /// Whether an empty field fails validation.
  final bool isRequired;

  final DateTime? firstDate;
  final DateTime? lastDate;

  const DateFormField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hintText,
    this.errorText,
    this.isRequired = false,
    this.firstDate,
    this.lastDate,
  });

  @override
  State<DateFormField> createState() => _DateFormFieldState();
}

class _DateFormFieldState extends State<DateFormField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  /// The date this field last reported, so a value that comes back from the
  /// parent unchanged does not overwrite what is being typed.
  DateTime? _reported;

  DateTime get _first => widget.firstDate ?? DateTime(1950);
  DateTime get _last => widget.lastDate ?? DateTime(2100);

  static String _format(DateTime? value) =>
      value == null ? '' : DateTimeService.formatShort(value);

  @override
  void initState() {
    super.initState();

    _reported = widget.value;
    _controller = TextEditingController(text: _format(widget.value));

    _focusNode.addListener(() {
      if (_focusNode.hasFocus) return;

      // Tidy whatever was typed into the standard form on leaving.
      final parsed = DateTimeService.parseTyped(_controller.text);

      if (parsed != null) _controller.text = _format(parsed);
    });
  }

  @override
  void didUpdateWidget(DateFormField oldWidget) {
    super.didUpdateWidget(oldWidget);

    final value = widget.value;
    final unchanged = value == null
        ? _reported == null
        : _reported != null && DateTimeService.isSameDate(value, _reported!);

    // The parent set a date itself, e.g. a maturity worked out from a term.
    if (!unchanged) {
      _reported = value;
      _controller.text = _format(value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _report(DateTime? value) {
    _reported = value;
    widget.onChanged?.call(value);
  }

  void _onTyped(String text) {
    if (text.trim().isEmpty) {
      _report(null);
      return;
    }

    final parsed = DateTimeService.parseTyped(text);

    if (parsed != null && _inRange(parsed)) _report(parsed);
  }

  bool _inRange(DateTime date) =>
      !date.isBefore(DateTimeService.dateOnly(_first)) &&
      !date.isAfter(DateTimeService.dateOnly(_last));

  Future<void> _openCalendar() async {
    final current = DateTimeService.parseTyped(_controller.text);
    final today = DateTimeService.today();

    var initial = current ?? widget.value ?? today;

    if (initial.isBefore(_first)) initial = _first;
    if (initial.isAfter(_last)) initial = _last;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _first,
      lastDate: _last,
      helpText: widget.label,
    );

    if (picked == null || !mounted) return;

    _controller.text = _format(picked);
    _report(picked);
  }

  String? _validate(String? text) {
    final value = text?.trim() ?? '';

    if (value.isEmpty) {
      return widget.isRequired ? FormStrings.dateRequired : null;
    }

    final parsed = DateTimeService.parseTyped(value);

    if (parsed == null) return FormStrings.dateFormat;

    if (!_inRange(parsed)) {
      return FormStrings.dateOutOfRange(
        DateTimeService.formatShort(_first),
        DateTimeService.formatShort(_last),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = widget.onChanged == null;

    return TextFormField(
      controller: _controller,
      focusNode: _focusNode,
      enabled: !isLocked,
      keyboardType: TextInputType.datetime,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z/\-. ,]')),
      ],
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hintText ?? FormStrings.dateHint,
        errorText: widget.errorText,
        suffixIcon: isLocked
            ? null
            : IconButton(
                tooltip: FormStrings.openCalendar,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                onPressed: _openCalendar,
              ),
      ),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: _validate,
      onChanged: _onTyped,
    );
  }
}

/// A Term box for deposits: `1y`, `18m`, `400d`. Typing one works out the
/// maturity date from the start date.
class TermFormField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const TermFormField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: const InputDecoration(
        labelText: FormStrings.term,
        hintText: FormStrings.termHint,
      ),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (value) {
        final text = value?.trim() ?? '';

        return text.isEmpty || Term.parse(text) != null
            ? null
            : FormStrings.termInvalid;
      },
      onChanged: onChanged,
    );
  }
}

/// The bank dropdown shared by the account and deposit forms, with a button
/// to add a bank without leaving the form.
class BankPickerField extends StatelessWidget {
  final List<Bank> banks;
  final int? value;
  final ValueChanged<int?> onChanged;
  final VoidCallback onAddBank;

  const BankPickerField({
    super.key,
    required this.banks,
    required this.value,
    required this.onChanged,
    required this.onAddBank,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: VaultDropdownField<int>(
            initialValue: value,
            decoration: InputDecoration(
              labelText: DepositStrings.bank,
              hintText: banks.isEmpty ? FormStrings.noBanksYet : null,
              prefixIcon: const Icon(Icons.account_balance_outlined, size: 19),
            ),
            items: banks
                .where((bank) => bank.id != null)
                .map(
                  (bank) => VaultDropdownItem(
                    value: bank.id!,
                    label: bank.displayName,
                  ),
                )
                .toList(),
            onChanged: onChanged,
            validator: (selected) =>
                selected == null ? DepositStrings.selectBank : null,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton.filledTonal(
            tooltip: FormStrings.addBank,
            onPressed: onAddBank,
            icon: const Icon(Icons.add_rounded, size: 20),
          ),
        ),
      ],
    );
  }
}

/// The holder picker shared by the account and deposit forms.
class HolderSelector extends StatelessWidget {
  final List<AppUser> users;
  final Set<int> selectedIds;
  final void Function(int userId, bool selected) onChanged;
  final String label;

  /// Adds a family member without leaving the form.
  final VoidCallback? onAddMember;

  const HolderSelector({
    super.key,
    required this.users,
    required this.selectedIds,
    required this.onChanged,
    this.label = MemberStrings.holders,
    this.onAddMember,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: colors.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            if (selectedIds.isNotEmpty)
              Text(
                CommonStrings.countSelected(selectedIds.length),
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
              ),
            if (onAddMember != null) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onAddMember,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                label: const Text(FormStrings.addMember),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (users.isEmpty)
          Text(
            onAddMember == null
                ? MemberStrings.addFirst
                : FormStrings.addFirstMemberHere,
            style: TextStyle(fontSize: 12, color: colors.error),
          )
        else
          Container(
            constraints: const BoxConstraints(maxHeight: 168),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final user in users)
                    CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      value: selectedIds.contains(user.id),
                      onChanged: (selected) =>
                          onChanged(user.id, selected ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        user.name,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A labelled group of mutually exclusive choices, for short option lists.
class ChoiceFormField<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const ChoiceFormField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return VaultDropdownField<T>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: options.entries
          .map(
            (entry) => VaultDropdownItem(value: entry.key, label: entry.value),
          )
          .toList(),
      onChanged: (selected) {
        if (selected != null) onChanged(selected);
      },
    );
  }
}

/// A switch styled as a form field, so it lines up with the inputs above it.
class SwitchFormField extends StatelessWidget {
  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchFormField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.description,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: const TextStyle(fontSize: 13)),
                if (description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    description!,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}
