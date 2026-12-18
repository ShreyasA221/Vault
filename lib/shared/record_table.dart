import 'package:material_ui/material_ui.dart';

import '../app/services/date_time_service.dart';
import '../constants/app_strings.dart';

/// One column of a [RecordTable].
class TableColumn<T> {
  final String label;

  /// Share of the row's width, like [Expanded.flex].
  final int flex;

  /// Right-aligns the header, cells and total, for amounts and rates.
  final bool numeric;

  final Widget Function(T row) cell;

  /// Makes the header clickable to sort by this value. Nulls sort last.
  final Comparable<Object?>? Function(T row)? sortValue;

  /// Text for the totals row, worked out from the rows on screen.
  final String Function(List<T> rows)? total;

  const TableColumn({
    required this.label,
    required this.cell,
    this.flex = 2,
    this.numeric = false,
    this.sortValue,
    this.total,
  });
}

/// A compact, sortable table: one line per record instead of a card each.
///
/// Click a header to sort, click again to reverse. Click a row to open its
/// details panel (notes, installments, history); double-click to edit.
class RecordTable<T> extends StatefulWidget {
  final List<TableColumn<T>> columns;
  final List<T> rows;
  final Object Function(T row) rowKey;

  final int initialSortColumn;
  final bool initialAscending;

  /// Trailing control for each row, usually its actions menu.
  final Widget Function(T row)? actions;

  /// The panel shown when a row is opened. Null for none.
  final Widget? Function(T row)? details;

  /// Double-click, usually edit.
  final void Function(T row)? onOpen;

  /// Greys a row out, e.g. a closed or matured record.
  final bool Function(T row)? isMuted;

  /// Tints a row as needing attention, e.g. overdue.
  final bool Function(T row)? isFlagged;

  const RecordTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.rowKey,
    this.initialSortColumn = 0,
    this.initialAscending = true,
    this.actions,
    this.details,
    this.onOpen,
    this.isMuted,
    this.isFlagged,
  });

  @override
  State<RecordTable<T>> createState() => _RecordTableState<T>();
}

class _RecordTableState<T> extends State<RecordTable<T>> {
  late int _sortColumn = widget.initialSortColumn;
  late bool _ascending = widget.initialAscending;
  final Set<Object> _open = {};

  static const double _chevronWidth = 28;
  static const double _actionsWidth = 44;
  static const EdgeInsets _cellPadding = EdgeInsets.symmetric(horizontal: 8);

  bool get _hasDetails => widget.details != null;
  bool get _hasActions => widget.actions != null;

  List<T> get _sorted {
    final column = widget.columns[_sortColumn];
    final value = column.sortValue;

    if (value == null) return widget.rows;

    final sorted = [...widget.rows];

    sorted.sort((a, b) {
      final x = value(a);
      final y = value(b);

      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;

      final order = x.compareTo(y);

      return _ascending ? order : -order;
    });

    return sorted;
  }

  void _sortBy(int index) {
    setState(() {
      if (_sortColumn == index) {
        _ascending = !_ascending;
      } else {
        _sortColumn = index;
        _ascending = true;
      }
    });
  }

  Widget _cell(TableColumn<T> column, Widget child) {
    return Expanded(
      flex: column.flex,
      child: Padding(
        padding: _cellPadding,
        child: Align(
          alignment:
              column.numeric ? Alignment.centerRight : Alignment.centerLeft,
          child: child,
        ),
      ),
    );
  }

  Widget _header(ColorScheme colors) {
    final style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
      color: colors.onSurfaceVariant,
    );

    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          if (_hasDetails) const SizedBox(width: _chevronWidth),
          for (var i = 0; i < widget.columns.length; i++)
            _cell(
              widget.columns[i],
              _HeaderLabel(
                label: widget.columns[i].label,
                style: style,
                numeric: widget.columns[i].numeric,
                sortable: widget.columns[i].sortValue != null,
                sorted: i == _sortColumn,
                ascending: _ascending,
                onTap: widget.columns[i].sortValue == null
                    ? null
                    : () => _sortBy(i),
              ),
            ),
          if (_hasActions) const SizedBox(width: _actionsWidth),
        ],
      ),
    );
  }

  Widget _row(T row, int index, ColorScheme colors) {
    final key = widget.rowKey(row);
    final isOpen = _open.contains(key);
    final muted = widget.isMuted?.call(row) ?? false;
    final flagged = widget.isFlagged?.call(row) ?? false;
    final details = isOpen ? widget.details?.call(row) : null;

    final background = flagged
        ? colors.error.withValues(alpha: 0.06)
        : index.isOdd
            ? colors.surfaceContainerHighest.withValues(alpha: 0.25)
            : null;

    return Column(
      key: ValueKey(key),
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: background ?? Colors.transparent,
          child: InkWell(
            onTap: _hasDetails
                ? () => setState(() {
                      if (!_open.remove(key)) _open.add(key);
                    })
                : null,
            onDoubleTap:
                widget.onOpen == null ? null : () => widget.onOpen!(row),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Opacity(
                opacity: muted ? 0.55 : 1,
                child: DefaultTextStyle.merge(
                  style: const TextStyle(fontSize: 12.5),
                  child: Row(
                    children: [
                      if (_hasDetails)
                        SizedBox(
                          width: _chevronWidth,
                          child: Icon(
                            isOpen
                                ? Icons.expand_more_rounded
                                : Icons.chevron_right_rounded,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      for (final column in widget.columns)
                        _cell(column, column.cell(row)),
                      if (_hasActions)
                        SizedBox(
                          width: _actionsWidth,
                          child: widget.actions!(row),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (details != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(_chevronWidth + 8, 8, 16, 14),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.03),
              border: Border(
                top: BorderSide(color: colors.outlineVariant),
              ),
            ),
            child: details,
          ),
        Divider(height: 1, thickness: 1, color: colors.outlineVariant),
      ],
    );
  }

  Widget? _footer(List<T> rows, ColorScheme colors) {
    if (widget.columns.every((column) => column.total == null)) return null;

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        child: Row(
          children: [
            if (_hasDetails) const SizedBox(width: _chevronWidth),
            for (var i = 0; i < widget.columns.length; i++)
              _cell(
                widget.columns[i],
                Text(
                  widget.columns[i].total?.call(rows) ??
                      (i == 0 ? CommonStrings.total : ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (_hasActions) const SizedBox(width: _actionsWidth),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rows = _sorted;
    final footer = _footer(rows, colors);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          _header(colors),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: rows.length,
              itemBuilder: (context, index) =>
                  _row(rows[index], index, colors),
            ),
          ),
          ?footer,
        ],
      ),
    );
  }
}

class _HeaderLabel extends StatelessWidget {
  final String label;
  final TextStyle style;
  final bool numeric;
  final bool sortable;
  final bool sorted;
  final bool ascending;
  final VoidCallback? onTap;

  const _HeaderLabel({
    required this.label,
    required this.style,
    required this.numeric,
    required this.sortable,
    required this.sorted,
    required this.ascending,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = Flexible(
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: sorted
            ? style.copyWith(color: Theme.of(context).colorScheme.primary)
            : style,
      ),
    );

    final arrow = sorted
        ? Icon(
            ascending
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 13,
            color: Theme.of(context).colorScheme.primary,
          )
        : const SizedBox.shrink();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: numeric
              ? [arrow, const SizedBox(width: 3), text]
              : [text, const SizedBox(width: 3), arrow],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cells shared by the tables
// ---------------------------------------------------------------------------

/// A main line with an optional smaller line underneath.
class TwoLineCell extends StatelessWidget {
  final String primary;
  final String? secondary;
  final bool bold;
  final Color? secondaryColor;

  const TwoLineCell({
    super.key,
    required this.primary,
    this.secondary,
    this.bold = false,
    this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          primary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        if (secondary != null && secondary!.isNotEmpty)
          Text(
            secondary!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: secondaryColor ?? colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// Plain text that never wraps, with the full value on hover when cut off.
class TextCell extends StatelessWidget {
  final String text;
  final bool bold;
  final bool muted;

  const TextCell(this.text, {super.key, this.bold = false, this.muted = false});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Tooltip(
      message: text.length > 24 ? text : '',
      waitDuration: const Duration(milliseconds: 400),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: bold ? FontWeight.w600 : null,
          color: muted ? colors.onSurfaceVariant : null,
        ),
      ),
    );
  }
}

/// A record's notes: the first line, with all of it on hover.
class NotesCell extends StatelessWidget {
  final String? notes;

  const NotesCell(this.notes, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = notes?.trim() ?? '';

    if (text.isEmpty) {
      return Text(
        CommonStrings.emptyValue,
        style: TextStyle(color: colors.outline),
      );
    }

    return Tooltip(
      message: text,
      waitDuration: const Duration(milliseconds: 300),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.sticky_note_2_outlined, size: 14, color: colors.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text.replaceAll('\n', ' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// A maturity date with how far away it is: `in 45 days`, `Today`, or
/// `Overdue 3 days` in red when an active record has passed it.
class MaturityCell extends StatelessWidget {
  final DateTime date;
  final bool isActive;

  const MaturityCell({super.key, required this.date, required this.isActive});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final days = DateTimeService.daysFromToday(date);

    String? relative;
    Color? color;

    if (isActive) {
      if (days < 0) {
        relative = CommonStrings.overdueBy(-days);
        color = colors.error;
      } else if (days == 0) {
        relative = CommonStrings.dueToday;
        color = colors.error;
      } else {
        relative = CommonStrings.dueIn(days);
        color = days <= 30 ? colors.tertiary : null;
      }
    }

    return TwoLineCell(
      primary: DateTimeService.formatLong(date),
      secondary: relative,
      secondaryColor: color,
    );
  }
}

/// The full notes, as shown in a row's details panel.
class NotesDetail extends StatelessWidget {
  final String? notes;

  const NotesDetail(this.notes, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = notes?.trim() ?? '';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.sticky_note_2_outlined, size: 16, color: colors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: SelectableText(
            text.isEmpty ? CommonStrings.noNotes : text,
            style: TextStyle(
              fontSize: 12.5,
              color: text.isEmpty ? colors.onSurfaceVariant : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// Small label/value pairs for a details panel, e.g. account number.
class DetailFacts extends StatelessWidget {
  final Map<String, String> facts;

  const DetailFacts(this.facts, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 28,
      runSpacing: 8,
      children: [
        for (final entry in facts.entries)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.key,
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              SelectableText(
                entry.value,
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
          ),
      ],
    );
  }
}

/// Lowercased text a row can be searched by.
bool matchesSearch(String query, List<String?> fields) {
  final q = query.trim().toLowerCase();

  if (q.isEmpty) return true;

  final haystack = fields.whereType<String>().join(' ').toLowerCase();

  return q.split(RegExp(r'\s+')).every(haystack.contains);
}
