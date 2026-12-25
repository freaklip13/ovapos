import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

class ProductReportPage extends ConsumerStatefulWidget {
  const ProductReportPage({super.key});

  @override
  ConsumerState<ProductReportPage> createState() => _ProductReportPageState();
}

class _ProductReportPageState extends ConsumerState<ProductReportPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  ReportPreset _preset = ReportPreset.today;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.today);
  String? _categoryId;
  int _topLimit = 20;
  List<Category> _categories = const [];
  ProductReport? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)..addListener(_onTabChanged);
    _loadCategories();
    _load();
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging && mounted) {
      setState(() {});
    }
  }

  Future<void> _loadCategories() async {
    final categories = await ref.read(categoryRepositoryProvider).list();
    if (mounted) setState(() => _categories = categories);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final report = await ref.read(reportServiceProvider).productReport(
            from: _period.from,
            to: _period.to,
            categoryId: _categoryId,
            topLimit: _topLimit,
          );
      if (mounted) setState(() => _report = report);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  String _margin(ProductStat row) =>
      row.omzet == 0 ? '0%' : '${(row.laba * 100 / row.omzet).toStringAsFixed(1).replaceAll('.', ',')}%';

  String _filterInfo() {
    String? categoryName;
    for (final category in _categories) {
      if (category.id == _categoryId) {
        categoryName = category.nama;
        break;
      }
    }
    return 'Periode: ${_date(_period.from)} - ${_date(_period.to)} | '
        'Kategori: ${categoryName ?? 'Semua'} | Top: $_topLimit';
  }

  @override
  Widget build(BuildContext context) {
    final canExport = ref.watch(sessionProvider.select((s) => s.permissions.contains('report.export')));
    final report = _report;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Produk'),
        actions: [
          if (canExport) ...[
            IconButton(
              tooltip: 'Export XLSX',
              icon: const Icon(CupertinoIcons.table),
              onPressed: report == null
                  ? null
                  : () => runReportExport(
                        context,
                        ref,
                        subject: 'Laporan Produk',
                        filterInfo: _filterInfo(),
                        export: (ctx) => ref.read(exportServiceProvider).exportProductXlsx(report, ctx),
                      ),
            ),
            IconButton(
              tooltip: 'Export PDF',
              icon: const Icon(CupertinoIcons.doc_text),
              onPressed: report == null
                  ? null
                  : () => runReportExport(
                        context,
                        ref,
                        subject: 'Laporan Produk',
                        filterInfo: _filterInfo(),
                        export: (ctx) => ref.read(exportServiceProvider).exportProductPdf(report, ctx),
                      ),
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            ReportFilterBar(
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
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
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
                for (final limit in const [5, 10, 20, 50])
                  ChoiceChip(
                    label: Text('Top $limit'),
                    selected: _topLimit == limit,
                    onSelected: (_) {
                      setState(() => _topLimit = limit);
                      _load();
                    },
                  ),
              ],
            ),
            const Divider(height: 24),
            if (report != null) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SummaryCard(label: 'Produk Terjual', value: '${report.productTerjualCount}'),
                  SummaryCard(label: 'Dead Stock', value: '${report.deadStockCount}'),
                  SummaryCard(label: 'Nilai Dead Stock', value: formatRupiah(report.deadStockValue)),
                ],
              ),
              const SizedBox(height: 12),
            ],
            TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              onTap: (_) => setState(() {}),
              tabs: const [
                Tab(text: 'Terlaris'),
                Tab(text: 'Tidak Terjual (Dead Stock)'),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (report == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Tidak ada data produk di periode ini.')),
              )
            else if (_tabController.index == 0)
              ReportTable(
                headers: const ['Produk', 'Qty', 'Omzet', 'Laba', 'Margin'],
                rows: [
                  for (final row in report.topProducts)
                    [
                      row.nama,
                      '${row.qty}',
                      formatRupiah(row.omzet),
                      formatRupiah(row.laba),
                      _margin(row),
                    ],
                ],
              )
            else
              ReportTable(
                headers: const ['Produk', 'SKU', 'Stok', 'Harga Modal', 'Nilai Stok'],
                rows: [
                  for (final row in report.deadStock)
                    [
                      row.nama,
                      row.sku,
                      '${row.stok} ${row.satuan}',
                      formatRupiah(row.hargaModal),
                      formatRupiah(row.nilaiStok),
                    ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
