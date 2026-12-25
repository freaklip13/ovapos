import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/report_service.dart';
import 'report_export_helper.dart';
import 'widgets/report_filter_bar.dart';
import 'widgets/report_period.dart';
import 'widgets/report_table.dart';
import 'widgets/summary_card.dart';

class StockReportPage extends ConsumerStatefulWidget {
  const StockReportPage({super.key});

  @override
  ConsumerState<StockReportPage> createState() => _StockReportPageState();
}

class _StockReportPageState extends ConsumerState<StockReportPage> {
  ReportPreset _preset = ReportPreset.last30Days;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.last30Days);
  String? _categoryId;
  List<Category> _categories = const [];
  StockReport? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _load();
  }

  Future<void> _loadCategories() async {
    final rows = await ref.read(categoryRepositoryProvider).list();
    if (mounted) setState(() => _categories = rows);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await ref.read(reportServiceProvider).stockReport(
          from: _period.from,
          to: _period.to,
          categoryId: _categoryId,
        );
    if (mounted) {
      setState(() {
        _data = data;
        _loading = false;
      });
    }
  }

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final canExport = ref.watch(sessionProvider.select((s) => s.permissions.contains('report.export')));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Laporan Stok'),
          actions: [
            if (canExport && data != null) ...[
              IconButton(
                icon: const Icon(CupertinoIcons.table),
                onPressed: () => runReportExport(
                  context,
                  ref,
                  subject: 'Laporan Stok',
                  export: (ctx) => ref.read(exportServiceProvider).exportStockXlsx(data, ctx),
                ),
              ),
              IconButton(
                icon: const Icon(CupertinoIcons.doc_text),
                onPressed: () => runReportExport(
                  context,
                  ref,
                  subject: 'Laporan Stok',
                  export: (ctx) => ref.read(exportServiceProvider).exportStockPdf(data, ctx),
                ),
              ),
            ],
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Valuasi Stok'), Tab(text: 'Mutasi Stok')]),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: ReportFilterBar(
                preset: _preset,
                period: _period,
                onPresetChanged: (preset, period) {
                  setState(() {
                    _preset = preset;
                    _period = period;
                  });
                  _load();
                },
                onCustomRange: (period) {
                  setState(() {
                    _preset = ReportPreset.custom;
                    _period = period;
                  });
                  _load();
                },
                extraFilters: [
                  DropdownButton<String?>(
                    value: _categoryId,
                    hint: const Text('Kategori'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Semua kategori')),
                      for (final category in _categories)
                        DropdownMenuItem(value: category.id, child: Text(category.nama)),
                    ],
                    onChanged: (value) {
                      setState(() => _categoryId = value);
                      _load();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            SummaryCard(
                              label: 'Nilai Stok Total',
                              value: formatRupiah(data?.nilaiStokTotal ?? 0),
                              icon: CupertinoIcons.cube_box,
                            ),
                            const SizedBox(height: 12),
                            ReportTable(
                              headers: const ['Produk', 'Stok', 'Satuan', 'HPP', 'Nilai Stok', 'Kritis'],
                              rowColors: [
                                for (final product in data?.products ?? const <StockProductRow>[])
                                  product.isCritical ? Colors.red.shade50 : null,
                              ],
                              onRowTap: (index) {
                                final product = data!.products[index];
                                context.push('/products/detail/${product.productId}');
                              },
                              rows: [
                                for (final product in data?.products ?? const <StockProductRow>[])
                                  [
                                    product.nama,
                                    '${product.stok}',
                                    product.satuan,
                                    formatRupiah(product.hargaModal),
                                    formatRupiah(product.nilaiStok),
                                    product.isCritical ? 'ya' : 'tidak',
                                  ],
                              ],
                            ),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            ReportTable(
                              headers: const ['Tanggal', 'Produk', 'Tipe', 'Qty', 'Stok Setelah', 'Referensi'],
                              rows: [
                                for (final row in data?.movements ?? const <StockMovementRow>[])
                                  [
                                    _date(row.tanggal),
                                    row.productNama,
                                    row.tipe,
                                    '${row.qty}',
                                    '${row.qtySesudah}',
                                    row.referensi ?? '-',
                                  ],
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
