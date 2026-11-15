
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_features.dart';
import '../../database/database_provider.dart';
import '../../app/services/logger_service.dart';
import '../../constants/app_enums.dart';
import 'sidebar.dart';
import 'top_bar.dart';

class VaultHome extends ConsumerStatefulWidget {
  const VaultHome({super.key});

  @override
  ConsumerState<VaultHome> createState() => _VaultHomeState();
}

class _VaultHomeState extends ConsumerState<VaultHome> {
  AppFeatureId _selectedFeatureId = AppFeatureId.dashboard;

  @override
  void initState() {
    super.initState();
    _initializeDatabase();
  }

  Future<void> _initializeDatabase() async {
    try {
      await ref.read(databaseProvider.future);
      LoggerService.info('Vault database connected successfully');
    } catch (e) {
      LoggerService.error('Database connection failed', e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final selectedFeature = AppFeatures.all.firstWhere(
      (feature) => feature.id == _selectedFeatureId,
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Row(
        children: [
          Sidebar(
            features: AppFeatures.all,
            selectedFeatureId: _selectedFeatureId,
            onFeatureSelected: (id) {
              setState(() {
                _selectedFeatureId = id;
              });
            },
          ),

          VerticalDivider(
            width: 1,
            thickness: 1,
            color: colors.outlineVariant,
          ),

          Expanded(
            child: Column(
              children: [
                TopBar(title: selectedFeature.title),
                Expanded(
                  child: selectedFeature.page,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
