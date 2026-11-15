
import 'package:material_ui/material_ui.dart';

class NavigationItem {
  final String title;
  final IconData icon;
  final IconData selectedIcon;

  const NavigationItem({
    required this.title,
    required this.icon,
    required this.selectedIcon,
  });
}
