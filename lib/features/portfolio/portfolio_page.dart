import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_strings.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../models/app_bank.dart';
import '../../shared/app_card.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/proportion_bar.dart';
import '../../shared/state_views.dart';
import '../dashboard/breakdown_panel.dart';
import '../dashboard/dashboard_summary.dart';
import '../home/navigation_provider.dart';
import 'holdings_section.dart';
import 'interest_panel.dart';
import 'portfolio_data.dart';

/// Who holds what, and where it is held.
///
/// Two tabs over the same records: People answers "what is Ramesh exposed
/// to", Banks answers "how much sits at HDFC". Picking a row opens its
/// holdings, where every record can be edited in place.
class PortfolioPage extends ConsumerStatefulWidget {
  const PortfolioPage({super.key});

  @override
  ConsumerState<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends ConsumerState<PortfolioPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  /// The row being drilled into, per tab. Null shows the list.
  int? _openPersonId;
  int? _openBankId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Honours a request from another page to open on a particular row.
  void _applyFocus(PortfolioFocus focus) {
    switch (focus.side) {
      case PortfolioSide.people:
        _tabController.index = 0;
        _openPersonId = focus.id;
      case PortfolioSide.banks:
        _tabController.index = 1;
        _openBankId = focus.id;
    }

    ref.read(portfolioFocusProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // A focus set while this page was off screen is applied on the way in.
    final focus = ref.watch(portfolioFocusProvider);

    if (focus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _applyFocus(focus));
      });
    }

    return PageBody(
      padding: const EdgeInsets.fromLTRB(32, 18, 32, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: colors.primary,
            unselectedLabelColor: colors.onSurfaceVariant,
            indicatorColor: colors.primary,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: colors.outlineVariant,
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            tabs: const [
              Tab(
                height: 44,
                icon: Icon(Icons.people_outline_rounded, size: 18),
                iconMargin: EdgeInsets.only(bottom: 2),
                text: PortfolioStrings.peopleTab,
              ),
              Tab(
                height: 44,
                icon: Icon(Icons.account_balance_outlined, size: 18),
                iconMargin: EdgeInsets.only(bottom: 2),
                text: PortfolioStrings.banksTab,
              ),
            ],
          ),
          const SizedBox(height: 22),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _openPersonId == null
                    ? _EntryList(
                        side: PortfolioSide.people,
                        onOpen: (id) => setState(() => _openPersonId = id),
                      )
                    : _PersonDetail(
                        userId: _openPersonId!,
                        onBack: () => setState(() => _openPersonId = null),
                      ),
                _openBankId == null
                    ? _EntryList(
                        side: PortfolioSide.banks,
                        onOpen: (id) => setState(() => _openBankId = id),
                      )
                    : _BankDetail(
                        bankId: _openBankId!,
                        onBack: () => setState(() => _openBankId = null),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The ranked list of people or banks.
class _EntryList extends ConsumerWidget {
  final PortfolioSide side;
  final ValueChanged<int> onOpen;

  const _EntryList({required this.side, required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = side == PortfolioSide.people
        ? ref.watch(peopleEntriesProvider)
        : ref.watch(bankEntriesProvider);

    return AsyncListView<List<PortfolioEntry>>(
      value: entriesAsync,
      errorTitle: PortfolioStrings.loadFailed,
      onRetry: () => ref.invalidate(
        side == PortfolioSide.people
            ? peopleEntriesProvider
            : bankEntriesProvider,
      ),
      builder: (entries) {
        if (entries.isEmpty) {
          return EmptyState(
            icon: side == PortfolioSide.people
                ? Icons.people_outline_rounded
                : Icons.account_balance_outlined,
            title: side == PortfolioSide.people
                ? PortfolioStrings.noPeople
                : PortfolioStrings.noBanks,
            message: side == PortfolioSide.people
                ? PortfolioStrings.noPeopleHint
                : PortfolioStrings.noBanksHint,
          );
        }

        final largest = entries
            .map((entry) => entry.total)
            .fold(0, (a, b) => a > b ? a : b);

        return ListView.separated(
          padding: EdgeInsets.zero,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) => _EntryTile(
            entry: entries[index],
            scaleTo: largest,
            onTap: () => onOpen(entries[index].id),
          ),
        );
      },
    );
  }
}

class _EntryTile extends StatelessWidget {
  final PortfolioEntry entry;
  final int scaleTo;
  final VoidCallback onTap;

  const _EntryTile({
    required this.entry,
    required this.scaleTo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final segments = BreakdownPalette.segmentsFor(
      BreakdownRow(
        label: entry.label,
        savings: entry.savings,
        fixedDeposits: entry.fixedDeposits,
        recurringDeposits: entry.recurringDeposits,
        investments: entry.investments,
        metals: entry.metals,
      ),
      colors,
      savingsLabel: BreakdownStrings.savings,
      fixedLabel: BreakdownStrings.fixedDeposits,
      recurringLabel: BreakdownStrings.recurringDeposits,
    );

    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            entry.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (entry.sublabel != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              entry.sublabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      PortfolioStrings.recordCount(entry.recordCount),
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ProportionBar(
                      segments: segments,
                      scaleTo: scaleTo,
                      height: 7,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Text(
                Money.format(entry.total),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One person's holdings, plus what they earned this financial year.
class _PersonDetail extends ConsumerWidget {
  final int userId;
  final VoidCallback onBack;

  const _PersonDetail({required this.userId, required this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _DetailScaffold(
      entriesProvider: peopleEntriesProvider,
      id: userId,
      onBack: onBack,
      holdingsAsync: ref.watch(personHoldingsProvider(userId)),
      trailing: InterestPanel(userId: userId),
    );
  }
}

/// Everything held at one bank.
class _BankDetail extends ConsumerWidget {
  final int bankId;
  final VoidCallback onBack;

  const _BankDetail({required this.bankId, required this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _DetailScaffold(
      entriesProvider: bankEntriesProvider,
      id: bankId,
      onBack: onBack,
      holdingsAsync: ref.watch(bankHoldingsProvider(bankId)),
    );
  }
}

/// The shared drill-down: a header, the three holdings lists, and whatever
/// the side adds underneath.
class _DetailScaffold extends ConsumerWidget {
  final FutureProvider<List<PortfolioEntry>> entriesProvider;
  final int id;
  final VoidCallback onBack;
  final AsyncValue<PortfolioHoldings> holdingsAsync;
  final Widget? trailing;

  const _DetailScaffold({
    required this.entriesProvider,
    required this.id,
    required this.onBack,
    required this.holdingsAsync,
    this.trailing,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(entriesProvider).value ?? const [];

    final entry = entries.where((row) => row.id == id).firstOrNull;

    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final bankById = {
      for (final bank in banks)
        if (bank.id != null) bank.id!: bank,
    };

    final rdPaid =
        ref.watch(recurringDepositPaidTotalsProvider).value ?? const {};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailHeader(entry: entry, onBack: onBack),
        const SizedBox(height: 16),
        Expanded(
          child: holdingsAsync.when(
            loading: () => const LoadingStateView(),
            error: (error, _) => ErrorStateView(
              title: PortfolioStrings.loadFailed,
              detail: '$error',
            ),
            data: (holdings) {
              if (holdings.isEmpty) {
                return const EmptyState(
                  icon: Icons.inbox_outlined,
                  title: PortfolioStrings.holdsNothing,
                  message: PortfolioStrings.holdsNothingHint,
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HoldingsSection(
                      title: PortfolioStrings.savingsSection,
                      count: holdings.accounts.length,
                      total: entry?.savings ?? 0,
                      rows: [
                        for (final account in holdings.accounts)
                          AccountHoldingRow(
                            key: ValueKey('a${account.id}'),
                            account: account,
                            bank: bankById[account.bankId],
                          ),
                      ],
                    ),
                    if (holdings.accounts.isNotEmpty)
                      const SizedBox(height: 12),
                    HoldingsSection(
                      title: PortfolioStrings.fixedSection,
                      count: holdings.fixedDeposits.length,
                      total: entry?.fixedDeposits ?? 0,
                      rows: [
                        for (final deposit in holdings.fixedDeposits)
                          FixedDepositHoldingRow(
                            key: ValueKey('f${deposit.id}'),
                            deposit: deposit,
                            bank: bankById[deposit.bankId],
                          ),
                      ],
                    ),
                    if (holdings.fixedDeposits.isNotEmpty)
                      const SizedBox(height: 12),
                    HoldingsSection(
                      title: PortfolioStrings.recurringSection,
                      count: holdings.recurringDeposits.length,
                      total: entry?.recurringDeposits ?? 0,
                      rows: [
                        for (final deposit in holdings.recurringDeposits)
                          RecurringDepositHoldingRow(
                            key: ValueKey('r${deposit.id}'),
                            deposit: deposit,
                            bank: bankById[deposit.bankId],
                            paidSoFar: rdPaid[deposit.id] ?? 0,
                          ),
                      ],
                    ),
                    if (holdings.investments.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      HoldingsSection(
                        title: NavStrings.investments,
                        count: holdings.investments.length,
                        total: (entry?.investments ?? 0) +
                            (entry?.metals ?? 0),
                        rows: [
                          for (final investment in holdings.investments)
                            InvestmentHoldingRow(
                              key: ValueKey('i${investment.id}'),
                              investment: investment,
                            ),
                        ],
                      ),
                    ],
                    if (trailing != null) ...[
                      const SizedBox(height: 16),
                      trailing!,
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DetailHeader extends StatelessWidget {
  final PortfolioEntry? entry;
  final VoidCallback onBack;

  const _DetailHeader({required this.entry, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        IconButton(
          tooltip: PortfolioStrings.back,
          onPressed: onBack,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry?.label ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (entry?.sublabel != null)
                Text(
                  entry!.sublabel!,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        if (entry != null)
          Text(
            Money.format(entry!.total),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }
}
