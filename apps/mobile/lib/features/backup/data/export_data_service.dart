import 'dart:io';

import 'package:drift/drift.dart';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/db/database.dart';

class _SheetSpec {
  const _SheetSpec({required this.sheet, required this.table, required this.sql, this.vars = const []});

  final String sheet;
  final String table;
  final String sql;
  final List<Variable> vars;
}

/// Export seluruh data ke XLSX multi-sheet (bukan backup, tidak bisa restore).
class ExportDataService {
  ExportDataService(this._db, {Future<Directory> Function()? outputDirectory})
      : _outputDirectory = outputDirectory ?? getTemporaryDirectory;

  final AppDatabase _db;
  final Future<Directory> Function() _outputDirectory;

  String _stamp(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}${two(dt.month)}${two(dt.day)}-${two(dt.hour)}${two(dt.minute)}${two(dt.second)}';
  }

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  CellValue _cell(Object? value) {
    if (value is int) return IntCellValue(value);
    if (value is double) return DoubleCellValue(value);
    if (value is bool) return TextCellValue(value ? 'true' : 'false');
    return TextCellValue('${value ?? ''}');
  }

  Future<File> exportAllData({DateTime? from, DateTime? to}) async {
    final hasPeriod = from != null && to != null;
    final start = from?.toUtc().toIso8601String();
    final end = to == null
        ? null
        : DateTime(to.year, to.month, to.day, 23, 59, 59, 999).toUtc().toIso8601String();
    List<Variable> periodVars() => hasPeriod ? [Variable.withString(start!), Variable.withString(end!)] : <Variable>[];

    String inTransactions(String table) => hasPeriod
        ? 'SELECT * FROM $table WHERE transaction_id IN (SELECT id FROM transactions WHERE created_at >= ? AND created_at <= ?)'
        : 'SELECT * FROM $table';
    String byCreated(String table) => hasPeriod
        ? 'SELECT * FROM $table WHERE created_at >= ? AND created_at <= ?'
        : 'SELECT * FROM $table';

    final specs = [
      const _SheetSpec(sheet: 'products', table: 'products', sql: 'SELECT * FROM products'),
      _SheetSpec(
        sheet: 'transactions',
        table: 'transactions',
        sql: byCreated('transactions'),
        vars: periodVars(),
      ),
      _SheetSpec(
        sheet: 'transaction_items',
        table: 'transaction_items',
        sql: inTransactions('transaction_items'),
        vars: periodVars(),
      ),
      _SheetSpec(sheet: 'payments', table: 'payments', sql: inTransactions('payments'), vars: periodVars()),
      _SheetSpec(sheet: 'refunds', table: 'refunds', sql: inTransactions('refunds'), vars: periodVars()),
      const _SheetSpec(sheet: 'customers', table: 'customers', sql: 'SELECT * FROM customers'),
      const _SheetSpec(sheet: 'staff', table: 'users', sql: 'SELECT * FROM users'),
      _SheetSpec(
        sheet: 'stock_movements',
        table: 'stock_movements',
        sql: byCreated('stock_movements'),
        vars: periodVars(),
      ),
      _SheetSpec(
        sheet: 'shifts',
        table: 'shifts',
        sql: hasPeriod
            ? 'SELECT * FROM shifts WHERE dibuka_at >= ? AND dibuka_at <= ?'
            : 'SELECT * FROM shifts',
        vars: periodVars(),
      ),
      _SheetSpec(
        sheet: 'cash_movements',
        table: 'cash_movements',
        sql: byCreated('cash_movements'),
        vars: periodVars(),
      ),
    ];

    final store = await (_db.select(_db.settings)..where((t) => t.key.equals('store.nama')))
        .getSingleOrNull();
    final storeName = store?.value ?? 'OvaPOS';
    final now = DateTime.now();

    final excel = Excel.createExcel();
    for (final spec in specs) {
      final rows = await _db.customSelect(spec.sql, variables: spec.vars).get();
      final data = [for (final row in rows) Map<String, dynamic>.from(row.data)];
      if (spec.table == 'users') {
        for (final row in data) {
          row.remove('pin_hash');
        }
      }

      var headers = data.isEmpty ? await _headers(spec.table) : data.first.keys.toList();
      if (spec.table == 'users') {
        headers = headers.where((header) => header != 'pin_hash').toList();
      }

      final sheet = excel[spec.sheet];
      sheet.appendRow([TextCellValue(storeName)]);
      sheet.appendRow([TextCellValue('EXPORT DATA OVAPOS')]);
      sheet.appendRow([
        TextCellValue(
          hasPeriod ? 'Periode: ${_date(from)} - ${_date(to)}' : 'Periode: semua data',
        ),
      ]);
      sheet.appendRow([TextCellValue('Dicetak: ${_date(now)} ${now.hour}:${now.minute.toString().padLeft(2, '0')}')]);
      sheet.appendRow([]);
      sheet.appendRow([for (final header in headers) TextCellValue(header)]);
      for (final row in data) {
        sheet.appendRow([for (final header in headers) _cell(row[header])]);
      }
    }

    excel.delete('Sheet1');
    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Gagal membuat file export.');
    }

    final dir = await _outputDirectory();
    final file = File(p.join(dir.path, 'ovapos-data-export-${_stamp(now)}.xlsx'));
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<List<String>> _headers(String table) async {
    final rows = await _db.customSelect('PRAGMA table_info($table)').get();
    return [for (final row in rows) row.read<String>('name')];
  }
}
