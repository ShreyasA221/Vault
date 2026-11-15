
import 'package:material_ui/material_ui.dart';
import '../../constants/app_enums.dart';


class AppFeature {
  final AppFeatureId id;
  final AppFeatureGroup group;
  final String title;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
  final int sortOrder;

  const AppFeature({
    required this.id,
    required this.group,
    required this.title,
    required this.icon,
    required this.selectedIcon,
    required this.page,
    this.sortOrder = 0,
  });
}
