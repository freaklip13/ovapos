import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

class DashboardToday {
  const DashboardToday({
    this.omzet = 0,
    this.totalDiterima = 0,
    this.transaksiCount = 0,
    this.avgTransaksi = 0,
    this.itemTerjual = 0,
    this.labaKotor = 0,
    this.voidCount = 0,
    this.refundCount = 0,
  });

  final int omzet;
  final int totalDiterima;
  final int transaksiCount;
  final double avgTransaksi;
  final int itemTerjual;
  final int labaKotor;
  final int voidCount;
  final int refundCount;
}

class DailyStat {
  const DailyStat({
    required this.date,
    required this.omzet,
    required this.transaksiCount,
    required this.itemTerjual,
  });

  final DateTime date;
  final int omzet;
  final int transaksiCount;
  final int itemTerjual;
}

class ProductStat {
  const ProductStat({
    required this.productId,
    required this.nama,
    required this.qty,
    required this.omzet,
    required this.laba,
  });

  final String productId;
  final String nama;
  final int qty;
  final int omzet;
  final int laba;
}

class ProductStockCritical {
  const ProductStockCritical({
    required this.productId,
    required this.nama,
    required this.stok,
    required this.stokMinimum,
    required this.satuan,
  });

  final String productId;
  final String nama;
  final int stok;
  final int stokMinimum;
  final String satuan;
}

class SalesReportRow {
  const SalesReportRow({
    required this.periode,
    required this.transaksiCount,
    required this.omzet,
    required this.totalDiterima,
    required this.diskon,
    required this.pajak,
    required this.refund,
    required this.voidCount,
  });

  final DateTime periode;
  final int transaksiCount;
  final int omzet;
  final int totalDiterima;
  final int diskon;
  final int pajak;
  final int refund;
  final int voidCount;
}

class SalesReport {
  const SalesReport({
    required this.from,
    required this.to,
    required this.omzetTotal,
    required this.totalDiterima,
    required this.transaksiCount,
    required this.itemTerjual,
    required this.diskonTotal,
    required this.pajakTotal,
    required this.refundTotal,
    required this.voidCount,
    required this.rows,
  });

  final DateTime from;
  final DateTime to;
  final int omzetTotal;
  final int totalDiterima;
  final int transaksiCount;
  final int itemTerjual;
  final int diskonTotal;
  final int pajakTotal;
  final int refundTotal;
  final int voidCount;
  final List<SalesReportRow> rows;
}

class _Summary {
  const _Summary({
    required this.omzet,
    required this.diterima,
    required this.trx,
    required this.item,
    required this.hpp,
    required this.pajak,
    required this.diskon,
    required this.refund,
    required this.voidCount,
    required this.refundCount,
  });

  final int omzet;
  final int diterima;
  final int trx;
  final int item;
  final int hpp;
  final int pajak;
  final int diskon;
  final int refund;
  final int voidCount;
  final int refundCount;

  int get laba => omzet - hpp;
  double get avg => trx == 0 ? 0 : diterima / trx;
}

class _RefundAdjust {
  _RefundAdjust() : byDay = {};

  int omzet = 0;
  int total = 0;
  int hpp = 0;
  final Map<String, int> byDay;
  final Map<String, int> totalByDay = {};
}

/// Agregasi laporan. Omzet = subtotal − diskon_transaksi (sesudah diskon,
/// sebelum pajak/service); HPP memakai snapshot transaction_items.
class ReportService {
  ReportService(this._db);

  final AppDatabase _db;

  int _offsetHours(String? timezone) => switch (timezone) {
        'Asia/Jayapura' => 9,
        'Asia/Makassar' => 8,
        _ => 7,
      };

  Future<int> _storeOffset() async {
    final row = await (_db.select(_db.settings)..where((t) => t.key.equals('store.timezone')))
        .getSingleOrNull();
    return _offsetHours(row?.value);
  }

  (DateTime, DateTime) _rangeFor(DateTime from, DateTime to, int offset) {
    final start = DateTime.utc(from.year, from.month, from.day)
        .subtract(Duration(hours: offset));
    final end = DateTime.utc(to.year, to.month, to.day, 23, 59, 59, 999)
        .subtract(Duration(hours: offset));
    return (start, end);
  }

  String _dayKey(String utcIso, int offset) {
    final local = DateTime.parse(utcIso).toUtc().add(Duration(hours: offset));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  Future<DashboardToday> todaySummary({DateTime? now}) async {
    final offset = await _storeOffset();
    final date = now ?? DateTime.now();
    final (from, to) = _rangeFor(date, date, offset);
    final summary = await _summary(from, to, offset);
    return DashboardToday(
      omzet: summary.omzet,
      totalDiterima: summary.diterima,
      transaksiCount: summary.trx,
      avgTransaksi: summary.avg,
      itemTerjual: summary.item,
      labaKotor: summary.laba,
      voidCount: summary.voidCount,
      refundCount: summary.refundCount,
    );
  }

  Future<List<DailyStat>> dailyStats({required DateTime from, required DateTime to}) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final rows = await _dailyBase(start, end, offset);
    final adjust = await _refundAdjustments(start, end, offset);

    final itemRows = await _db.customSelect(
      '''
      SELECT date(datetime(substr(t.created_at, 1, 19), '$offset hours')) AS hari,
             COALESCE(SUM(ti.qty - ti.qty_refund), 0) AS item
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.status IN ('paid', 'partial_refund') AND t.deleted_at IS NULL
        AND t.created_at >= ? AND t.created_at <= ?
      GROUP BY hari
      ''',
      variables: [_iso(start), _iso(end)],
    ).get();
    final itemByDay = {
      for (final row in itemRows) row.read<String>('hari'): row.read<int>('item'),
    };

    return [
      for (final row in rows)
        DailyStat(
          date: DateTime.parse(row.read<String>('hari')),
          omzet: row.read<int>('omzet') - (adjust.byDay[row.read<String>('hari')] ?? 0),
          transaksiCount: row.read<int>('trx'),
          itemTerjual: itemByDay[row.read<String>('hari')] ?? 0,
        ),
    ];
  }

  Future<List<ProductStat>> topProducts({
    required DateTime from,
    required DateTime to,
    int limit = 5,
    String? orderBy,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final order = switch (orderBy) {
      'omzet' => 'omzet',
      'laba' => 'laba',
      _ => 'qty',
    };

    final rows = await _db.customSelect(
      '''
      SELECT ti.product_id AS product_id, p.nama AS nama,
             COALESCE(SUM(ti.qty - ti.qty_refund), 0) AS qty,
             COALESCE(SUM(ti.subtotal), 0) AS omzet,
             COALESCE(SUM(ti.subtotal - ti.harga_modal * (ti.qty - ti.qty_refund)), 0) AS laba
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      JOIN products p ON p.id = ti.product_id
      WHERE t.status IN ('paid', 'partial_refund') AND t.deleted_at IS NULL
        AND t.created_at >= ? AND t.created_at <= ?
      GROUP BY ti.product_id, p.nama
      ORDER BY $order DESC
      LIMIT ?
      ''',
      variables: [_iso(start), _iso(end), Variable.withInt(limit)],
    ).get();

    return [
      for (final row in rows)
        ProductStat(
          productId: row.read<String>('product_id'),
          nama: row.read<String>('nama'),
          qty: row.read<int>('qty'),
          omzet: row.read<int>('omzet'),
          laba: row.read<int>('laba'),
        ),
    ];
  }

  Future<List<ProductStockCritical>> lowStockProducts({int limit = 10}) async {
    final rows = await _db.customSelect(
      '''
      SELECT p.id AS id, p.nama AS nama, p.satuan AS satuan, p.stok_minimum AS stok_minimum,
             COALESCE(SUM(sm.qty), 0) AS stok
      FROM products p
      LEFT JOIN stock_movements sm ON sm.product_id = p.id
      WHERE p.track_stock = 1 AND p.is_active = 1 AND p.deleted_at IS NULL
      GROUP BY p.id, p.nama, p.satuan, p.stok_minimum
      HAVING stok <= p.stok_minimum
      ORDER BY stok ASC
      LIMIT ?
      ''',
      variables: [Variable.withInt(limit)],
    ).get();

    return [
      for (final row in rows)
        ProductStockCritical(
          productId: row.read<String>('id'),
          nama: row.read<String>('nama'),
          stok: row.read<int>('stok'),
          stokMinimum: row.read<int>('stok_minimum'),
          satuan: row.read<String>('satuan'),
        ),
    ];
  }

  Future<SalesReport> salesReport({
    required DateTime from,
    required DateTime to,
    String? kasirId,
    String? metodeBayar,
    String? sumberOrder,
    String? groupBy,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final summary = await _summary(
      start,
      end,
      offset,
      kasirId: kasirId,
      metodeBayar: metodeBayar,
      sumberOrder: sumberOrder,
    );
    final daily = await _dailyBase(
      start,
      end,
      offset,
      kasirId: kasirId,
      metodeBayar: metodeBayar,
      sumberOrder: sumberOrder,
    );
    final adjust = await _refundAdjustments(
      start,
      end,
      offset,
      kasirId: kasirId,
      metodeBayar: metodeBayar,
      sumberOrder: sumberOrder,
    );
    final voidByDay = await _voidByDay(
      start,
      end,
      offset,
      kasirId: kasirId,
      metodeBayar: metodeBayar,
      sumberOrder: sumberOrder,
    );

    final rows = [
      for (final row in daily)
        SalesReportRow(
          periode: DateTime.parse(row.read<String>('hari')),
          transaksiCount: row.read<int>('trx'),
          omzet: row.read<int>('omzet') - (adjust.byDay[row.read<String>('hari')] ?? 0),
          totalDiterima: row.read<int>('diterima') - (adjust.totalByDay[row.read<String>('hari')] ?? 0),
          diskon: row.read<int>('diskon'),
          pajak: row.read<int>('pajak'),
          refund: adjust.totalByDay[row.read<String>('hari')] ?? 0,
          voidCount: voidByDay[row.read<String>('hari')] ?? 0,
        ),
    ];

    final grouped = _groupRows(rows, groupBy ?? 'hari');

    return SalesReport(
      from: from,
      to: to,
      omzetTotal: summary.omzet,
      totalDiterima: summary.diterima,
      transaksiCount: summary.trx,
      itemTerjual: summary.item,
      diskonTotal: summary.diskon,
      pajakTotal: summary.pajak,
      refundTotal: summary.refund,
      voidCount: summary.voidCount,
      rows: grouped,
    );
  }

  List<SalesReportRow> _groupRows(List<SalesReportRow> rows, String groupBy) {
    if (groupBy == 'hari') {
      return rows;
    }
    final map = <String, List<SalesReportRow>>{};
    for (final row in rows) {
      final date = row.periode;
      final key = groupBy == 'minggu'
          ? date.subtract(Duration(days: date.weekday - 1)).toIso8601String().substring(0, 10)
          : '${date.year}-${date.month.toString().padLeft(2, '0')}';
      map.putIfAbsent(key, () => []).add(row);
    }
    final result = <SalesReportRow>[];
    for (final entry in map.entries) {
      final list = entry.value;
      final periode = groupBy == 'minggu'
          ? DateTime.parse(entry.key)
          : DateTime(int.parse(entry.key.split('-')[0]), int.parse(entry.key.split('-')[1]));
      result.add(
        SalesReportRow(
          periode: periode,
          transaksiCount: list.fold(0, (s, r) => s + r.transaksiCount),
          omzet: list.fold(0, (s, r) => s + r.omzet),
          totalDiterima: list.fold(0, (s, r) => s + r.totalDiterima),
          diskon: list.fold(0, (s, r) => s + r.diskon),
          pajak: list.fold(0, (s, r) => s + r.pajak),
          refund: list.fold(0, (s, r) => s + r.refund),
          voidCount: list.fold(0, (s, r) => s + r.voidCount),
        ),
      );
    }
    result.sort((a, b) => a.periode.compareTo(b.periode));
    return result;
  }

  Future<List<QueryRow>> _dailyBase(
    DateTime start,
    DateTime end,
    int offset, {
    String? kasirId,
    String? metodeBayar,
    String? sumberOrder,
  }) {
    final filters = <String>[
      "status IN ('paid', 'partial_refund')",
      'deleted_at IS NULL',
      'created_at >= ?',
      'created_at <= ?',
    ];
    final vars = <Variable>[_iso(start), _iso(end)];
    if (kasirId != null) {
      filters.add('kasir_id = ?');
      vars.add(Variable.withString(kasirId));
    }
    if (metodeBayar != null) {
      filters.add('metode_bayar = ?');
      vars.add(Variable.withString(metodeBayar));
    }
    if (sumberOrder != null) {
      filters.add('sumber_order = ?');
      vars.add(Variable.withString(sumberOrder));
    }

    return _db.customSelect(
      '''
      SELECT date(datetime(substr(created_at, 1, 19), '$offset hours')) AS hari,
             COALESCE(SUM(subtotal - diskon_transaksi), 0) AS omzet,
             COALESCE(SUM(total), 0) AS diterima,
             COUNT(*) AS trx,
             COALESCE(SUM(diskon_transaksi), 0) AS diskon,
             COALESCE(SUM(pajak), 0) AS pajak
      FROM transactions
      WHERE ${filters.join(' AND ')}
      GROUP BY hari
      ORDER BY hari
      ''',
      variables: vars,
    ).get();
  }

  Future<Map<String, int>> _voidByDay(
    DateTime start,
    DateTime end,
    int offset, {
    String? kasirId,
    String? metodeBayar,
    String? sumberOrder,
  }) async {
    final filters = <String>[
      "status = 'void'",
      'deleted_at IS NULL',
      'created_at >= ?',
      'created_at <= ?',
    ];
    final vars = <Variable>[_iso(start), _iso(end)];
    if (kasirId != null) {
      filters.add('kasir_id = ?');
      vars.add(Variable.withString(kasirId));
    }
    if (metodeBayar != null) {
      filters.add('metode_bayar = ?');
      vars.add(Variable.withString(metodeBayar));
    }
    if (sumberOrder != null) {
      filters.add('sumber_order = ?');
      vars.add(Variable.withString(sumberOrder));
    }

    final rows = await _db.customSelect(
      '''
      SELECT date(datetime(substr(created_at, 1, 19), '$offset hours')) AS hari, COUNT(*) AS n
      FROM transactions
      WHERE ${filters.join(' AND ')}
      GROUP BY hari
      ''',
      variables: vars,
    ).get();
    return {for (final row in rows) row.read<String>('hari'): row.read<int>('n')};
  }

  Future<_RefundAdjust> _refundAdjustments(
    DateTime start,
    DateTime end,
    int offset, {
    String? kasirId,
    String? metodeBayar,
    String? sumberOrder,
  }) async {
    var condition = _db.transactions.status.equals('partial_refund') &
        _db.transactions.createdAt.isBiggerOrEqualValue(start.toUtc().toIso8601String()) &
        _db.transactions.createdAt.isSmallerOrEqualValue(end.toUtc().toIso8601String());
    if (kasirId != null) {
      condition = condition & _db.transactions.kasirId.equals(kasirId);
    }
    if (metodeBayar != null) {
      condition = condition & _db.transactions.metodeBayar.equals(metodeBayar);
    }
    if (sumberOrder != null) {
      condition = condition & _db.transactions.sumberOrder.equals(sumberOrder);
    }

    final query = _db.select(_db.refunds).join([
      innerJoin(_db.transactions, _db.transactions.id.equalsExp(_db.refunds.transactionId)),
    ])
      ..where(condition);

    final rows = await query.get();
    final adjust = _RefundAdjust();
    if (rows.isEmpty) {
      return adjust;
    }

    final txIds = rows.map((r) => r.readTable(_db.transactions).id).toSet();
    final items = await (_db.select(_db.transactionItems)
          ..where((t) => t.transactionId.isIn(txIds.toList())))
        .get();
    final itemById = {for (final item in items) item.id: item};

    for (final row in rows) {
      final tx = row.readTable(_db.transactions);
      final refund = row.readTable(_db.refunds);
      final day = _dayKey(tx.createdAt, offset);

      adjust.total += refund.totalRefund;
      adjust.totalByDay[day] = (adjust.totalByDay[day] ?? 0) + refund.totalRefund;

      try {
        for (final entry in jsonDecode(refund.detail) as List) {
          final map = entry as Map<String, dynamic>;
          final item = itemById[map['transaction_item_id']];
          if (item == null) continue;
          final qty = (map['qty'] as num).toInt();
          final nilai = item.subtotal * qty ~/ item.qty;
          final alokasiDiskon = tx.subtotal == 0 ? 0 : tx.diskonTransaksi * nilai ~/ tx.subtotal;
          final net = nilai - alokasiDiskon;
          adjust.omzet += net;
          adjust.byDay[day] = (adjust.byDay[day] ?? 0) + net;
          if (refund.terimaBarang) {
            adjust.hpp += (map['harga_modal'] as num).toInt() * qty;
          }
        }
      } catch (_) {
        // Detail refund tidak valid: abaikan penyesuaian.
      }
    }
    return adjust;
  }

  Future<_Summary> _summary(
    DateTime start,
    DateTime end,
    int offset, {
    String? kasirId,
    String? metodeBayar,
    String? sumberOrder,
  }) async {
    final filters = <String>[
      "status IN ('paid', 'partial_refund')",
      'deleted_at IS NULL',
      'created_at >= ?',
      'created_at <= ?',
    ];
    final vars = <Variable>[_iso(start), _iso(end)];
    if (kasirId != null) {
      filters.add('kasir_id = ?');
      vars.add(Variable.withString(kasirId));
    }
    if (metodeBayar != null) {
      filters.add('metode_bayar = ?');
      vars.add(Variable.withString(metodeBayar));
    }
    if (sumberOrder != null) {
      filters.add('sumber_order = ?');
      vars.add(Variable.withString(sumberOrder));
    }

    final base = await _db.customSelect(
      '''
      SELECT COALESCE(SUM(subtotal - diskon_transaksi), 0) AS omzet,
             COALESCE(SUM(total), 0) AS diterima,
             COUNT(*) AS trx,
             COALESCE(SUM(pajak), 0) AS pajak,
             COALESCE(SUM(diskon_transaksi), 0) AS diskon
      FROM transactions
      WHERE ${filters.join(' AND ')}
      ''',
      variables: vars,
    ).getSingle();

    final itemFilters = <String>[
      "t.status IN ('paid', 'partial_refund')",
      't.deleted_at IS NULL',
      't.created_at >= ?',
      't.created_at <= ?',
    ];
    final itemVars = <Variable>[_iso(start), _iso(end)];
    if (kasirId != null) {
      itemFilters.add('t.kasir_id = ?');
      itemVars.add(Variable.withString(kasirId));
    }
    if (metodeBayar != null) {
      itemFilters.add('t.metode_bayar = ?');
      itemVars.add(Variable.withString(metodeBayar));
    }
    if (sumberOrder != null) {
      itemFilters.add('t.sumber_order = ?');
      itemVars.add(Variable.withString(sumberOrder));
    }

    final items = await _db.customSelect(
      '''
      SELECT COALESCE(SUM(ti.qty - ti.qty_refund), 0) AS item,
             COALESCE(SUM(ti.harga_modal * ti.qty), 0) AS hpp
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE ${itemFilters.join(' AND ')}
      ''',
      variables: itemVars,
    ).getSingle();

    final adjust = await _refundAdjustments(
      start,
      end,
      offset,
      kasirId: kasirId,
      metodeBayar: metodeBayar,
      sumberOrder: sumberOrder,
    );
    final voidRow = await _db.customSelect(
      "SELECT COUNT(*) AS n FROM transactions WHERE status = 'void' AND deleted_at IS NULL AND created_at >= ? AND created_at <= ?",
      variables: [_iso(start), _iso(end)],
    ).getSingle();
    final refundRow = await _db.customSelect(
      "SELECT COUNT(*) AS n FROM transactions WHERE status IN ('refund', 'partial_refund') AND deleted_at IS NULL AND created_at >= ? AND created_at <= ?",
      variables: [_iso(start), _iso(end)],
    ).getSingle();

    return _Summary(
      omzet: base.read<int>('omzet') - adjust.omzet,
      diterima: base.read<int>('diterima') - adjust.total,
      trx: base.read<int>('trx'),
      item: items.read<int>('item'),
      hpp: items.read<int>('hpp') - adjust.hpp,
      pajak: base.read<int>('pajak'),
      diskon: base.read<int>('diskon'),
      refund: adjust.total,
      voidCount: voidRow.read<int>('n'),
      refundCount: refundRow.read<int>('n'),
    );
  }

  Variable<String> _iso(DateTime dt) => Variable.withString(dt.toUtc().toIso8601String());
}
