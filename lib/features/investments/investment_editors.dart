/// Opening investment dialogs, saving what comes back and reporting how it
/// went. Used by the Investments page and the dashboard.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/investments_provider.dart';
import '../../models/investment.dart';
import '../../shared/feedback.dart';
import '../../shared/form_dialog.dart';
import '../../shared/form_memory.dart';
import '../../shared/money.dart';
import 'investment_form.dart';

Future<void> editInvestment(
  BuildContext context,
  WidgetRef ref, {
  Investment? investment,
  InvestmentKind kind = InvestmentKind.ppf,
}) async {
  var holderIds = <int>[];

  if (investment != null) {
    holderIds = await ref
        .read(investmentsProvider.notifier)
        .getHolderIds(investment.id!);

    if (!context.mounted) return;
  }

  while (true) {
    final result = await showDialog<InvestmentFormResult>(
      context: context,
      builder: (_) => InvestmentFormDialog(
        investment: investment,
        initialKind: kind,
        initialHolderIds: holderIds,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(investmentsProvider.notifier);
      final isNew = result.investment.id == null;

      if (isNew) {
        await notifier.add(result.investment, result.holderIds);
      } else {
        await notifier.save(result.investment, result.holderIds);
      }

      FormMemory.lastHolderIds = List.unmodifiable(result.holderIds);

      if (!context.mounted) return;

      showAppMessage(
        context,
        isNew ? InvestmentStrings.added : InvestmentStrings.updated,
      );
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(context, InvestmentStrings.saveFailed(e), isError: true);
      return;
    }

    if (!result.addAnother) return;

    // The next one is most likely the same kind.
    kind = result.investment.kind;
    investment = null;
    holderIds = <int>[];
  }
}

Future<void> setInvestmentStatus(
  BuildContext context,
  WidgetRef ref,
  Investment investment,
  InvestmentStatus status,
) async {
  try {
    await ref
        .read(investmentsProvider.notifier)
        .updateStatus(investment.id!, status);

    if (!context.mounted) return;

    showAppMessage(
      context,
      status == InvestmentStatus.closed
          ? InvestmentStrings.closed
          : InvestmentStrings.reopened,
    );
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.updateFailed(e), isError: true);
  }
}

Future<void> removeInvestment(
  BuildContext context,
  WidgetRef ref,
  Investment investment,
) async {
  final confirmed = await confirm(
    context,
    title: InvestmentStrings.deleteTitle,
    message: InvestmentStrings.deleteMessage(investment.name),
    confirmLabel: CommonStrings.delete,
    isDestructive: true,
  );

  if (!confirmed || !context.mounted) return;

  try {
    await ref.read(investmentsProvider.notifier).delete(investment.id!);

    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.deleted);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.deleteFailed(e), isError: true);
  }
}

/// Records a new PPF or EPF balance.
Future<void> updateInvestmentBalance(
  BuildContext context,
  WidgetRef ref,
  Investment investment,
) async {
  final result = await showDialog<(int, DateTime)>(
    context: context,
    builder: (_) => _BalanceDialog(investment: investment),
  );

  if (result == null || !context.mounted) return;

  try {
    await ref
        .read(investmentsProvider.notifier)
        .updateValue(investment.id!, result.$1, result.$2);

    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.balanceUpdated);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.updateFailed(e), isError: true);
  }
}

Future<void> markPremiumPaid(
  BuildContext context,
  WidgetRef ref,
  Investment policy,
) async {
  try {
    await ref.read(investmentsProvider.notifier).markPremiumPaid(policy.id!);

    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.premiumPaid);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.updateFailed(e), isError: true);
  }
}

Future<void> editMetalRates(BuildContext context, WidgetRef ref) async {
  final current =
      ref.read(metalRatesProvider).value ?? const MetalRates();

  final result = await showDialog<MetalRates>(
    context: context,
    builder: (_) => _MetalRatesDialog(current: current),
  );

  if (result == null || !context.mounted) return;

  try {
    await ref.read(metalRatesProvider.notifier).save(
          goldPerGram: result.goldPerGram,
          silverPerGram: result.silverPerGram,
        );

    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.ratesSaved);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, InvestmentStrings.updateFailed(e), isError: true);
  }
}

class _BalanceDialog extends StatefulWidget {
  final Investment investment;

  const _BalanceDialog({required this.investment});

  @override
  State<_BalanceDialog> createState() => _BalanceDialogState();
}

class _BalanceDialogState extends State<_BalanceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  DateTime? _asOf = DateTimeService.today();

  @override
  void initState() {
    super.initState();

    final value = widget.investment.currentValue;

    _amount = TextEditingController(
      text: value == null ? '' : Money.toRupeeInput(value),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(context, (
      Money.parseAmount(_amount.text)!,
      _asOf ?? DateTimeService.today(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return FormDialogShell(
      title: InvestmentStrings.updateBalance,
      description: widget.investment.name,
      formKey: _formKey,
      onCancel: () => Navigator.pop(context),
      onSubmit: _save,
      submitLabel: CommonStrings.saveChanges,
      children: [
        FormRow(
          children: [
            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: InvestmentStrings.balance,
                hintText: FormStrings.amountHint,
                prefixText: '₹ ',
              ),
              validator: (value) => Money.parseAmount(value ?? '') == null
                  ? DepositStrings.invalidAmount
                  : null,
            ),
            DateFormField(
              label: InvestmentStrings.balanceAsOf,
              value: _asOf,
              isRequired: true,
              lastDate: DateTimeService.today(),
              onChanged: (v) => setState(() => _asOf = v),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetalRatesDialog extends StatefulWidget {
  final MetalRates current;

  const _MetalRatesDialog({required this.current});

  @override
  State<_MetalRatesDialog> createState() => _MetalRatesDialogState();
}

class _MetalRatesDialogState extends State<_MetalRatesDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _gold;
  late final TextEditingController _silver;

  @override
  void initState() {
    super.initState();

    String text(int? paise) => paise == null ? '' : Money.toRupeeInput(paise);

    _gold = TextEditingController(text: text(widget.current.goldPerGram));
    _silver = TextEditingController(text: text(widget.current.silverPerGram));
  }

  @override
  void dispose() {
    _gold.dispose();
    _silver.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    return Money.parseToPaise(value) == null
        ? DepositStrings.invalidAmount
        : null;
  }

  int? _parse(TextEditingController c) =>
      c.text.trim().isEmpty ? null : Money.parseToPaise(c.text);

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(
      context,
      MetalRates(goldPerGram: _parse(_gold), silverPerGram: _parse(_silver)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormDialogShell(
      title: InvestmentStrings.rates,
      description: InvestmentStrings.ratesHint,
      formKey: _formKey,
      onCancel: () => Navigator.pop(context),
      onSubmit: _save,
      submitLabel: InvestmentStrings.saveRates,
      children: [
        FormRow(
          children: [
            TextFormField(
              controller: _gold,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: InvestmentStrings.goldRate,
                prefixText: '₹ ',
              ),
              validator: _validate,
            ),
            TextFormField(
              controller: _silver,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: InvestmentStrings.silverRate,
                prefixText: '₹ ',
              ),
              validator: _validate,
            ),
          ],
        ),
      ],
    );
  }
}
