import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';

/// The bordered surface panel used for every card and list row in Vault.
///
/// Centralises the surface colour, hairline border and corner radius so they
/// are changed in one place.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Draws the border in the error colour, for records needing attention.
  final bool highlighted;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppTheme.cardRadius);

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius,
        border: Border.all(
          color: highlighted
              ? colors.error.withValues(alpha: 0.5)
              : colors.outlineVariant,
        ),
      ),
      child: child,
    );

    if (onTap == null) return content;

    return InkWell(
      borderRadius: radius,
      onTap: onTap,
      child: content,
    );
  }
}

/// A rounded square holding an icon, used as the leading element of a card.
class AppCardIcon extends StatelessWidget {
  final IconData icon;
  final double size;

  const AppCardIcon({
    super.key,
    required this.icon,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(size * 0.23),
      ),
      child: Icon(icon, color: colors.primary, size: size * 0.48),
    );
  }
}
