import 'package:material_ui/material_ui.dart';

/// How a status should read at a glance.
enum StatusTone {
  /// Running normally.
  active,

  /// Finished as intended.
  complete,

  /// Finished early, or otherwise worth noticing.
  closed,

  /// Needs attention.
  alert,
}

/// The small pill showing a record's status.
///
/// One implementation for deposits, accounts and installments, so a status
/// means the same colour everywhere.
class StatusBadge extends StatelessWidget {
  final String label;
  final StatusTone tone;

  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusTone.active,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final (background, foreground) = switch (tone) {
      StatusTone.active => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
        ),
      StatusTone.complete => (
          colors.primary.withValues(alpha: 0.12),
          colors.primary,
        ),
      StatusTone.closed => (
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
      StatusTone.alert => (
          colors.error.withValues(alpha: 0.12),
          colors.error,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: foreground,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
