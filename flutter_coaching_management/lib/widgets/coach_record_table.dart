import 'package:flutter/material.dart';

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
    this.showSearch = true,
    this.searchHint = 'Search',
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
  final bool showSearch;
  final String searchHint;

  @override
  State<CoachRecordTable> createState() => _CoachRecordTableState();
}

class _CoachRecordTableState extends State<CoachRecordTable> {
  static const _teal = Color(0xFF0E6B56);
  static const _line = Color(0xFFE5E7EB);
  static const _muted = Color(0xFF64748B);

  final Map<String, String> columnFilters = {};
  final searchCtrl = TextEditingController();
  late String sortField;
  late bool sortAsc;
  String query = '';

  @override
  void initState() {
    super.initState();
    sortField = widget.initialSort ?? (widget.columns.isEmpty ? '' : widget.columns.first.field);
    sortAsc = widget.initialSortAsc;
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  List<String> _optionsFor(String field) {
    final values = widget.rows.map((row) => widget.valueFor(row, field)).where((value) => value.isNotEmpty).toSet().toList()..sort();
    return values;
  }

  List<Map<String, dynamic>> get _visible {
    final needle = query.trim().toLowerCase();
    final filtered = widget.rows.where((row) {
      if (needle.isNotEmpty) {
        final haystack = widget.columns.map((column) => widget.valueFor(row, column.field)).join(' ').toLowerCase();
        if (!haystack.contains(needle)) return false;
      }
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
        child: Column(
          children: [
            if (widget.showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: TextField(
                  controller: searchCtrl,
                  onChanged: (value) => setState(() => query = value),
                  decoration: InputDecoration(
                    hintText: widget.searchHint,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              searchCtrl.clear();
                              setState(() => query = '');
                            },
                            icon: const Icon(Icons.close),
                          ),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _line)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _line)),
                  ),
                ),
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < widget.minWidth) return _blockList(visible);
                return _table(visible);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _blockList(List<Map<String, dynamic>> visible) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _blockToolbar(),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Text(widget.empty, style: const TextStyle(color: _muted)),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _block(visible[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _blockToolbar() {
    final sortable = widget.columns.where((column) => column.sortable).toList();
    final filterable = widget.columns.where((column) => column.filterable).toList();
    if (sortable.isEmpty && filterable.isEmpty) return const SizedBox.shrink();
    final sortLabel = widget.columns.where((column) => column.field == sortField).map((column) => column.label).firstOrNull ?? 'Sort';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (sortable.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Sort',
              onSelected: (field) => setState(() {
                if (sortField == field) {
                  sortAsc = !sortAsc;
                } else {
                  sortField = field;
                  sortAsc = true;
                }
              }),
              itemBuilder: (context) => [
                for (final column in sortable)
                  PopupMenuItem(
                    value: column.field,
                    child: Text(column.field == sortField ? '${column.label} · ${sortAsc ? 'A to Z' : 'Z to A'}' : column.label),
                  ),
              ],
              child: _toolChip(
                icon: sortAsc ? Icons.arrow_upward : Icons.arrow_downward,
                label: 'Sort: $sortLabel',
                active: true,
              ),
            ),
          for (final column in filterable) _blockFilter(column),
        ],
      ),
    );
  }

  Widget _blockFilter(CoachTableColumn column) {
    final selected = columnFilters[column.field] ?? 'ALL';
    final filtered = selected != 'ALL';
    return PopupMenuButton<String>(
      tooltip: 'Filter ${column.label}',
      initialValue: selected,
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
      child: _toolChip(
        icon: filtered ? Icons.filter_alt : Icons.filter_alt_outlined,
        label: filtered ? '${column.label}: $selected' : column.label,
        active: filtered,
      ),
    );
  }

  Widget _toolChip({required IconData icon, required String label, required bool active}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: active ? _teal.withValues(alpha: 0.10) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: active ? _teal.withValues(alpha: 0.35) : _line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: active ? _teal : _muted),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? _teal : const Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _block(Map<String, dynamic> row) {
    final titleColumn = widget.columns.isEmpty ? null : widget.columns.first;
    final child = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (titleColumn != null)
            widget.cellFor?.call(row, titleColumn.field) ??
                Text(
                  widget.valueFor(row, titleColumn.field).isEmpty ? '—' : widget.valueFor(row, titleColumn.field),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF0F172A)),
                ),
          if (widget.columns.length > 1) const SizedBox(height: 10),
          for (final column in widget.columns.skip(1))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 108,
                    child: Text(column.label, style: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: widget.cellFor?.call(row, column.field) ??
                        Text(
                          widget.valueFor(row, column.field).isEmpty ? '—' : widget.valueFor(row, column.field),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                  ),
                ],
              ),
            ),
          if (widget.actions != null) ...[
            const Divider(height: 16),
            widget.actions!(row),
          ],
        ],
      ),
    );
    if (widget.onRowTap == null) return child;
    return InkWell(onTap: () => widget.onRowTap!(row), borderRadius: BorderRadius.circular(12), child: child);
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
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Text(widget.empty, style: const TextStyle(color: _muted)),
          )
        else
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
