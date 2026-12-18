import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/account_balances_provider.dart';
import '../../data/providers/investments_provider.dart';
import '../../shared/feedback.dart';
import '../../shared/form_dialog.dart';
import '../../shared/money.dart';
import 'dashboard_summary.dart';

/// Every out-of-date balance in one form, so a statement session is one
/// sitting rather than one dialog per account.
Future<void> updateStaleBalances(
  BuildContext context,
  WidgetRef ref,
  List<StaleFigure> figures,
) async {
  final entered = await showDialog<Map<StaleFigure, int>>(
    context: context,
    builder: (_) => _StaleBalancesDialog(figures: figures),
  );

  if (entered == null || entered.isEmpty || !context.mounted) return;

  final today = DateTimeService.today();
  final month = DateTimeService.monthKey(today.year, today.month);

  try {
    for (final MapEntry(key: figure, value: amount) in entered.entries) {
      final accountId = figure.accountId;
      final investment = figure.investment;

      if (accountId != null) {
        await ref.read(accountBalancesProvider.notifier).recordBalance(
              savingsAccountId: accountId,
              balance: amount,
              month: month,
              recordedDate: today,
            );
      } else if (investment != null) {
        await ref
            .read(investmentsProvider.notifier)
            .updateValue(investment.id!, amount, today);
      }
    }

    if (!context.mounted) return;

    showAppMessage(context, DashboardStrings.balancesSaved(entered.length));
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, DashboardStrings.balancesFailed(e), isError: true);
  }
}

class _StaleBalancesDialog extends StatefulWidget {
  final List<StaleFigure> figures;

  const _StaleBalancesDialog({required this.figures});

  @override
  State<_StaleBalancesDialog> createState() => _StaleBalancesDialogState();
}

class _StaleBalancesDialogState extends State<_StaleBalancesDialog> {
  final _formKey = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers = [
    for (final _ in widget.figures) TextEditingController(),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }

    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(context, {
      for (var i = 0; i < widget.figures.length; i++)
        if (_controllers[i].text.trim().isNotEmpty)
          widget.figures[i]: Money.parseAmount(_controllers[i].text)!,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return FormDialogShell(
      title: DashboardStrings.updateBalances,
      description: DashboardStrings.updateBalancesHint,
      formKey: _formKey,
      onCancel: () => Navigator.pop(context),
      onSubmit: _save,
      submitLabel: CommonStrings.saveChanges,
      children: [
        for (var i = 0; i < widget.figures.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.figures[i].name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.figures[i].detail,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _lastLine(widget.figures[i]),
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _controllers[i],
                  autofocus: i == 0,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: DashboardStrings.newBalance,
                    hintText: CommonStrings.optional,
                    prefixText: '₹ ',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;

                    return Money.parseAmount(value) == null
                        ? DepositStrings.invalidAmount
                        : null;
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }

  static String _lastLine(StaleFigure figure) {
    final value = figure.lastValue;
    final date = figure.lastDate;

    if (value == null || date == null) return DashboardStrings.neverRecorded;

    return DashboardStrings.lastRecorded(
      Money.formatWhole(value),
      DateTimeService.formatLong(date),
    );
  }
}
