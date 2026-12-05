
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../app_features.dart';
import '../../database/database_provider.dart';
import '../../app/services/logger_service.dart';
import 'navigation_provider.dart';
import 'sidebar.dart';
import 'top_bar.dart';

class VaultHome extends ConsumerStatefulWidget {
  const VaultHome({super.key});

  @override
  ConsumerState<VaultHome> createState() => _VaultHomeState();
}

class _VaultHomeState extends ConsumerState<VaultHome> {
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

    final selectedFeatureId = ref.watch(selectedFeatureProvider);

    final selectedFeature = AppFeatures.all.firstWhere(
      (feature) => feature.id == selectedFeatureId,
      orElse: () => AppFeatures.all.first,
    );

    return Scaffold(
  backgroundColor: theme.scaffoldBackgroundColor,
  body: Column(
    children: [
      // Custom draggable window title bar
    SizedBox(
  height: 45,
  child: WindowCaption(
    brightness: theme.brightness,
    backgroundColor: theme.scaffoldBackgroundColor,
    title: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/icon.png',
          width: 22,
          height: 22,
        ),
        const SizedBox(width: 10),
        const Text(
          'VAULT',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            letterSpacing: 1.2,
          ),
        ),
      ],
    ),
  ),
),
      // Application content
      Expanded(
        child: Row(
          children: [
            Sidebar(
              features: AppFeatures.all,
              selectedFeatureId: selectedFeatureId,
              onFeatureSelected:
                  ref.read(selectedFeatureProvider.notifier).select,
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
      ),
    ],
  ),
); }
}
