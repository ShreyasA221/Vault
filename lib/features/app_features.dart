
import 'package:material_ui/material_ui.dart';

import '../models/app_feature.dart';
import '../shared/placeholder_page.dart';
import '../../constants/app_enums.dart';

import 'dashboard/dashboard_page.dart';
import 'accounts/savings_accounts_page.dart';
import 'configuration/configuration_page.dart';
import 'settings/settings_page.dart';
import 'recurring_deposits/recurring_deposits_page.dart';
import 'fixed_deposits/fixed_deposits_page.dart';

class AppFeatures {
  static const List<AppFeature> all = [
    // Workspace
    AppFeature(
      id: AppFeatureId.dashboard,
      group: AppFeatureGroup.workspace,
      title: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
      page: DashboardPage(),
      sortOrder: 1,
    ),
    AppFeature(
      id: AppFeatureId.savingsAccounts,
      group: AppFeatureGroup.workspace,
      title: 'Savings Accounts',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet_rounded,
      page: SavingsAccountsPage(),
      sortOrder: 2,
    ),
    AppFeature(
      id: AppFeatureId.fixedDeposits,
      group: AppFeatureGroup.workspace,
      title: 'Fixed Deposits',
      icon: Icons.account_balance_outlined,
      selectedIcon: Icons.account_balance_rounded,
      page: FixedDepositsPage(),
      sortOrder: 3,
    ),
    AppFeature(
      id: AppFeatureId.recurringDeposits,
      group: AppFeatureGroup.workspace,
      title: 'Recurring Deposits',
      icon: Icons.autorenew_rounded,
      selectedIcon: Icons.autorenew_rounded,
      page: RecurringDepositsPage(),
      sortOrder: 4,
    ),
    AppFeature(
      id: AppFeatureId.reminders,
      group: AppFeatureGroup.workspace,
      title: 'Reminders',
      icon: Icons.notifications_none_rounded,
      selectedIcon: Icons.notifications_rounded,
      page: PlaceholderPage(
        title: 'Reminders',
        description: 'Manage your financial reminders.',
        icon: Icons.notifications_none_rounded,
      ),
      sortOrder: 5,
    ),

    // Settings
    AppFeature(
      id: AppFeatureId.configuration,
      group: AppFeatureGroup.settings,
      title: 'Configuration',
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      page: ConfigurationPage(
        title: 'Configuration',
        description: 'Manage family members, banks and application settings.',
        icon: Icons.tune_outlined,
      ),
      sortOrder: 1,
    ),
    AppFeature(
      id: AppFeatureId.settings,
      group: AppFeatureGroup.settings,
      title: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      page: SettingsPage(
        title: 'Settings',
        description: 'Configure your Vault application.',
        icon: Icons.settings_outlined,
      ),
      sortOrder: 2,
    ),
  ];
}
