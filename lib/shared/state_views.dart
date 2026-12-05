import 'package:material_ui/material_ui.dart';

import '../constants/app_strings.dart';

/// Shown when a list has nothing in it yet.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Fills the available space and centres itself, for a whole-page empty
  /// list. Set false when sitting inside a panel.
  final bool expand;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 40, color: colors.onSurfaceVariant),
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.add, size: 18),
            label: Text(actionLabel!),
          ),
        ],
      ],
    );

    if (!expand) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Center(child: content),
      );
    }

    return Center(child: content);
  }
}

/// Shown when something could not be loaded.
class ErrorStateView extends StatelessWidget {
  final String title;
  final String? detail;
  final VoidCallback? onRetry;
  final bool expand;

  const ErrorStateView({
    super.key,
    required this.title,
    this.detail,
    this.onRetry,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline_rounded, size: 34, color: colors.error),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.error,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 6),
          Text(
            detail!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
          ),
        ],
        if (onRetry != null) ...[
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text(CommonStrings.retry),
          ),
        ],
      ],
    );

    if (!expand) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(child: content),
      );
    }

    return Center(child: content);
  }
}

/// The app's single loading indicator.
class LoadingStateView extends StatelessWidget {
  final bool expand;

  const LoadingStateView({super.key, this.expand = true});

  @override
  Widget build(BuildContext context) {
    const content = Center(child: CircularProgressIndicator(strokeWidth: 2.5));

    if (!expand) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: content,
      );
    }

    return content;
  }
}
