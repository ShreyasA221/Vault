import 'package:material_ui/material_ui.dart';

import '../../../constants/app_strings.dart';

class UserFormDialog extends StatefulWidget {
  final String? initialName;

  const UserFormDialog({
    super.key,
    this.initialName,
  });

  bool get isEditing => initialName != null;

  @override
  State<UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(context, _nameController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isEditing = widget.isEditing;

    return AlertDialog(
      title: Text(
        isEditing ? MemberStrings.editTitle : MemberStrings.addTitle,
      ),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEditing
                    ? MemberStrings.editDescription
                    : MemberStrings.addDescription,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: MemberStrings.fullName,
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty
                        ? MemberStrings.nameRequired
                        : null,
                onFieldSubmitted: (_) => _save(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(CommonStrings.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(
            isEditing ? CommonStrings.saveChanges : MemberStrings.addSubmit,
          ),
        ),
      ],
    );
  }
}
