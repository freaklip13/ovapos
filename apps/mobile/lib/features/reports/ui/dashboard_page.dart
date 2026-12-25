import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../data/report_service.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  DashboardToday? _today;
  List<DailyStat> _week = const [];
  List<DailyStat> _month = const [];
  List<ProductStat> _top = const [];
  List<ProductStockCritical> _low = const [];
  String _topOrder = 'qty';
  bool _hasShift = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = ref.read(reportServiceProvider);
      final now = DateTime.now();
      final results = await Future.wait<Object?>([
        service.todaySummary(),
        service.dailyStats(from: now.subtract(const Duration(days: 6)), to: now),
        service.dailyStats(from: now.subtract(const Duration(days: 29)), to: now),
        service.topProducts(
          from: now.subtract(const Duration(days: 29)),
          to: now,
          orderBy: _topOrder,
        ),
        service.lowStockProducts(),
        ref.read(shiftRepositoryProvider).findActiveByDevice(),
      ]);
      if (!mounted) return;
      setState(() {
        _today = results[0] as DashboardToday;
        _week = results[1] as List<DailyStat>;
        _month = results[2] as List<DailyStat>;
        _top = results[3] as List<ProductStat>;
        _low = results[4] as List<ProductStockCritical>;
        _hasShift = results[5] != null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadTop() async {
    final now = DateTime.now();
    final rows = await ref.read(reportServiceProvider).topProducts(
          from: now.subtract(const Duration(days: 29)),
          to: now,
          orderBy: _topOrder,
        );
    if (mounted) setState(() => _top = rows);
  }

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final today = _today;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(CupertinoIcons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Gagal memuat dashboard. Coba lagi.'),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: _load, child: const Text('Refresh')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      Text(
                        'Hari ini · ${_date(DateTime.now())}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (today != null) _summaryCards(today),
                      const SizedBox(height: 16),
                      _sectionTitle('Omzet 7 Hari Terakhir'),
                      _BarChart(stats: _week),
                      const SizedBox(height: 16),
                      _sectionTitle('Omzet 30 Hari Terakhir'),
                      _LineChart(stats: _month),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: _sectionTitle('Top 5 Produk')),
                          DropdownButton<String>(
                            value: _topOrder,
                            items: const [
                              DropdownMenuItem(value: 'qty', child: Text('Qty')),
                              DropdownMenuItem(value: 'omzet', child: Text('Omzet')),
                              DropdownMenuItem(value: 'laba', child: Text('Laba')),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() => _topOrder = value);
                              _loadTop();
                            },
                          ),
                        ],
                      ),
                      for (var i = 0; i < _top.length && i < 5; i++)
                        ListTile(
                          dense: true,
                          leading: CircleAvatar(radius: 12, child: Text('${i + 1}')),
                          title: Text(_top[i].nama, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${_top[i].qty} terjual · ${formatRupiah(_top[i].omzet)} · laba ${formatRupiah(_top[i].laba)}',
                          ),
                        ),
                      Text(
                        'Omzet sebelum diskon transaksi.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      _sectionTitle('Stok Kritis'),
                      if (_low.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: Text('Semua stok aman ✓'),
                        )
                      else
                        for (final product in _low.take(10))
                          ListTile(
                            dense: true,
                            leading: Icon(
                              CupertinoIcons.cube_box,
                              color: product.stok <= 0 ? Colors.red : Colors.orange,
                            ),
                            title: Text(product.nama),
                            subtitle: Text('Stok ${product.stok} / min ${product.stokMinimum} ${product.satuan}'),
                            onTap: () => context.push('/products/detail/${product.productId}'),
                          ),
                      const SizedBox(height: 16),
                      _sectionTitle('Aksi Cepat'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!_hasShift)
                            ActionChip(
                              avatar: const Icon(CupertinoIcons.play_arrow),
                              label: const Text('Buka Shift'),
                              onPressed: () async {
                                await context.push('/shift/open');
                                await _load();
                              },
                            ),
                          ActionChip(
                            avatar: const Icon(CupertinoIcons.calendar_today),
                            label: const Text('Laporan Hari Ini'),
                            onPressed: () => context.push('/reports/sales?from=today&to=today'),
                          ),
                          ActionChip(
                            avatar: const Icon(CupertinoIcons.calendar),
                            label: const Text('Laporan 7 Hari'),
                            onPressed: () => context.push('/reports/sales?from=7days&to=today'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _summaryCards(DashboardToday data) {
    final cards = [
      ('Omzet', formatRupiah(data.omzet)),
      ('Transaksi', '${data.transaksiCount}'),
      ('Rata-rata', formatRupiah(data.avgTransaksi.round())),
      ('Item Terjual', '${data.itemTerjual}'),
      ('Laba Kotor', formatRupiah(data.labaKotor)),
      ('Void / Refund', 'V: ${data.voidCount} · R: ${data.refundCount}'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final card in cards)
          Container(
            width: 160,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(card.$1, style: Theme.of(context).textTheme.bodySmall),
                Text(card.$2, style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.stats});

  final List<DailyStat> stats;

  String _short(int value) {
    if (value >= 1000000000) return '${(value / 1000000000).toStringAsFixed(1)}M';
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(0)}jt';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(0)}k';
    return '$value';
  }

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) {
      return const SizedBox(height: 160, child: Center(child: Text('Belum ada data.')));
    }
    final maxValue = stats.fold<int>(1, (max, stat) => math.max(max, stat.omzet));

    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final stat in stats)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${stat.date.day}/${stat.date.month}: ${formatRupiah(stat.omzet)} · ${stat.transaksiCount} trx',
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(_short(stat.omzet), style: const TextStyle(fontSize: 8)),
                      const SizedBox(height: 2),
                      Container(
                        height: math.max(2, 110 * stat.omzet / maxValue),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('${stat.date.day}/${stat.date.month}', style: const TextStyle(fontSize: 8)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LineChart extends StatelessWidget {
  const _LineChart({required this.stats});

  final List<DailyStat> stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onTapDown: (details) {
            if (stats.isEmpty) return;
            final index = (details.localPosition.dx / constraints.maxWidth * stats.length)
                .floor()
                .clamp(0, stats.length - 1);
            final stat = stats[index];
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${stat.date.day}/${stat.date.month}: ${formatRupiah(stat.omzet)} · ${stat.transaksiCount} trx',
                ),
              ),
            );
          },
          child: SizedBox(
            height: 140,
            width: double.infinity,
            child: CustomPaint(
              painter: _LinePainter(
                values: stats.map((stat) => stat.omzet).toList(),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.values, required this.color});

  final List<int> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxValue = values.fold<int>(1, math.max);
    final dx = size.width / (values.length - 1);

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = i * dx;
      final y = size.height - (values[i] / maxValue) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => true;
}
