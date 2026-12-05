import 'package:material_ui/material_ui.dart';

import '../app/services/date_time_service.dart';
import '../constants/app_strings.dart';
import '../models/app_user.dart';
import 'state_views.dart';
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

    return Dialog(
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
                  TextButton(
                    onPressed: onCancel,
                    child: const Text(CommonStrings.cancel),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: onSubmit,
                    child: Text(submitLabel),
                  ),
                ],
              ),
            ),
          ],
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

/// A read-only field that opens a date picker when tapped.
class DateFormField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final String placeholder;

  /// `null` locks the field, for a date the form is not allowed to change.
  final VoidCallback? onTap;

  /// Shown under the field when the chosen date is not acceptable.
  final String? errorText;

  const DateFormField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.placeholder = FormStrings.selectDate,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final isLocked = onTap == null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          enabled: !isLocked,
          prefixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(
          value == null
              ? placeholder
              : DateTimeService.formatShort(value!),
          style: TextStyle(
            fontSize: 13,
            color: value == null || isLocked
                ? colors.onSurfaceVariant
                : colors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// The holder picker shared by the account and deposit forms.
class HolderSelector extends StatelessWidget {
  final List<AppUser> users;
  final Set<int> selectedIds;
  final void Function(int userId, bool selected) onChanged;
  final String label;

  const HolderSelector({
    super.key,
    required this.users,
    required this.selectedIds,
    required this.onChanged,
    this.label = MemberStrings.holders,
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
                style: TextStyle(
                  fontSize: 11,
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (users.isEmpty)
          Text(
            MemberStrings.addFirst,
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
