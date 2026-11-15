
import 'package:material_ui/material_ui.dart';

import 'users/users_page.dart';
import 'banks/banks_page.dart';

class ConfigurationPage extends StatefulWidget {
  final String title;
  final String description;
  final IconData icon;

  const ConfigurationPage({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
  });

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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final borderColor = isDark
        ? const Color(0xFF343A40)
        : const Color(0xFFE8EAEC);

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  widget.icon,
                  color: colors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.description,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 28),

          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: colors.primary,
            unselectedLabelColor: colors.onSurfaceVariant,
            indicatorColor: colors.primary,
            dividerColor: borderColor,
            tabs: const [
              Tab(
                icon: Icon(Icons.people_outline_rounded),
                text: 'Family Members',
              ),
              Tab(
                icon: Icon(Icons.account_balance_outlined),
                text: 'Banks',
              ),
            ],
          ),

          const SizedBox(height: 24),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                UsersPage(
                  title: 'Family Members',
                  description: 'Manage family members and ownership details.',
                  icon: Icons.people_outline_rounded,
                ),
                const BanksPage(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
