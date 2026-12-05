import 'package:material_ui/material_ui.dart';

import '../../constants/app_strings.dart';
import '../../shared/page_layout.dart';
import 'banks/banks_page.dart';
import 'users/users_page.dart';

/// Family members and banks, the reference data everything else points at.
///
/// The top bar already names this page, so it opens straight onto its tabs.
class ConfigurationPage extends StatefulWidget {
  const ConfigurationPage({super.key});

  @override
  State<ConfigurationPage> createState() => _ConfigurationPageState();
}

class _ConfigurationPageState extends State<ConfigurationPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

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
                text: MemberStrings.tabLabel,
              ),
              Tab(
                height: 44,
                icon: Icon(Icons.account_balance_outlined, size: 18),
                iconMargin: EdgeInsets.only(bottom: 2),
                text: BankStrings.tabLabel,
              ),
            ],
          ),
          const SizedBox(height: 22),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                UsersPage(),
                BanksPage(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
