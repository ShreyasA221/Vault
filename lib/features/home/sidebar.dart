
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import '../../constants/app_strings.dart';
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

          const SizedBox(height: 12),

          // Scrolls rather than overflowing when the window is short.
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: workspaceFeatures
                    .map((feature) => _buildFeatureItem(context, feature))
                    .toList(),
              ),
            ),
          ),

          Divider(height: 1, color: colors.outlineVariant),
          const SizedBox(height: 12),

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

    return const SizedBox(height: 20);
    // return Padding(
    //   padding: const EdgeInsets.fromLTRB(24, 0, 24, 36),
    //   child: Row(
    //     children: [
    //       // Icon(
    //       //   Icons.shield_outlined,
    //       //   size: 30,
    //       //   color: colors.primary,
    //       // ),
    //       // Image.asset(
    //       //   'assets/images/icon.png',
    //       //   width: 32,
    //       //   height: 32,
    //       //   fit: BoxFit.contain,
    //       //),
    //      // const SizedBox(width: 10),
    //       // const Expanded(
    //       //   child: Text(
    //       //     AppStrings.appWordmark,
    //       //     maxLines: 1,
    //       //     overflow: TextOverflow.ellipsis,
    //       //     style: TextStyle(
    //       //       fontSize: 21,
    //       //       fontWeight: FontWeight.w700,
    //       //       letterSpacing: 2,
    //       //     ),
    //       //   ),
    //       // ),
    //     ],
    //   ),
    // );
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
              Expanded(
                child: Text(
                  feature.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () async {
              final shouldExit = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text(NavStrings.exitTitle),
                  content: const Text(NavStrings.exitMessage),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(dialogContext, false);
                      },
                      child: const Text(CommonStrings.cancel),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(dialogContext, true);
                      },
                      child: const Text(NavStrings.exitConfirm),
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
                  Expanded(
                    child: Text(
                      NavStrings.exitApp,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          //const SizedBox(height: 12),
          // Text(
          //   AppStrings.versionFooter(AppStrings.version),
          //   maxLines: 1,
          //   overflow: TextOverflow.ellipsis,
          //   style: TextStyle(
          //     fontSize: 10,
          //     color: colors.onSurfaceVariant,
          //     letterSpacing: 0.5,
          //   ),
          // ),
        ],
      ),
    );
  }
}
