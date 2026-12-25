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

class TaxRow {
  const TaxRow({
    required this.periode,
    required this.transaksi,
    required this.dpp,
    required this.pajak,
  });

  final DateTime periode;
  final int transaksi;
  final int dpp;
  final int pajak;

  double get rate => dpp == 0 ? 0 : pajak * 100 / dpp;
}

class TaxReport {
  const TaxReport({
    required this.dppTotal,
    required this.pajakTotal,
    required this.transaksiCount,
    required this.effectiveRate,
    required this.rows,
    this.from,
    this.to,
  });

  final int dppTotal;
  final int pajakTotal;
  final int transaksiCount;
  final double effectiveRate;
  final List<TaxRow> rows;
  final DateTime? from;
  final DateTime? to;
}

class DeadStockProduct {
  const DeadStockProduct({
    required this.productId,
    required this.nama,
    required this.sku,
    required this.satuan,
    required this.stok,
    required this.hargaModal,
    required this.nilaiStok,
  });

  final String productId;
  final String nama;
  final String sku;
  final String satuan;
  final int stok;
  final int hargaModal;
  final int nilaiStok;
}

class ProductReport {
  const ProductReport({
    required this.topProducts,
    required this.deadStock,
    required this.productTerjualCount,
    required this.deadStockCount,
    required this.deadStockValue,
    this.from,
    this.to,
  });

  final List<ProductStat> topProducts;
  final List<DeadStockProduct> deadStock;
  final int productTerjualCount;
  final int deadStockCount;
  final int deadStockValue;
  final DateTime? from;
  final DateTime? to;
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

class ProfitRow {
  const ProfitRow({required this.periode, required this.omzet, required this.hpp});

  final DateTime periode;
  final int omzet;
  final int hpp;

  int get laba => omzet - hpp;
  double get margin => omzet == 0 ? 0 : laba * 100 / omzet;
}

class ProfitReport {
  const ProfitReport({
    required this.omzet,
    required this.hpp,
    required this.labaKotor,
    required this.margin,
    required this.rows,
  });

  final int omzet;
  final int hpp;
  final int labaKotor;
  final double margin;
  final List<ProfitRow> rows;
}

class StockProductRow {
  const StockProductRow({
    required this.productId,
    required this.nama,
    required this.satuan,
    required this.stok,
    required this.hargaModal,
    required this.isCritical,
  });

  final String productId;
  final String nama;
  final String satuan;
  final int stok;
  final int hargaModal;
  final bool isCritical;

  int get nilaiStok => stok * hargaModal;
}

class StockMovementRow {
  const StockMovementRow({
    required this.tanggal,
    required this.productNama,
    required this.tipe,
    required this.qty,
    required this.qtySesudah,
    this.referensi,
  });

  final DateTime tanggal;
  final String productNama;
  final String tipe;
  final int qty;
  final int qtySesudah;
  final String? referensi;
}

class StockReport {
  const StockReport({
    required this.nilaiStokTotal,
    required this.products,
    required this.movements,
  });

  final int nilaiStokTotal;
  final List<StockProductRow> products;
  final List<StockMovementRow> movements;
}

class CashShiftRow {
  const CashShiftRow({
    required this.shiftId,
    required this.kasirNama,
    required this.dibukaAt,
    required this.ditutupAt,
    required this.kasAwal,
    required this.kasSistem,
    required this.kasAkhir,
    required this.selisih,
    required this.totalTunai,
    required this.totalNonTunai,
    required this.isOpen,
  });

  final String shiftId;
  final String kasirNama;
  final DateTime dibukaAt;
  final DateTime ditutupAt;
  final int kasAwal;
  final int kasSistem;
  final int kasAkhir;
  final int selisih;
  final int totalTunai;
  final int totalNonTunai;
  final bool isOpen;
}

class CashReport {
  const CashReport({required this.shifts, required this.totalSelisih});

  final List<CashShiftRow> shifts;
  final int totalSelisih;
}

class CashierStat {
  const CashierStat({
    required this.kasirId,
    required this.nama,
    required this.transaksi,
    required this.omzet,
    required this.totalDiterima,
    required this.voidCount,
    required this.refund,
  });

  final String kasirId;
  final String nama;
  final int transaksi;
  final int omzet;
  final int totalDiterima;
  final int voidCount;
  final int refund;
}

class PaymentMethodStat {
  const PaymentMethodStat({
    required this.metode,
    required this.transaksi,
    required this.total,
    required this.jumlah,
  });

  final String metode;
  final int transaksi;
  final int total;
  final int jumlah;
}

class CategoryStat {
  const CategoryStat({
    required this.categoryId,
    required this.nama,
    required this.qty,
    required this.omzet,
    required this.hpp,
  });

  final String? categoryId;
  final String nama;
  final int qty;
  final int omzet;
  final int hpp;

  int get laba => omzet - hpp;
}

class HourStat {
  const HourStat({
    required this.jam,
    required this.transaksi,
    required this.omzet,
    required this.item,
  });

  final int jam;
  final int transaksi;
  final int omzet;
  final int item;
}

class _Summary {
  const _Summary({    required this.omzet,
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
  final Map<String, int> hppByDay = {};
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
    String? categoryId,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final order = switch (orderBy) {
      'omzet' => 'omzet',
      'laba' => 'laba',
      _ => 'qty',
    };
    final categoryFilter = categoryId == null ? '' : 'AND p.category_id = ?';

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
        AND t.created_at >= ? AND t.created_at <= ? $categoryFilter
      GROUP BY ti.product_id, p.nama
      ORDER BY $order DESC
      LIMIT ?
      ''',
      variables: [
        _iso(start),
        _iso(end),
        if (categoryId != null) Variable.withString(categoryId),
        Variable.withInt(limit),
      ],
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

  Future<ProductReport> productReport({
    required DateTime from,
    required DateTime to,
    String? categoryId,
    int topLimit = 20,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final top = await topProducts(
      from: from,
      to: to,
      limit: topLimit,
      categoryId: categoryId,
    );

    final categoryFilter = categoryId == null ? '' : 'AND p.category_id = ?';
    final deadRows = await _db.customSelect(
      '''
      SELECT p.id AS product_id, p.nama AS nama, p.sku AS sku, p.satuan AS satuan,
             p.harga_modal AS harga_modal, COALESCE(SUM(sm.qty), 0) AS stok
      FROM products p
      LEFT JOIN stock_movements sm ON sm.product_id = p.id
      WHERE p.deleted_at IS NULL
        AND p.is_active = 1
        AND p.tipe != 'bahan'
        AND p.is_bahan_baku = 0
        $categoryFilter
        AND p.id NOT IN (
          SELECT DISTINCT ti.product_id FROM transaction_items ti
          JOIN transactions t ON t.id = ti.transaction_id
          WHERE t.created_at >= ? AND t.created_at <= ?
            AND t.status IN ('paid', 'partial_refund')
            AND t.deleted_at IS NULL
        )
      GROUP BY p.id, p.nama, p.sku, p.satuan, p.harga_modal
      ORDER BY p.nama
      ''',
      variables: [
        if (categoryId != null) Variable.withString(categoryId),
        _iso(start),
        _iso(end),
      ],
    ).get();

    final deadStock = [
      for (final row in deadRows)
        DeadStockProduct(
          productId: row.read<String>('product_id'),
          nama: row.read<String>('nama'),
          sku: row.read<String>('sku'),
          satuan: row.read<String>('satuan'),
          stok: row.read<int>('stok'),
          hargaModal: row.read<int>('harga_modal'),
          nilaiStok: row.read<int>('stok') * row.read<int>('harga_modal'),
        ),
    ];

    final soldRows = await _db.customSelect(
      '''
      SELECT ti.product_id AS product_id
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      JOIN products p ON p.id = ti.product_id
      WHERE t.status IN ('paid', 'partial_refund') AND t.deleted_at IS NULL
        AND t.created_at >= ? AND t.created_at <= ? $categoryFilter
      GROUP BY ti.product_id
      HAVING SUM(ti.qty - ti.qty_refund) > 0
      ''',
      variables: [
        _iso(start),
        _iso(end),
        if (categoryId != null) Variable.withString(categoryId),
      ],
    ).get();

    return ProductReport(
      topProducts: top,
      deadStock: deadStock,
      productTerjualCount: soldRows.length,
      deadStockCount: deadStock.length,
      deadStockValue: deadStock.fold(0, (sum, product) => sum + product.nilaiStok),
      from: from,
      to: to,
    );
  }

  Future<String> _taxType() async {
    final row = await (_db.select(_db.settings)..where((t) => t.key.equals('taxes.tipe')))
        .getSingleOrNull();
    return row?.value == 'inclusive' ? 'inclusive' : 'exclusive';
  }

  Future<TaxReport> taxReport({
    required DateTime from,
    required DateTime to,
    String? groupBy,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final tipe = await _taxType();
    final inclusive = tipe == 'inclusive';

    final rows = await _db.customSelect(
      '''
      SELECT date(datetime(substr(created_at, 1, 19), '$offset hours')) AS hari,
             COUNT(*) AS trx,
             COALESCE(SUM(subtotal - diskon_transaksi - CASE WHEN ? = 1 THEN pajak ELSE 0 END), 0) AS dpp,
             COALESCE(SUM(pajak), 0) AS pajak
      FROM transactions
      WHERE status IN ('paid', 'partial_refund')
        AND deleted_at IS NULL
        AND created_at >= ? AND created_at <= ?
      GROUP BY hari
      ORDER BY hari
      ''',
      variables: [
        Variable.withInt(inclusive ? 1 : 0),
        _iso(start),
        _iso(end),
      ],
    ).get();

    final daily = [
      for (final row in rows)
        TaxRow(
          periode: DateTime.parse(row.read<String>('hari')),
          transaksi: row.read<int>('trx'),
          dpp: row.read<int>('dpp'),
          pajak: row.read<int>('pajak'),
        ),
    ];
    final grouped = _groupTaxRows(daily, groupBy ?? 'hari');
    final dppTotal = grouped.fold(0, (sum, row) => sum + row.dpp);
    final pajakTotal = grouped.fold(0, (sum, row) => sum + row.pajak);
    final transaksiCount = grouped.fold(0, (sum, row) => sum + row.transaksi);

    return TaxReport(
      dppTotal: dppTotal,
      pajakTotal: pajakTotal,
      transaksiCount: transaksiCount,
      effectiveRate: dppTotal == 0 ? 0 : pajakTotal * 100 / dppTotal,
      rows: grouped,
      from: from,
      to: to,
    );
  }

  List<TaxRow> _groupTaxRows(List<TaxRow> rows, String groupBy) {
    if (groupBy == 'hari') {
      return rows;
    }
    final map = <String, List<TaxRow>>{};
    for (final row in rows) {
      final date = row.periode;
      final key = groupBy == 'minggu'
          ? date.subtract(Duration(days: date.weekday - 1)).toIso8601String().substring(0, 10)
          : '${date.year}-${date.month.toString().padLeft(2, '0')}';
      map.putIfAbsent(key, () => []).add(row);
    }
    final result = <TaxRow>[];
    for (final entry in map.entries) {
      final list = entry.value;
      final periode = groupBy == 'minggu'
          ? DateTime.parse(entry.key)
          : DateTime(int.parse(entry.key.split('-')[0]), int.parse(entry.key.split('-')[1]));
      result.add(
        TaxRow(
          periode: periode,
          transaksi: list.fold(0, (s, r) => s + r.transaksi),
          dpp: list.fold(0, (s, r) => s + r.dpp),
          pajak: list.fold(0, (s, r) => s + r.pajak),
        ),
      );
    }
    result.sort((a, b) => a.periode.compareTo(b.periode));
    return result;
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

  Future<ProfitReport> profitReport({
    required DateTime from,
    required DateTime to,
    String? kasirId,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final summary = await _summary(start, end, offset, kasirId: kasirId);
    final daily = await _dailyBase(start, end, offset, kasirId: kasirId);
    final hppByDay = await _hppByDay(start, end, offset, kasirId: kasirId);
    final adjust = await _refundAdjustments(start, end, offset, kasirId: kasirId);

    final rows = [
      for (final row in daily)
        ProfitRow(
          periode: DateTime.parse(row.read<String>('hari')),
          omzet: row.read<int>('omzet') - (adjust.byDay[row.read<String>('hari')] ?? 0),
          hpp: (hppByDay[row.read<String>('hari')] ?? 0) -
              (adjust.hppByDay[row.read<String>('hari')] ?? 0),
        ),
    ];

    return ProfitReport(
      omzet: summary.omzet,
      hpp: summary.hpp,
      labaKotor: summary.laba,
      margin: summary.omzet == 0 ? 0 : summary.laba * 100 / summary.omzet,
      rows: rows,
    );
  }

  Future<Map<String, int>> _hppByDay(
    DateTime start,
    DateTime end,
    int offset, {
    String? kasirId,
  }) async {
    final filters = <String>[
      "t.status IN ('paid', 'partial_refund')",
      't.deleted_at IS NULL',
      't.created_at >= ?',
      't.created_at <= ?',
    ];
    final vars = <Variable>[_iso(start), _iso(end)];
    if (kasirId != null) {
      filters.add('t.kasir_id = ?');
      vars.add(Variable.withString(kasirId));
    }
    final rows = await _db.customSelect(
      '''
      SELECT date(datetime(substr(t.created_at, 1, 19), '$offset hours')) AS hari,
             COALESCE(SUM(ti.harga_modal * ti.qty), 0) AS v
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE ${filters.join(' AND ')}
      GROUP BY hari
      ''',
      variables: vars,
    ).get();
    return {for (final row in rows) row.read<String>('hari'): row.read<int>('v')};
  }

  Future<StockReport> stockReport({
    required DateTime from,
    required DateTime to,
    String? categoryId,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final categoryFilter = categoryId == null ? '' : 'AND p.category_id = ?';

    final productRows = await _db.customSelect(
      '''
      SELECT p.id AS id, p.nama AS nama, p.satuan AS satuan, p.harga_modal AS harga_modal,
             p.stok_minimum AS stok_minimum, COALESCE(SUM(sm.qty), 0) AS stok
      FROM products p
      LEFT JOIN stock_movements sm ON sm.product_id = p.id
      WHERE p.track_stock = 1 AND p.is_active = 1 AND p.deleted_at IS NULL $categoryFilter
      GROUP BY p.id, p.nama, p.satuan, p.harga_modal, p.stok_minimum
      ORDER BY p.nama
      ''',
      variables: [if (categoryId != null) Variable.withString(categoryId)],
    ).get();

    final products = [
      for (final row in productRows)
        StockProductRow(
          productId: row.read<String>('id'),
          nama: row.read<String>('nama'),
          satuan: row.read<String>('satuan'),
          stok: row.read<int>('stok'),
          hargaModal: row.read<int>('harga_modal'),
          isCritical: row.read<int>('stok') <= row.read<int>('stok_minimum'),
        ),
    ];

    final movementRows = await _db.customSelect(
      '''
      SELECT sm.created_at AS created_at, p.nama AS nama, sm.tipe AS tipe, sm.qty AS qty,
             sm.qty_sesudah AS qty_sesudah, sm.referensi_tipe AS referensi_tipe,
             sm.referensi_id AS referensi_id
      FROM stock_movements sm
      JOIN products p ON p.id = sm.product_id
      WHERE sm.created_at >= ? AND sm.created_at <= ? $categoryFilter
      ORDER BY sm.created_at DESC
      ''',
      variables: [
        _iso(start),
        _iso(end),
        if (categoryId != null) Variable.withString(categoryId),
      ],
    ).get();

    return StockReport(
      nilaiStokTotal: products.fold(0, (sum, product) => sum + product.nilaiStok),
      products: products,
      movements: [
        for (final row in movementRows)
          StockMovementRow(
            tanggal: DateTime.parse(row.read<String>('created_at')),
            productNama: row.read<String>('nama'),
            tipe: row.read<String>('tipe'),
            qty: row.read<int>('qty'),
            qtySesudah: row.read<int>('qty_sesudah'),
            referensi: row.read<String?>('referensi_tipe') == null
                ? null
                : '${row.read<String?>('referensi_tipe')}:${row.read<String?>('referensi_id') ?? ''}',
          ),
      ],
    );
  }

  Future<CashReport> cashReport({required DateTime from, required DateTime to}) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final rows = await (_db.select(_db.shifts).join([
      innerJoin(_db.users, _db.users.id.equalsExp(_db.shifts.kasirId)),
    ])
          ..where(_db.shifts.dibukaAt.isBiggerOrEqualValue(start.toUtc().toIso8601String()) &
              _db.shifts.dibukaAt.isSmallerOrEqualValue(end.toUtc().toIso8601String()))
          ..orderBy([OrderingTerm.desc(_db.shifts.dibukaAt)]))
        .get();

    final shifts = <CashShiftRow>[];
    var totalSelisih = 0;
    for (final row in rows) {
      final shift = row.readTable(_db.shifts);
      final user = row.readTable(_db.users);

      final tunai = await _scalar(
        "SELECT COALESCE(SUM(p.jumlah), 0) AS v FROM payments p JOIN transactions t ON t.id = p.transaction_id WHERE t.shift_id = ? AND p.metode = 'tunai' AND p.status = 'sukses' AND t.status IN ('paid', 'partial_refund')",
        [Variable.withString(shift.id)],
      );
      final nonTunai = await _scalar(
        "SELECT COALESCE(SUM(p.jumlah), 0) AS v FROM payments p JOIN transactions t ON t.id = p.transaction_id WHERE t.shift_id = ? AND p.metode <> 'tunai' AND p.status = 'sukses' AND t.status IN ('paid', 'partial_refund')",
        [Variable.withString(shift.id)],
      );
      final refund = await _scalar(
        "SELECT COALESCE(SUM(r.total_refund), 0) AS v FROM refunds r JOIN transactions t ON t.id = r.transaction_id WHERE t.shift_id = ? AND r.metode = 'tunai'",
        [Variable.withString(shift.id)],
      );
      final cashIn = await _scalar(
        "SELECT COALESCE(SUM(jumlah), 0) AS v FROM cash_movements WHERE shift_id = ? AND tipe = 'masuk'",
        [Variable.withString(shift.id)],
      );
      final cashOut = await _scalar(
        "SELECT COALESCE(SUM(jumlah), 0) AS v FROM cash_movements WHERE shift_id = ? AND tipe IN ('keluar', 'setor')",
        [Variable.withString(shift.id)],
      );

      final kasSistem = shift.kasSistem ?? (shift.kasAwal + tunai - refund + cashIn - cashOut);
      final kasAkhir = shift.kasAkhir ?? 0;
      final selisih = shift.selisih ?? (kasAkhir - kasSistem);
      totalSelisih += selisih;

      shifts.add(
        CashShiftRow(
          shiftId: shift.id,
          kasirNama: user.nama,
          dibukaAt: DateTime.parse(shift.dibukaAt),
          ditutupAt: shift.ditutupAt == null ? DateTime.now() : DateTime.parse(shift.ditutupAt!),
          kasAwal: shift.kasAwal,
          kasSistem: kasSistem,
          kasAkhir: kasAkhir,
          selisih: selisih,
          totalTunai: tunai,
          totalNonTunai: nonTunai,
          isOpen: shift.status == 'open',
        ),
      );
    }

    return CashReport(shifts: shifts, totalSelisih: totalSelisih);
  }

  Future<int> _scalar(String sql, List<Variable> vars) async {
    final row = await _db.customSelect(sql, variables: vars).getSingle();
    return row.read<int>('v');
  }

  Future<List<CashierStat>> byCashier({required DateTime from, required DateTime to}) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final rows = await _db.customSelect(
      '''
      SELECT t.kasir_id AS kasir_id, COALESCE(u.nama, '-') AS nama,
             SUM(CASE WHEN t.status IN ('paid', 'partial_refund') THEN 1 ELSE 0 END) AS trx,
             COALESCE(SUM(CASE WHEN t.status IN ('paid', 'partial_refund') THEN t.subtotal - t.diskon_transaksi ELSE 0 END), 0) AS omzet,
             COALESCE(SUM(CASE WHEN t.status IN ('paid', 'partial_refund') THEN t.total ELSE 0 END), 0) AS diterima,
             SUM(CASE WHEN t.status = 'void' THEN 1 ELSE 0 END) AS void_n,
             SUM(CASE WHEN t.status IN ('refund', 'partial_refund') THEN 1 ELSE 0 END) AS refund_n
      FROM transactions t
      LEFT JOIN users u ON u.id = t.kasir_id
      WHERE t.deleted_at IS NULL AND t.created_at >= ? AND t.created_at <= ?
      GROUP BY t.kasir_id, u.nama
      ORDER BY omzet DESC
      ''',
      variables: [_iso(start), _iso(end)],
    ).get();

    return [
      for (final row in rows)
        CashierStat(
          kasirId: row.read<String>('kasir_id'),
          nama: row.read<String>('nama'),
          transaksi: row.read<int>('trx'),
          omzet: row.read<int>('omzet'),
          totalDiterima: row.read<int>('diterima'),
          voidCount: row.read<int>('void_n'),
          refund: row.read<int>('refund_n'),
        ),
    ];
  }

  Future<List<PaymentMethodStat>> byPaymentMethod({
    required DateTime from,
    required DateTime to,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final rows = await _db.customSelect(
      '''
      SELECT p.metode AS metode, COUNT(DISTINCT p.transaction_id) AS trx,
             COALESCE(SUM(p.jumlah), 0) AS total, COUNT(*) AS jumlah
      FROM payments p
      JOIN transactions t ON t.id = p.transaction_id
      WHERE t.status IN ('paid', 'partial_refund') AND t.deleted_at IS NULL
        AND p.status = 'sukses' AND t.created_at >= ? AND t.created_at <= ?
      GROUP BY p.metode
      ORDER BY total DESC
      ''',
      variables: [_iso(start), _iso(end)],
    ).get();

    return [
      for (final row in rows)
        PaymentMethodStat(
          metode: row.read<String>('metode'),
          transaksi: row.read<int>('trx'),
          total: row.read<int>('total'),
          jumlah: row.read<int>('jumlah'),
        ),
    ];
  }

  Future<List<CategoryStat>> byCategory({
    required DateTime from,
    required DateTime to,
  }) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);
    final rows = await _db.customSelect(
      '''
      SELECT p.category_id AS category_id, COALESCE(c.nama, 'Tanpa Kategori') AS nama,
             COALESCE(SUM(ti.qty - ti.qty_refund), 0) AS qty,
             COALESCE(SUM(ti.subtotal), 0) AS omzet,
             COALESCE(SUM(ti.harga_modal * ti.qty), 0) AS hpp
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      JOIN products p ON p.id = ti.product_id
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE t.status IN ('paid', 'partial_refund') AND t.deleted_at IS NULL
        AND t.created_at >= ? AND t.created_at <= ?
      GROUP BY p.category_id, c.nama
      ORDER BY omzet DESC
      ''',
      variables: [_iso(start), _iso(end)],
    ).get();

    return [
      for (final row in rows)
        CategoryStat(
          categoryId: row.read<String?>('category_id'),
          nama: row.read<String>('nama'),
          qty: row.read<int>('qty'),
          omzet: row.read<int>('omzet'),
          hpp: row.read<int>('hpp'),
        ),
    ];
  }

  Future<List<HourStat>> byHour({required DateTime from, required DateTime to}) async {
    final offset = await _storeOffset();
    final (start, end) = _rangeFor(from, to, offset);

    final txRows = await _db.customSelect(
      '''
      SELECT CAST(strftime('%H', datetime(substr(created_at, 1, 19), '$offset hours')) AS INTEGER) AS jam,
             COUNT(*) AS trx, COALESCE(SUM(subtotal - diskon_transaksi), 0) AS omzet
      FROM transactions
      WHERE status IN ('paid', 'partial_refund') AND deleted_at IS NULL
        AND created_at >= ? AND created_at <= ?
      GROUP BY jam
      ''',
      variables: [_iso(start), _iso(end)],
    ).get();
    final itemRows = await _db.customSelect(
      '''
      SELECT CAST(strftime('%H', datetime(substr(t.created_at, 1, 19), '$offset hours')) AS INTEGER) AS jam,
             COALESCE(SUM(ti.qty - ti.qty_refund), 0) AS item
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.status IN ('paid', 'partial_refund') AND t.deleted_at IS NULL
        AND t.created_at >= ? AND t.created_at <= ?
      GROUP BY jam
      ''',
      variables: [_iso(start), _iso(end)],
    ).get();

    final trx = {for (final row in txRows) row.read<int>('jam'): row.read<int>('trx')};
    final omzet = {for (final row in txRows) row.read<int>('jam'): row.read<int>('omzet')};
    final itemMap = {for (final row in itemRows) row.read<int>('jam'): row.read<int>('item')};

    return [
      for (var jam = 0; jam < 24; jam++)
        HourStat(
          jam: jam,
          transaksi: trx[jam] ?? 0,
          omzet: omzet[jam] ?? 0,
          item: itemMap[jam] ?? 0,
        ),
    ];
  }

  List<SalesReportRow> _groupRows(List<SalesReportRow> rows, String groupBy) {    if (groupBy == 'hari') {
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
            final hpp = (map['harga_modal'] as num).toInt() * qty;
            adjust.hpp += hpp;
            adjust.hppByDay[day] = (adjust.hppByDay[day] ?? 0) + hpp;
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
