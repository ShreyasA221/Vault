import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'state_views.dart';

/// Standard padding for a feature page.
///
/// Pages do not repeat their own title: the top bar already names the
/// current feature. A page starts straight into its content, with the
/// primary action on the right of [PageHeaderBar].
class PageBody extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const PageBody({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(32, 24, 32, 28),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(padding: padding, child: child);
  }
}

/// A one line description with the page's primary action on the right.
class PageHeaderBar extends StatelessWidget {
  final String description;
  final Widget? action;

  const PageHeaderBar({
    super.key,
    required this.description,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              description,
              style: TextStyle(
                fontSize: 13,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// A heading inside a page, for panels and sub-sections.
class SectionHeading extends StatelessWidget {
  final String title;
  final String? description;
  final Widget? trailing;

  const SectionHeading({
    super.key,
    required this.title,
    this.description,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (description != null) ...[
                const SizedBox(height: 4),
                Text(
                  description!,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 16),
          trailing!,
        ],
      ],
    );
  }
}

/// Renders the three states of an [AsyncValue] backed list consistently.
///
/// Keeps the previous data on screen while a refresh is in flight, so saving
/// a record does not blank the list.
class AsyncListView<T> extends StatelessWidget {
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final String errorTitle;
  final VoidCallback? onRetry;

  const AsyncListView({
    super.key,
    required this.value,
    required this.builder,
    required this.errorTitle,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final data = value.value;

    if (data != null) return builder(data);

    if (value.hasError) {
      return ErrorStateView(title: errorTitle, onRetry: onRetry);
    }

    return const LoadingStateView();
  }
}
