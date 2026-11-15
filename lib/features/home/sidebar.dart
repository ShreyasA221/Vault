
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import '../../constants/app_enums.dart';
import '../../models/app_feature.dart';

class Sidebar extends StatelessWidget {
  final List<AppFeature> features;
  final AppFeatureId selectedFeatureId;
  final ValueChanged<AppFeatureId> onFeatureSelected;

  const Sidebar({
    super.key,
    required this.features,
    required this.selectedFeatureId,
    required this.onFeatureSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final workspaceFeatures = features
        .where((feature) => feature.group == AppFeatureGroup.workspace)
        .toList();

    final settingsFeatures = features
        .where((feature) => feature.group == AppFeatureGroup.settings)
        .toList();

    return Container(
      width: 245,
      color: colors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'WORKSPACE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),

          const SizedBox(height: 12),

          ...workspaceFeatures.map(
            (feature) => _buildFeatureItem(context, feature),
          ),

          const Spacer(),

          Divider(
            height: 1,
            color: isDark
                ? const Color(0xFF343A40)
                : const Color(0xFFE8EAEC),
          ),

          ...settingsFeatures.map(
            (feature) => _buildFeatureItem(context, feature),
          ),

          _buildFooter(context),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
      child: Row(
        children: [
          Icon(
            Icons.shield_outlined,
            size: 30,
            color: colors.primary,
          ),
          const SizedBox(width: 12),
          const Text(
            'VAULT',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem(
    BuildContext context,
    AppFeature feature,
  ) {
    final colors = Theme.of(context).colorScheme;
    final selected = selectedFeatureId == feature.id;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onFeatureSelected(feature.id),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: selected
                ? colors.secondaryContainer
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                selected ? feature.selectedIcon : feature.icon,
                size: 20,
                color: selected
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Text(
                feature.title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: selected
                      ? colors.primary
                      : colors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () async {
              final shouldExit = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Exit Vault?'),
                  content: const Text(
                    'Are you sure you want to close Vault?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(dialogContext, false);
                      },
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(dialogContext, true);
                      },
                      child: const Text('Exit'),
                    ),
                  ],
                ),
              );

              if (shouldExit == true) {
                WindowManager.instance.getCurrent()?.close();
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.power_settings_new_rounded,
                    size: 20,
                    color: colors.error,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Exit Vault',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: colors.error,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'VAULT  •  VERSION 1.0.0',
            style: TextStyle(
              fontSize: 10,
              color: colors.onSurfaceVariant,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
