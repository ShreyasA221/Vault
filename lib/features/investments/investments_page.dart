import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/date_time_service.dart';
import '../../app/services/investment_value.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/investments_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../models/investment.dart';
import '../../shared/list_toolbar.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/record_card.dart';
import '../../shared/record_table.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';
import 'investment_editors.dart';

/// PPF, EPF, insurance policies, and gold and silver.
class InvestmentsPage extends ConsumerStatefulWidget {
  const InvestmentsPage({super.key});

  @override
  ConsumerState<InvestmentsPage> createState() => _InvestmentsPageState();
}

class _InvestmentsPageState extends ConsumerState<InvestmentsPage> {
  bool _showClosed = false;
  String _search = '';

  /// Null shows every kind.
  InvestmentKind? _kind;

  @override
  Widget build(BuildContext context) {
    final investmentsAsync = ref.watch(investmentsProvider);
    final usersAsync = ref.watch(usersProvider);
    final rates = ref.watch(metalRatesProvider).value ?? const MetalRates();

    return PageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeaderBar(
            description: InvestmentStrings.formDescription,
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RatesButton(rates: rates),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: () => editInvestment(
                    context,
                    ref,
                    kind: _kind ?? InvestmentKind.ppf,
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text(InvestmentStrings.addButton),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(investmentsAsync, usersAsync, rates)),
        ],
      ),
    );
  }

  Widget _buildBody(
    AsyncValue<List<Investment>> investmentsAsync,
    AsyncValue<List<dynamic>> usersAsync,
    MetalRates rates,
  ) {
    final investments = investmentsAsync.value;
    final users = ref.watch(usersProvider).value;

    if (investments == null || users == null) {
      if (investmentsAsync.hasError || usersAsync.hasError) {
        return ErrorStateView(
          title: InvestmentStrings.loadFailed,
          onRetry: () {
            ref.invalidate(investmentsProvider);
            ref.invalidate(usersProvider);
          },
        );
      }

      return const LoadingStateView();
    }

    if (investments.isEmpty) {
      return EmptyState(
        icon: Icons.savings_outlined,
        title: InvestmentStrings.emptyTitle,
        message: InvestmentStrings.emptyMessage,
        actionLabel: InvestmentStrings.addButton,
        onAction: () => editInvestment(context, ref),
      );
    }

    final userMap = {for (final user in users) user.id: user.name};
    final holders = ref.watch(investmentHoldersMapProvider).value ?? const {};

    String holderNames(Investment i) => (holders[i.id] ?? const <int>[])
        .map((id) => userMap[id])
        .whereType<String>()
        .join(', ');

    int worthOf(Investment i) => InvestmentValue.worth(i, rates);

    final activeCount = investments.where((i) => i.isActive).length;

    final visible = investments
        .where((i) => _showClosed || i.isActive)
        .where((i) => _kind == null || i.kind == _kind)
        .where(
          (i) => matchesSearch(_search, [
            i.name,
            i.institution,
            i.referenceNumber,
            i.kind.label,
            i.metal?.label,
            holderNames(i),
            i.notes,
          ]),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListToolbar<Investment>(
          summary: DepositStrings.summary(
            visible.length,
            activeCount,
            investments.length,
          ),
          onSearchChanged: (value) => setState(() => _search = value),
          filterLabel: DepositStrings.showInactive,
          filterValue: _showClosed,
          onFilterChanged: (value) => setState(() => _showClosed = value),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text(CommonStrings.all),
                selected: _kind == null,
                onSelected: (_) => setState(() => _kind = null),
              ),
              for (final kind in InvestmentKind.values)
                ChoiceChip(
                  label: Text(kind.label),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: _search.isEmpty
                      ? CommonStrings.nothingMatchesFilter
                      : CommonStrings.noMatches(_search),
                  message: DepositStrings.allHidden(
                    activeCount,
                    DepositStrings.showInactive,
                  ),
                )
              : RecordTable<Investment>(
                  rows: visible,
                  rowKey: (i) => i.id!,
                  initialSortColumn: 1,
                  onOpen: (i) => editInvestment(context, ref, investment: i),
                  isMuted: (i) => !i.isActive,
                  isFlagged: (i) =>
                      InvestmentValue.premiumDueWithin(i, 0),
                  columns: [
                    TableColumn(
                      label: ColumnStrings.name,
                      flex: 3,
                      sortValue: (i) => i.name.toLowerCase(),
                      cell: (i) => TwoLineCell(
                        primary: i.name,
                        secondary: [i.institution, i.referenceNumber]
                            .whereType<String>()
                            .join(' · '),
                        bold: true,
                      ),
                    ),
                    TableColumn(
                      label: InvestmentStrings.kind,
                      sortValue: (i) => i.kind.index,
                      cell: (i) => TextCell(
                        i.kind == InvestmentKind.metal
                            ? '${i.metal?.label ?? ''} ${i.purity?.databaseValue ?? ''}'
                            : i.kind.label,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.holders,
                      sortValue: (i) => holderNames(i).toLowerCase(),
                      cell: (i) => TextCell(holderNames(i)),
                    ),
                    TableColumn(
                      label: InvestmentStrings.details,
                      flex: 3,
                      cell: (i) => _DetailCell(investment: i, rates: rates),
                    ),
                    TableColumn(
                      label: InvestmentStrings.value,
                      numeric: true,
                      sortValue: worthOf,
                      cell: (i) => Text(
                        Money.formatWhole(worthOf(i)),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      total: (rows) => Money.formatWhole(
                        rows.fold(0, (sum, i) => sum + worthOf(i)),
                      ),
                    ),
                    TableColumn(
                      label: InvestmentStrings.unlocks,
                      sortValue: (i) => i.maturityDate,
                      cell: (i) => switch (i.kind) {
                        InvestmentKind.epf =>
                          const TextCell(InvestmentStrings.atRetirement),
                        InvestmentKind.metal =>
                          const TextCell(CommonStrings.emptyValue),
                        _ => i.maturityDate == null
                            ? const TextCell(CommonStrings.emptyValue)
                            : MaturityCell(
                                date: i.maturityDate!,
                                isActive: i.isActive,
                              ),
                      },
                    ),
                    TableColumn(
                      label: ColumnStrings.status,
                      flex: 1,
                      sortValue: (i) => i.status.index,
                      cell: (i) => StatusBadge(
                        label: i.status.label,
                        tone: i.isActive
                            ? StatusTone.active
                            : StatusTone.closed,
                      ),
                    ),
                    TableColumn(
                      label: ColumnStrings.notes,
                      flex: 3,
                      sortValue: (i) => i.notes?.toLowerCase(),
                      cell: (i) => NotesCell(i.notes),
                    ),
                  ],
                  details: (i) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DetailFacts(_facts(i, rates)),
                      const SizedBox(height: 12),
                      NotesDetail(i.notes),
                    ],
                  ),
                  actions: (i) => _InvestmentActions(investment: i),
                ),
        ),
      ],
    );
  }

  static Map<String, String> _facts(Investment i, MetalRates rates) {
    String date(DateTime? d) =>
        d == null ? CommonStrings.emptyValue : DateTimeService.formatLong(d);
    String amount(int? p) =>
        p == null ? CommonStrings.emptyValue : Money.format(p);

    return switch (i.kind) {
      InvestmentKind.ppf => {
          InvestmentStrings.openedOn: date(i.startDate),
          DepositStrings.maturityDate: date(i.maturityDate),
          InvestmentStrings.balance: amount(i.currentValue),
          InvestmentStrings.balanceAsOf: date(i.valueAsOf),
        },
      InvestmentKind.epf => {
          InvestmentStrings.joinedOn: date(i.startDate),
          InvestmentStrings.balance: amount(i.currentValue),
          InvestmentStrings.balanceAsOf: date(i.valueAsOf),
        },
      InvestmentKind.insurance => {
          InvestmentStrings.policyStart: date(i.startDate),
          InvestmentStrings.policyMaturity: date(i.maturityDate),
          InvestmentStrings.premium: i.premiumAmount == null
              ? CommonStrings.emptyValue
              : InvestmentStrings.premiumLine(
                  Money.format(i.premiumAmount!),
                  (i.premiumFrequency ?? PremiumFrequency.yearly).label,
                ),
          InvestmentStrings.nextPremium: date(i.nextPremiumDate),
          InvestmentStrings.premiumsPaid: InvestmentStrings.premiumsPaidLine(
            InvestmentValue.premiumsPaidCount(i),
            Money.format(InvestmentValue.premiumsPaid(i)),
          ),
          InvestmentStrings.sumAssured: amount(i.sumAssured),
          InvestmentStrings.maturityAmount: amount(i.maturityAmount),
        },
      InvestmentKind.metal => {
          InvestmentStrings.weight: i.weightGrams == null
              ? CommonStrings.emptyValue
              : InvestmentStrings.grams(i.weightGrams!),
          InvestmentStrings.purity: i.purity?.label ?? CommonStrings.emptyValue,
          InvestmentStrings.purchasedOn: date(i.startDate),
          InvestmentStrings.purchaseAmount: amount(i.purchaseAmount),
          InvestmentStrings.value: switch (InvestmentValue.metalValue(i, rates)) {
            final v? => Money.format(v),
            null => InvestmentStrings.rateNotSet,
          },
        },
    };
  }
}

/// The one line that matters most for each kind.
class _DetailCell extends StatelessWidget {
  final Investment investment;
  final MetalRates rates;

  const _DetailCell({required this.investment, required this.rates});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final i = investment;

    switch (i.kind) {
      case InvestmentKind.ppf:
      case InvestmentKind.epf:
        final asOf = i.valueAsOf;

        return TextCell(
          asOf == null
              ? CommonStrings.emptyValue
              : InvestmentStrings.asOf(DateTimeService.formatLong(asOf)),
          muted: true,
        );

      case InvestmentKind.insurance:
        final next = i.nextPremiumDate;
        final dueSoon = InvestmentValue.premiumDueWithin(i, 30);

        return TwoLineCell(
          primary: i.premiumAmount == null
              ? CommonStrings.emptyValue
              : InvestmentStrings.premiumLine(
                  Money.formatWhole(i.premiumAmount!),
                  (i.premiumFrequency ?? PremiumFrequency.yearly).label,
                ),
          secondary: next == null || !i.isActive
              ? null
              : '${InvestmentStrings.nextPremium} '
                  '${DateTimeService.formatLong(next)}',
          secondaryColor: dueSoon ? colors.error : null,
        );

      case InvestmentKind.metal:
        final value = InvestmentValue.metalValue(i, rates);

        return TwoLineCell(
          primary: InvestmentStrings.metalLine(
            i.weightGrams == null
                ? CommonStrings.emptyValue
                : InvestmentStrings.grams(i.weightGrams!),
            i.purity?.label ?? '',
          ),
          secondary: value == null
              ? '${InvestmentStrings.rateNotSet} · ${InvestmentStrings.atCost}'
              : i.purchaseAmount == null
                  ? null
                  : '${InvestmentStrings.purchaseAmount} '
                      '${Money.formatWhole(i.purchaseAmount!)}',
          secondaryColor: value == null ? colors.error : null,
        );
    }
  }
}

class _RatesButton extends ConsumerWidget {
  final MetalRates rates;

  const _RatesButton({required this.rates});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gold = rates.goldPerGram;
    final silver = rates.silverPerGram;

    final label = gold == null && silver == null
        ? InvestmentStrings.ratesNotSet
        : [
            if (gold != null) '${Metal.gold.label} ${Money.formatWhole(gold)}/g',
            if (silver != null)
              '${Metal.silver.label} ${Money.formatWhole(silver)}/g',
          ].join(' · ');

    final updated = rates.updatedOn;

    return Tooltip(
      message: updated == null
          ? InvestmentStrings.ratesHint
          : InvestmentStrings.ratesUpdated(DateTimeService.formatLong(updated)),
      child: OutlinedButton.icon(
        onPressed: () => editMetalRates(context, ref),
        icon: const Icon(Icons.diamond_outlined, size: 18),
        label: Text(label),
      ),
    );
  }
}

class _InvestmentActions extends ConsumerWidget {
  final Investment investment;

  const _InvestmentActions({required this.investment});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = investment;
    final hasBalance =
        i.kind == InvestmentKind.ppf || i.kind == InvestmentKind.epf;
    final hasPremium = i.kind == InvestmentKind.insurance &&
        i.isActive &&
        i.nextPremiumDate != null;

    return RecordActionsMenu(
      actions: [
        const RecordAction(
          value: 'edit',
          label: CommonStrings.edit,
          icon: Icons.edit_outlined,
        ),
        if (hasBalance && i.isActive)
          const RecordAction(
            value: 'balance',
            label: InvestmentStrings.updateBalance,
            icon: Icons.update_rounded,
          ),
        if (hasPremium)
          const RecordAction(
            value: 'premium',
            label: InvestmentStrings.markPremiumPaid,
            icon: Icons.task_alt_rounded,
          ),
        if (i.isActive)
          const RecordAction(
            value: 'close',
            label: InvestmentStrings.markClosed,
            icon: Icons.do_not_disturb_on_outlined,
          )
        else
          const RecordAction(
            value: 'reopen',
            label: InvestmentStrings.reopen,
            icon: Icons.restart_alt_rounded,
          ),
        const RecordAction(
          value: 'delete',
          label: CommonStrings.delete,
          icon: Icons.delete_outline,
          isDestructive: true,
          separatorBefore: true,
        ),
      ],
      onSelected: (value) {
        switch (value) {
          case 'edit':
            editInvestment(context, ref, investment: i);
          case 'balance':
            updateInvestmentBalance(context, ref, i);
          case 'premium':
            markPremiumPaid(context, ref, i);
          case 'close':
            setInvestmentStatus(context, ref, i, InvestmentStatus.closed);
          case 'reopen':
            setInvestmentStatus(context, ref, i, InvestmentStatus.active);
          case 'delete':
            removeInvestment(context, ref, i);
        }
      },
    );
  }
}
