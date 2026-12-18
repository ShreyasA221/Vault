import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/interest_service.dart';
import '../../constants/app_strings.dart';
import '../../shared/app_card.dart';
import '../../shared/money.dart';
import '../../shared/page_layout.dart';
import '../../shared/state_views.dart';
import '../../shared/status_badge.dart';
import '../../shared/vault_dropdown.dart';
import 'interest_export.dart';
import 'portfolio_data.dart';

/// What one person earned in interest over a financial year, bank by bank.
///
/// Deposit interest is kept apart from savings interest because only the
/// first counts towards the TDS threshold a bank watches.
class InterestPanel extends ConsumerStatefulWidget {
  final int userId;

  const InterestPanel({super.key, required this.userId});

  @override
  ConsumerState<InterestPanel> createState() => _InterestPanelState();
}

class _InterestPanelState extends ConsumerState<InterestPanel> {
  late int _fyStartYear = FinancialYear.current().startYear;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final years = FinancialYear.recent();

    final interestAsync = ref.watch(
      personInterestProvider(
        (userId: widget.userId, fyStartYear: _fyStartYear),
      ),
    );

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: SectionHeading(
                  title: InterestStrings.title,
                  description: InterestStrings.hint,
                ),
              ),
              const SizedBox(width: 16),
              Tooltip(
                message: InterestExportStrings.tooltip,
                child: TextButton.icon(
                  onPressed: () => exportInterestCsv(
                    context,
                    ref,
                    FinancialYear(_fyStartYear),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text(InterestExportStrings.button),
                ),
              ),
              const SizedBox(width: 8),
              VaultDropdownButton<int>(
                value: _fyStartYear,
                items: [
                  for (final year in years)
                    VaultDropdownItem(
                      value: year.startYear,
                      label: year.label,
                    ),
                ],
                onChanged: (value) => setState(() => _fyStartYear = value),
              ),
            ],
          ),
          const SizedBox(height: 18),
          interestAsync.when(
            loading: () => const LoadingStateView(expand: false),
            error: (error, _) => ErrorStateView(
              title: InterestStrings.loadFailed,
              detail: '$error',
              expand: false,
            ),
            data: (interest) => interest.isEmpty
                ? const EmptyState(
                    icon: Icons.percent_rounded,
                    title: InterestStrings.nothing,
                    message: InterestStrings.nothingHint,
                    expand: false,
                  )
                : _InterestBody(interest: interest, colors: colors),
          ),
        ],
      ),
    );
  }
}

class _InterestBody extends StatelessWidget {
  final PersonInterest interest;
  final ColorScheme colors;

  const _InterestBody({required this.interest, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _Total(
                label: InterestStrings.depositInterest,
                hint: InterestStrings.depositInterestHint,
                value: interest.depositTotal,
                emphasised: true,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _Total(
                label: InterestStrings.savingsInterest,
                hint: InterestStrings.savingsInterestHint,
                value: interest.savingsTotal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Divider(height: 1, color: colors.outlineVariant),
        for (final bank in interest.banks) ...[
          _BankRow(bank: bank),
          Divider(height: 1, color: colors.outlineVariant),
        ],
        const SizedBox(height: 14),
        _Note(
          message: InterestStrings.limitIs(
            Money.formatWhole(TaxConfig.tdsThreshold),
          ),
          detail: InterestStrings.tdsExplainer,
          isWarning: interest.needingAttention.isNotEmpty,
        ),
        if (interest.hasJointHoldings) ...[
          const SizedBox(height: 10),
          const _Note(
            message: PortfolioStrings.jointlyHeld,
            detail: InterestStrings.jointWarning,
          ),
        ],
      ],
    );
  }
}

class _Total extends StatelessWidget {
  final String label;
  final String hint;
  final int value;
  final bool emphasised;

  const _Total({
    required this.label,
    required this.hint,
    required this.value,
    this.emphasised = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          Money.format(value),
          style: TextStyle(
            fontSize: emphasised ? 22 : 18,
            fontWeight: FontWeight.w700,
            color: emphasised ? colors.onSurface : colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hint,
          style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _BankRow extends StatelessWidget {
  final BankInterest bank;

  const _BankRow({required this.bank});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final (label, tone) = switch (bank.tdsStatus) {
      TdsStatus.over => (InterestStrings.tdsOver, StatusTone.alert),
      TdsStatus.nearing => (InterestStrings.tdsNearing, StatusTone.alert),
      TdsStatus.under => (InterestStrings.tdsUnder, StatusTone.active),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bank.bankName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (bank.branchName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    bank.branchName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Money.format(bank.depositInterest),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (bank.savingsInterest != 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    '+ ${Money.format(bank.savingsInterest)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 92,
            child: Align(
              alignment: Alignment.centerRight,
              child: StatusBadge(label: label, tone: tone),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet footnote, or a louder one when something needs attention.
class _Note extends StatelessWidget {
  final String message;
  final String detail;
  final bool isWarning;

  const _Note({
    required this.message,
    required this.detail,
    this.isWarning = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = isWarning ? colors.error : colors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isWarning
            ? colors.error.withValues(alpha: 0.07)
            : colors.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tone,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: TextStyle(fontSize: 11, color: tone),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
