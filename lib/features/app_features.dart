
import 'package:material_ui/material_ui.dart';

import '../constants/app_strings.dart';
import '../models/app_feature.dart';
import '../../constants/app_enums.dart';

import 'dashboard/dashboard_page.dart';
import 'accounts/savings_accounts_page.dart';
import 'configuration/configuration_page.dart';
import 'settings/settings_page.dart';
import 'recurring_deposits/recurring_deposits_page.dart';
import 'portfolio/portfolio_page.dart';
import 'fixed_deposits/fixed_deposits_page.dart';
import 'investments/investments_page.dart';

class AppFeatures {
  static const List<AppFeature> all = [
    // Workspace
    AppFeature(
      id: AppFeatureId.dashboard,
      group: AppFeatureGroup.workspace,
      title: NavStrings.dashboard,
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
      page: DashboardPage(),
      sortOrder: 1,
    ),
    AppFeature(
      id: AppFeatureId.savingsAccounts,
      group: AppFeatureGroup.workspace,
      title: NavStrings.savingsAccounts,
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet_rounded,
      page: SavingsAccountsPage(),
      sortOrder: 2,
    ),
    AppFeature(
      id: AppFeatureId.fixedDeposits,
      group: AppFeatureGroup.workspace,
      title: NavStrings.fixedDeposits,
      icon: Icons.account_balance_outlined,
      selectedIcon: Icons.account_balance_rounded,
      page: FixedDepositsPage(),
      sortOrder: 3,
    ),
    AppFeature(
      id: AppFeatureId.recurringDeposits,
      group: AppFeatureGroup.workspace,
      title: NavStrings.recurringDeposits,
      icon: Icons.autorenew_rounded,
      selectedIcon: Icons.autorenew_rounded,
      page: RecurringDepositsPage(),
      sortOrder: 4,
    ),
    AppFeature(
      id: AppFeatureId.investments,
      group: AppFeatureGroup.workspace,
      title: NavStrings.investments,
      icon: Icons.savings_outlined,
      selectedIcon: Icons.savings_rounded,
      page: InvestmentsPage(),
      sortOrder: 5,
    ),
    AppFeature(
      id: AppFeatureId.portfolio,
      group: AppFeatureGroup.workspace,
      title: NavStrings.portfolio,
      icon: Icons.pie_chart_outline_rounded,
      selectedIcon: Icons.pie_chart_rounded,
      page: PortfolioPage(),
      sortOrder: 6,
    ),

    // Settings
    AppFeature(
      id: AppFeatureId.configuration,
      group: AppFeatureGroup.settings,
      title: NavStrings.configuration,
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      page: ConfigurationPage(),
      sortOrder: 1,
    ),
    AppFeature(
      id: AppFeatureId.settings,
      group: AppFeatureGroup.settings,
      title: NavStrings.settings,
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      page: SettingsPage(),
      sortOrder: 2,
    ),
  ];
}
