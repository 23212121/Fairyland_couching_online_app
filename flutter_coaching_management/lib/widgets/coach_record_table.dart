import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class CoachTableColumn {
  const CoachTableColumn({
    required this.label,
    required this.field,
    this.flex = 2,
    this.filterable = true,
    this.sortable = true,
  });

  final String label;
  final String field;
  final int flex;
  final bool filterable;
  final bool sortable;
}

/// Sortable record table with a filter on each column header.
class CoachRecordTable extends StatefulWidget {
  const CoachRecordTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.valueFor,
    this.sortValueFor,
    this.cellFor,
    this.actions,
    this.onRowTap,
    this.empty = 'No records match these filters',
    this.minWidth = 980,
    this.initialSort,
    this.initialSortAsc = true,
    this.actionsFlex = 2,
    this.actionsLabel = 'Actions',
  });

  final List<CoachTableColumn> columns;
  final List<Map<String, dynamic>> rows;
  final String Function(Map<String, dynamic> row, String field) valueFor;
  final String Function(Map<String, dynamic> row, String field)? sortValueFor;
  final Widget Function(Map<String, dynamic> row, String field)? cellFor;
  final Widget Function(Map<String, dynamic> row)? actions;
  final void Function(Map<String, dynamic> row)? onRowTap;
  final String empty;
  final double minWidth;
  final String? initialSort;
  final bool initialSortAsc;
  final int actionsFlex;
  final String actionsLabel;

  @override
  State<CoachRecordTable> createState() => _CoachRecordTableState();
}

class _CoachRecordTableState extends State<CoachRecordTable> {
  static const _teal = Color(0xFF0E6B56);
  static const _line = Color(0xFFE5E7EB);
  static const _muted = Color(0xFF64748B);

  final Map<String, String> columnFilters = {};
  late String sortField;
  late bool sortAsc;

  @override
  void initState() {
    super.initState();
    sortField = widget.initialSort ?? (widget.columns.isEmpty ? '' : widget.columns.first.field);
    sortAsc = widget.initialSortAsc;
  }

  List<String> _optionsFor(String field) {
    final values = widget.rows.map((row) => widget.valueFor(row, field)).where((value) => value.isNotEmpty).toSet().toList()..sort();
    return values;
  }

  List<Map<String, dynamic>> get _visible {
    final filtered = widget.rows.where((row) {
      for (final entry in columnFilters.entries) {
        if (entry.value != 'ALL' && widget.valueFor(row, entry.key) != entry.value) return false;
      }
      return true;
    }).toList();
    filtered.sort((a, b) {
      final left = (widget.sortValueFor ?? widget.valueFor)(a, sortField).toLowerCase();
      final right = (widget.sortValueFor ?? widget.valueFor)(b, sortField).toLowerCase();
      final result = left.compareTo(right);
      return sortAsc ? result : -result;
    });
    return filtered;
  }

  void _toggleSort(String field) {
    setState(() {
      if (sortField == field) {
        sortAsc = !sortAsc;
      } else {
        sortField = field;
        sortAsc = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _line),
        ),
        child: visible.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(28),
                child: Text(widget.empty, style: const TextStyle(color: _muted)),
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final table = _table(visible);
                  if (constraints.maxWidth >= widget.minWidth) return table;
                  return AppTableScroll(minWidth: widget.minWidth, child: table);
                },
              ),
      ),
    );
  }

  Widget _table(List<Map<String, dynamic>> visible) {
    return Column(
      children: [
        Container(
          color: _teal.withValues(alpha: 0.08),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              for (final column in widget.columns) _headerCell(column),
              if (widget.actions != null)
                Expanded(
                  flex: widget.actionsFlex,
                  child: Text(
                    widget.actionsLabel,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF134E4A), fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
        for (var i = 0; i < visible.length; i++) _row(visible[i], i.isOdd),
      ],
    );
  }

  Widget _headerCell(CoachTableColumn column) {
    final active = sortField == column.field;
    final selected = columnFilters[column.field] ?? 'ALL';
    final filtered = selected != 'ALL';
    return Expanded(
      flex: column.flex,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: column.sortable ? () => _toggleSort(column.field) : null,
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      column.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF134E4A), fontSize: 13),
                    ),
                  ),
                  if (column.sortable) ...[
                    const SizedBox(width: 4),
                    Icon(
                      active ? (sortAsc ? Icons.arrow_upward : Icons.arrow_downward) : Icons.unfold_more,
                      size: 14,
                      color: active ? _teal : _muted,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (column.filterable)
            PopupMenuButton<String>(
              tooltip: 'Filter ${column.label}',
              initialValue: selected,
              padding: EdgeInsets.zero,
              onSelected: (value) => setState(() {
                if (value == 'ALL') {
                  columnFilters.remove(column.field);
                } else {
                  columnFilters[column.field] = value;
                }
              }),
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'ALL', child: Text('All')),
                for (final option in _optionsFor(column.field))
                  PopupMenuItem(value: option, child: Text(option, overflow: TextOverflow.ellipsis)),
              ],
              child: Padding(
                padding: const EdgeInsets.only(left: 2, right: 6),
                child: Icon(
                  filtered ? Icons.filter_alt : Icons.filter_alt_outlined,
                  size: 16,
                  color: filtered ? _teal : _muted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(Map<String, dynamic> row, bool striped) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: striped ? const Color(0xFFF8FAF9) : Colors.white,
        border: const Border(top: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          for (final column in widget.columns)
            Expanded(
              flex: column.flex,
              child: widget.cellFor?.call(row, column.field) ??
                  Text(
                    widget.valueFor(row, column.field).isEmpty ? '—' : widget.valueFor(row, column.field),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
            ),
          if (widget.actions != null) Expanded(flex: widget.actionsFlex, child: widget.actions!(row)),
        ],
      ),
    );
    if (widget.onRowTap == null) return child;
    return InkWell(onTap: () => widget.onRowTap!(row), child: child);
  }
}
