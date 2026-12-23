import 'package:flutter/material.dart';

/// Tabel laporan generik: scroll horizontal, zebra, sortable header.
class ReportTable extends StatelessWidget {
  const ReportTable({
    super.key,
    required this.headers,
    required this.rows,
    this.onSort,
    this.sortIndex,
    this.sortAsc = false,
    this.onRowTap,
    this.rowColors,
  });

  final List<String> headers;
  final List<List<String>> rows;
  final void Function(int index)? onSort;
  final int? sortIndex;
  final bool sortAsc;
  final void Function(int index)? onRowTap;
  final List<Color?>? rowColors;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('Tidak ada data untuk periode ini.')),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        sortColumnIndex: sortIndex,
        sortAscending: sortAsc,
        columns: [
          for (var i = 0; i < headers.length; i++)
            DataColumn(
              label: Text(headers[i]),
              onSort: onSort == null ? null : (index, ascending) => onSort!(i),
            ),
        ],
        rows: [
          for (var r = 0; r < rows.length; r++)
            DataRow(
              color: rowColors != null && r < rowColors!.length && rowColors![r] != null
                  ? WidgetStatePropertyAll(rowColors![r])
                  : null,
              onSelectChanged: onRowTap == null ? null : (_) => onRowTap!(r),
              cells: [for (final cell in rows[r]) DataCell(Text(cell))],
            ),
        ],
      ),
    );
  }
}
