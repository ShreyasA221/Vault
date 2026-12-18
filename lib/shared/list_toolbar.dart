import 'package:material_ui/material_ui.dart';

import '../constants/app_strings.dart';
import 'vault_dropdown.dart';

/// One way of ordering a list.
///
/// [compare] always describes the ascending order; [ListToolbar] flips it for
/// descending, so each option is written once.
class SortOption<T> {
  final String label;
  final Comparator<T> compare;

  /// Most useful default direction, e.g. newest maturity last, largest
  /// amount first.
  final bool defaultAscending;

  const SortOption({
    required this.label,
    required this.compare,
    this.defaultAscending = true,
  });
}

/// Holds which sort is applied and in which direction.
class SortState<T> {
  final int index;
  final bool ascending;

  const SortState({this.index = 0, this.ascending = true});

  SortState<T> copyWith({int? index, bool? ascending}) {
    return SortState<T>(
      index: index ?? this.index,
      ascending: ascending ?? this.ascending,
    );
  }

  /// Returns a sorted copy of [items].
  List<T> apply(List<T> items, List<SortOption<T>> options) {
    if (options.isEmpty) return items;

    final option = options[index.clamp(0, options.length - 1)];
    final sorted = [...items];

    sorted.sort(
      (a, b) => ascending ? option.compare(a, b) : option.compare(b, a),
    );

    return sorted;
  }
}

void _ignoreSort(Object? _) {}

/// The bar above a list: search, a count, an optional filter switch, and
/// sorting.
class ListToolbar<T> extends StatelessWidget {
  /// e.g. `8 deposits` + `6 active`.
  final String summary;

  final List<SortOption<T>> sortOptions;
  final SortState<T> sortState;
  final ValueChanged<SortState<T>> onSortChanged;

  /// Shows a search box when supplied.
  final ValueChanged<String>? onSearchChanged;
  final String searchHint;

  /// Shows a switch when all three filter values are supplied.
  final String? filterLabel;
  final bool? filterValue;
  final ValueChanged<bool>? onFilterChanged;

  const ListToolbar({
    super.key,
    required this.summary,
    this.sortOptions = const [],
    this.sortState = const SortState(),
    this.onSortChanged = _ignoreSort,
    this.onSearchChanged,
    this.searchHint = CommonStrings.search,
    this.filterLabel,
    this.filterValue,
    this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final showFilter = filterLabel != null &&
        filterValue != null &&
        onFilterChanged != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          if (onSearchChanged != null) ...[
            SizedBox(
              width: 280,
              height: 36,
              child: TextField(
                onChanged: onSearchChanged,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: searchHint,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: Text(
              summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),

          if (showFilter) ...[
            Text(
              filterLabel!,
              style: TextStyle(
                fontSize: 12,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 6),
            Switch(
              value: filterValue!,
              onChanged: onFilterChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 20),
          ],

          if (sortOptions.isNotEmpty) ...[
            Text(
              CommonStrings.sortBy,
              style: TextStyle(
                fontSize: 12,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            VaultDropdownButton<int>(
              value: sortState.index.clamp(0, sortOptions.length - 1),
              items: [
                for (var i = 0; i < sortOptions.length; i++)
                  VaultDropdownItem(value: i, label: sortOptions[i].label),
              ],
              onChanged: (value) => onSortChanged(
                SortState<T>(
                  index: value,
                  ascending: sortOptions[value].defaultAscending,
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: sortState.ascending
                  ? CommonStrings.ascending
                  : CommonStrings.descending,
              visualDensity: VisualDensity.compact,
              onPressed: () => onSortChanged(
                sortState.copyWith(ascending: !sortState.ascending),
              ),
              icon: Icon(
                sortState.ascending
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
