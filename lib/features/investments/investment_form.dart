import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../app/services/investment_value.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/user_providers.dart';
import '../../models/investment.dart';
import '../../shared/feedback.dart';
import '../../shared/form_dialog.dart';
import '../../shared/form_memory.dart';
import '../../shared/money.dart';
import '../../shared/record_editors.dart';
import '../../shared/term.dart';

class InvestmentFormResult {
  final Investment investment;
  final List<int> holderIds;
  final bool addAnother;

  const InvestmentFormResult({
    required this.investment,
    required this.holderIds,
    this.addAnother = false,
  });
}

/// One form for every kind of investment. The fields change with the kind.
class InvestmentFormDialog extends ConsumerStatefulWidget {
  final Investment? investment;
  final InvestmentKind initialKind;
  final List<int> initialHolderIds;

  const InvestmentFormDialog({
    super.key,
    this.investment,
    this.initialKind = InvestmentKind.ppf,
    this.initialHolderIds = const [],
  });

  @override
  ConsumerState<InvestmentFormDialog> createState() =>
      _InvestmentFormDialogState();
}

class _InvestmentFormDialogState extends ConsumerState<InvestmentFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late InvestmentKind _kind;

  late final TextEditingController _name;
  late final TextEditingController _institution;
  late final TextEditingController _reference;
  late final TextEditingController _value;
  late final TextEditingController _premium;
  late final TextEditingController _term;
  late final TextEditingController _sumAssured;
  late final TextEditingController _maturityAmount;
  late final TextEditingController _weight;
  late final TextEditingController _purchaseAmount;
  late final TextEditingController _notes;

  DateTime? _startDate;
  DateTime? _maturityDate;
  DateTime? _valueAsOf;
  DateTime? _nextPremiumDate;

  PremiumFrequency _frequency = PremiumFrequency.yearly;
  Metal _metal = Metal.gold;
  Purity _purity = Purity.k22;

  /// Until the user picks these themselves, they follow the other fields:
  /// PPF maturity from the opening date, the frequency from the insurer, the
  /// next premium from the start date.
  late bool _maturityEdited;
  late bool _frequencyEdited;
  late bool _nextPremiumEdited;

  final Set<int> _selectedHolderIds = {};
  bool _defaultsApplied = false;

  String? _dateError;

  bool get _isEditing => widget.investment != null;

  @override
  void initState() {
    super.initState();

    final i = widget.investment;

    _kind = i?.kind ?? widget.initialKind;

    String amount(int? paise) => paise == null ? '' : Money.toRupeeInput(paise);

    _name = TextEditingController(text: i?.name ?? '');
    _institution = TextEditingController(text: i?.institution ?? '');
    _reference = TextEditingController(text: i?.referenceNumber ?? '');
    _value = TextEditingController(text: amount(i?.currentValue));
    _premium = TextEditingController(text: amount(i?.premiumAmount));
    _term = TextEditingController(
      text: i?.startDate != null && i?.maturityDate != null
          ? Term.describe(i!.startDate!, i.maturityDate!)
          : '',
    );
    _sumAssured = TextEditingController(text: amount(i?.sumAssured));
    _maturityAmount = TextEditingController(text: amount(i?.maturityAmount));
    _weight = TextEditingController(
      text: i?.weightGrams == null ? '' : '${i!.weightGrams}',
    );
    _purchaseAmount = TextEditingController(text: amount(i?.purchaseAmount));
    _notes = TextEditingController(text: i?.notes ?? '');

    _startDate = i?.startDate;
    _maturityDate = i?.maturityDate;
    _valueAsOf = i?.valueAsOf ?? DateTimeService.today();
    _nextPremiumDate = i?.nextPremiumDate;
    _frequency = i?.premiumFrequency ?? PremiumFrequency.yearly;
    _metal = i?.metal ?? Metal.gold;
    _purity = i?.purity ?? Purity.k22;

    _maturityEdited = i != null;
    _frequencyEdited = i != null;
    _nextPremiumEdited = i != null;

    _selectedHolderIds.addAll(widget.initialHolderIds);
    _defaultsApplied = i != null;
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _institution,
      _reference,
      _value,
      _premium,
      _term,
      _sumAssured,
      _maturityAmount,
      _weight,
      _purchaseAmount,
      _notes,
    ]) {
      c.dispose();
    }

    super.dispose();
  }

  // ---------------------------------------------------------
  // FIELD LINKS
  // ---------------------------------------------------------

  void _onStartChanged(DateTime? value) {
    setState(() {
      _dateError = null;
      _startDate = value;

      if (value == null) return;

      if (_kind == InvestmentKind.ppf && !_maturityEdited) {
        _maturityDate = InvestmentValue.ppfMaturity(value);
      }

      if (_kind == InvestmentKind.insurance) {
        final term = Term.parse(_term.text);

        if (term != null && !_maturityEdited) {
          _maturityDate = term.maturityFrom(value);
        }

        _suggestNextPremium();
      }
    });
  }

  void _onTermChanged(String text) {
    final term = Term.parse(text);
    final start = _startDate;

    if (term == null || start == null) return;

    setState(() {
      _dateError = null;
      _maturityEdited = false;
      _maturityDate = term.maturityFrom(start);
    });
  }

  void _onMaturityChanged(DateTime? value) {
    setState(() {
      _dateError = null;
      _maturityDate = value;
      _maturityEdited = true;

      final start = _startDate;

      if (_kind == InvestmentKind.insurance &&
          value != null &&
          start != null &&
          value.isAfter(start)) {
        _term.text = Term.describe(start, value);
      }
    });
  }

  /// LIC is usually paid half-yearly and PLI yearly in this family; the
  /// user can still pick something else.
  void _onInsurerChanged(String text) {
    if (_frequencyEdited) return;

    final upper = text.trim().toUpperCase();
    final suggested = upper.startsWith('LIC')
        ? PremiumFrequency.halfYearly
        : upper.contains('PLI')
            ? PremiumFrequency.yearly
            : null;

    if (suggested != null && suggested != _frequency) {
      setState(() {
        _frequency = suggested;
        _suggestNextPremium();
      });
    }
  }

  /// The first premium date from the start that is today or later.
  void _suggestNextPremium() {
    if (_nextPremiumEdited) return;

    final start = _startDate;

    if (start == null) return;

    final draft = Investment(
      kind: InvestmentKind.insurance,
      name: '',
      startDate: start,
      premiumFrequency: _frequency,
      createdAt: '',
      updatedAt: '',
    );

    final today = DateTimeService.today();
    var date = DateTimeService.dateOnly(start);
    var guard = 0;

    while (date.isBefore(today) && guard++ < 1000) {
      date = InvestmentValue.advancePremium(draft, date);
    }

    _nextPremiumDate = date;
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

  Future<void> _addMember() async {
    final id = await addFamilyMember(context, ref);

    if (id != null && mounted) _toggleHolder(id, true);
  }

  // ---------------------------------------------------------
  // VALIDATION
  // ---------------------------------------------------------

  String? _requiredAmount(String? value) =>
      Money.parseToPaise(value ?? '') == null
          ? DepositStrings.invalidAmount
          : null;

  String? _optionalAmount(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    return Money.parseAmount(value) == null
        ? DepositStrings.invalidAmount
        : null;
  }

  static double? _parseWeight(String text) {
    final cleaned = text.trim().toLowerCase().replaceAll(
          RegExp(r'\s*(g|gm|gms|gram|grams)$'),
          '',
        );
    final value = double.tryParse(cleaned);

    return value != null && value > 0 ? value : null;
  }

  int? _amountOrNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : Money.parseAmount(c.text);

  String? _textOrNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  // ---------------------------------------------------------
  // SAVE
  // ---------------------------------------------------------

  String _defaultName() {
    final institution = _institution.text.trim();

    return switch (_kind) {
      InvestmentKind.ppf =>
        InvestmentStrings.defaultName(InvestmentKind.ppf.label, institution),
      InvestmentKind.epf =>
        InvestmentStrings.defaultName(InvestmentKind.epf.label, institution),
      InvestmentKind.insurance => InvestmentStrings.defaultName(
          institution.isEmpty ? InvestmentKind.insurance.label : institution,
          _reference.text.trim(),
        ),
      InvestmentKind.metal => InvestmentStrings.defaultName(
          '${_metal.label} ${_purity.databaseValue}',
          InvestmentStrings.grams(_parseWeight(_weight.text) ?? 0),
        ),
    };
  }

  void _save({bool addAnother = false}) {
    if (!_formKey.currentState!.validate()) return;

    final start = _startDate;
    final maturity = _maturityDate;

    if (_kind == InvestmentKind.ppf ||
        _kind == InvestmentKind.insurance ||
        _kind == InvestmentKind.metal) {
      if (start == null) {
        setState(() => _dateError = FormStrings.dateRequired);
        return;
      }
    }

    if (start != null && maturity != null && maturity.isBefore(start)) {
      setState(() => _dateError = DepositStrings.maturityBeforeStart);
      return;
    }

    if (_selectedHolderIds.isEmpty) {
      showAppMessage(context, DepositStrings.selectHolder);
      return;
    }

    final now = DateTimeService.timestamp();
    final existing = widget.investment;
    final isBalance =
        _kind == InvestmentKind.ppf || _kind == InvestmentKind.epf;
    final isInsurance = _kind == InvestmentKind.insurance;
    final isMetal = _kind == InvestmentKind.metal;

    final investment = Investment(
      id: existing?.id,
      kind: _kind,
      name: _textOrNull(_name) ?? _defaultName(),
      institution: _textOrNull(_institution),
      referenceNumber: _textOrNull(_reference),
      startDate: start,
      maturityDate: isMetal || _kind == InvestmentKind.epf ? null : maturity,
      currentValue: isBalance ? _amountOrNull(_value) : null,
      valueAsOf: isBalance && _value.text.trim().isNotEmpty ? _valueAsOf : null,
      premiumAmount: isInsurance ? _amountOrNull(_premium) : null,
      premiumFrequency: isInsurance ? _frequency : null,
      nextPremiumDate: isInsurance ? _nextPremiumDate : null,
      sumAssured: isInsurance ? _amountOrNull(_sumAssured) : null,
      maturityAmount: isInsurance ? _amountOrNull(_maturityAmount) : null,
      metal: isMetal ? _metal : null,
      purity: isMetal ? _purity : null,
      weightGrams: isMetal ? _parseWeight(_weight.text) : null,
      purchaseAmount: isMetal ? _amountOrNull(_purchaseAmount) : null,
      status: existing?.status ?? InvestmentStatus.active,
      notes: _textOrNull(_notes),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.pop(
      context,
      InvestmentFormResult(
        investment: investment,
        holderIds: _selectedHolderIds.toList(),
        addAnother: addAnother,
      ),
    );
  }

  // ---------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersProvider);
    final users = usersAsync.value;

    if (users == null) {
      return FormDialogShell.pending(
        hasError: usersAsync.hasError,
        errorMessage: FormStrings.loadFormDataFailed,
      );
    }

    if (!_defaultsApplied) {
      _defaultsApplied = true;

      if (_selectedHolderIds.isEmpty) {
        _selectedHolderIds.addAll(
          FormMemory.defaultHolders(users.map((user) => user.id)),
        );
      }
    }

    return FormDialogShell(
      title: _isEditing ? InvestmentStrings.editTitle : InvestmentStrings.addTitle,
      description: InvestmentStrings.formDescription,
      formKey: _formKey,
      onCancel: () => Navigator.pop(context),
      onSubmit: _save,
      onSubmitAndAddAnother: _isEditing ? null : () => _save(addAnother: true),
      submitLabel:
          _isEditing ? CommonStrings.saveChanges : InvestmentStrings.addSubmit,
      children: [
        if (!_isEditing)
          SegmentedButton<InvestmentKind>(
            segments: [
              for (final kind in InvestmentKind.values)
                ButtonSegment(value: kind, label: Text(kind.label)),
            ],
            selected: {_kind},
            showSelectedIcon: false,
            onSelectionChanged: (selection) => setState(() {
              _kind = selection.first;
              _dateError = null;

              if (_kind == InvestmentKind.ppf &&
                  !_maturityEdited &&
                  _startDate != null) {
                _maturityDate = InvestmentValue.ppfMaturity(_startDate!);
              }
            }),
          ),
        ...switch (_kind) {
          InvestmentKind.ppf => _ppfFields(),
          InvestmentKind.epf => _epfFields(),
          InvestmentKind.insurance => _insuranceFields(),
          InvestmentKind.metal => _metalFields(),
        },
        HolderSelector(
          label: InvestmentStrings.holders,
          users: users,
          selectedIds: _selectedHolderIds,
          onChanged: _toggleHolder,
          onAddMember: _addMember,
        ),
        TextFormField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: InvestmentStrings.name,
            hintText: FormStrings.nameOptionalHint,
            prefixIcon: Icon(Icons.badge_outlined, size: 19),
          ),
        ),
        TextFormField(
          controller: _notes,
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

  Widget _amountField(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool autofocus = false,
    String? hint,
  }) {
    return TextFormField(
      controller: controller,
      autofocus: autofocus && !_isEditing,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint ?? (required ? FormStrings.amountHint : CommonStrings.optional),
        prefixText: '₹ ',
      ),
      validator: required ? _requiredAmount : _optionalAmount,
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    String? hint,
    IconData? icon,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint ?? CommonStrings.optional,
        prefixIcon: icon == null ? null : Icon(icon, size: 19),
      ),
      onChanged: onChanged,
    );
  }

  List<Widget> _ppfFields() => [
        FormRow(
          children: [
            _amountField(
              _value,
              InvestmentStrings.balance,
              required: true,
              autofocus: true,
            ),
            DateFormField(
              label: InvestmentStrings.balanceAsOf,
              value: _valueAsOf,
              onChanged: (v) => setState(() => _valueAsOf = v),
            ),
          ],
        ),
        FormRow(
          children: [
            DateFormField(
              label: InvestmentStrings.openedOn,
              value: _startDate,
              isRequired: true,
              onChanged: _onStartChanged,
              errorText: _dateError == null ? null : ' ',
            ),
            DateFormField(
              label: DepositStrings.maturityDate,
              value: _maturityDate,
              onChanged: _onMaturityChanged,
              errorText: _dateError,
            ),
          ],
        ),
        if (!_maturityEdited)
          Text(
            InvestmentStrings.ppfMaturityCalculated,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        FormRow(
          children: [
            _textField(
              _institution,
              InvestmentStrings.ppfInstitution,
              icon: Icons.account_balance_outlined,
            ),
            _textField(
              _reference,
              InvestmentStrings.ppfNumber,
              icon: Icons.numbers_rounded,
            ),
          ],
        ),
      ];

  List<Widget> _epfFields() => [
        FormRow(
          children: [
            _amountField(
              _value,
              InvestmentStrings.balance,
              required: true,
              autofocus: true,
            ),
            DateFormField(
              label: InvestmentStrings.balanceAsOf,
              value: _valueAsOf,
              onChanged: (v) => setState(() => _valueAsOf = v),
            ),
          ],
        ),
        FormRow(
          children: [
            _textField(
              _institution,
              InvestmentStrings.employer,
              icon: Icons.business_outlined,
            ),
            _textField(
              _reference,
              InvestmentStrings.uan,
              icon: Icons.numbers_rounded,
            ),
          ],
        ),
        DateFormField(
          label: InvestmentStrings.joinedOn,
          value: _startDate,
          onChanged: _onStartChanged,
          errorText: _dateError,
        ),
      ];

  List<Widget> _insuranceFields() => [
        FormRow(
          children: [
            Autocomplete<String>(
              initialValue: TextEditingValue(text: _institution.text),
              optionsBuilder: (value) {
                final query = value.text.trim().toLowerCase();

                return InvestmentStrings.insurers.where(
                  (name) => query.isEmpty || name.toLowerCase().contains(query),
                );
              },
              onSelected: (value) {
                _institution.text = value;
                _onInsurerChanged(value);
              },
              fieldViewBuilder: (context, controller, focusNode, onSubmit) {
                return TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: !_isEditing,
                  decoration: const InputDecoration(
                    labelText: InvestmentStrings.insurer,
                    hintText: InvestmentStrings.insurerHint,
                    prefixIcon: Icon(Icons.shield_outlined, size: 19),
                  ),
                  onChanged: (text) {
                    _institution.text = text;
                    _onInsurerChanged(text);
                  },
                  onFieldSubmitted: (_) => onSubmit(),
                );
              },
            ),
            _textField(
              _reference,
              InvestmentStrings.policyNumber,
              icon: Icons.numbers_rounded,
            ),
          ],
        ),
        FormRow(
          children: [
            _amountField(_premium, InvestmentStrings.premium, required: true),
            ChoiceFormField<PremiumFrequency>(
              key: ValueKey(_frequency),
              label: InvestmentStrings.frequency,
              value: _frequency,
              options: PremiumFrequency.options,
              onChanged: (value) => setState(() {
                _frequency = value;
                _frequencyEdited = true;
                _suggestNextPremium();
              }),
            ),
          ],
        ),
        FormRow(
          children: [
            DateFormField(
              label: InvestmentStrings.policyStart,
              value: _startDate,
              isRequired: true,
              onChanged: _onStartChanged,
              errorText: _dateError == null ? null : ' ',
            ),
            TermFormField(controller: _term, onChanged: _onTermChanged),
            DateFormField(
              label: InvestmentStrings.policyMaturity,
              value: _maturityDate,
              onChanged: _onMaturityChanged,
              errorText: _dateError,
            ),
          ],
        ),
        DateFormField(
          label: InvestmentStrings.nextPremium,
          value: _nextPremiumDate,
          onChanged: (v) => setState(() {
            _nextPremiumDate = v;
            _nextPremiumEdited = true;
          }),
        ),
        FormRow(
          children: [
            _amountField(_sumAssured, InvestmentStrings.sumAssured),
            _amountField(_maturityAmount, InvestmentStrings.maturityAmount),
          ],
        ),
      ];

  List<Widget> _metalFields() => [
        FormRow(
          children: [
            ChoiceFormField<Metal>(
              label: InvestmentStrings.metal,
              value: _metal,
              options: {for (final m in Metal.values) m: m.label},
              onChanged: (value) => setState(() {
                _metal = value;

                if (_purity.metal != value) {
                  _purity = value == Metal.gold ? Purity.k22 : Purity.s999;
                }
              }),
            ),
            ChoiceFormField<Purity>(
              key: ValueKey(_metal),
              label: InvestmentStrings.purity,
              value: _purity,
              options: _metal.purityOptions,
              onChanged: (value) => setState(() => _purity = value),
            ),
            TextFormField(
              controller: _weight,
              autofocus: !_isEditing,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: InvestmentStrings.weight,
                suffixText: InvestmentStrings.weightHint,
              ),
              validator: (value) => _parseWeight(value ?? '') == null
                  ? InvestmentStrings.invalidWeight
                  : null,
            ),
          ],
        ),
        FormRow(
          children: [
            DateFormField(
              label: InvestmentStrings.purchasedOn,
              value: _startDate,
              isRequired: true,
              onChanged: _onStartChanged,
              errorText: _dateError,
            ),
            _amountField(_purchaseAmount, InvestmentStrings.purchaseAmount),
          ],
        ),
        _textField(
          _institution,
          InvestmentStrings.jeweller,
          icon: Icons.storefront_outlined,
        ),
      ];
}
