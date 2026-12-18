
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_strings.dart';
import '../../app/providers/theme_provider.dart';
import '../../app/services/date_time_service.dart';
import '../../data/providers/investments_provider.dart';
import '../../models/investment.dart';
import '../../shared/money.dart';
import '../investments/investment_editors.dart';
import 'backup_section.dart';
import 'settings_card.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AppearanceSection(),
            SizedBox(height: 18),
            _MetalRatesSection(),
            SizedBox(height: 18),
            BackupSection(),
            SizedBox(height: 18),
            _AboutSection(),
          ],
        ),
      ),
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return SettingsCard(
      title: SettingsStrings.appearance,
      description: SettingsStrings.appearanceDescription,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            SettingsStrings.theme,
            style: TextStyle(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(SettingsStrings.themeLight),
                icon: Icon(Icons.light_mode_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text(SettingsStrings.themeDark),
                icon: Icon(Icons.dark_mode_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(SettingsStrings.themeSystem),
                icon: Icon(Icons.settings_suggest_outlined),
              ),
            ],
            selected: {themeMode},
            onSelectionChanged: (value) {
              ref.read(themeModeProvider.notifier).setTheme(value.first);
            },
          ),
        ],
      ),
    );
  }
}

class _MetalRatesSection extends ConsumerWidget {
  const _MetalRatesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rates = ref.watch(metalRatesProvider).value ?? const MetalRates();
    final updated = rates.updatedOn;

    String rate(int? paise) => paise == null
        ? InvestmentStrings.ratesNotSet
        : '${Money.format(paise)} / g';

    return SettingsCard(
      title: InvestmentStrings.rates,
      description: InvestmentStrings.ratesHint,
      trailing: OutlinedButton.icon(
        onPressed: () => editMetalRates(context, ref),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text(CommonStrings.edit),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AboutRow(
            label: Metal.gold.label,
            value: rate(rates.goldPerGram),
          ),
          const SizedBox(height: 10),
          _AboutRow(
            label: Metal.silver.label,
            value: rate(rates.silverPerGram),
          ),
          if (updated != null) ...[
            const SizedBox(height: 10),
            Text(
              InvestmentStrings.ratesUpdated(
                DateTimeService.formatLong(updated),
              ),
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SettingsCard(
      title: SettingsStrings.about,
      description: SettingsStrings.aboutDescription,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AboutRow(
            label: SettingsStrings.versionLabel,
            value: AppStrings.version,
          ),
          const SizedBox(height: 10),
          _AboutRow(
            label: SettingsStrings.storageLabel,
            value: SettingsStrings.storageValue,
          ),
          const SizedBox(height: 14),
          Text(
            SettingsStrings.privacyNote,
            style: TextStyle(
              fontSize: 11,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  final String label;
  final String value;

  const _AboutRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
