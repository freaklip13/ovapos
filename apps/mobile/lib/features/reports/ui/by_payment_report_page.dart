import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/report_service.dart';
import 'report_export_helper.dart';
import 'widgets/report_filter_bar.dart';
import 'widgets/report_period.dart';
import 'widgets/report_table.dart';
import 'widgets/summary_card.dart';

class ByPaymentReportPage extends ConsumerStatefulWidget {
  const ByPaymentReportPage({super.key});

  @override
  ConsumerState<ByPaymentReportPage> createState() => _ByPaymentReportPageState();
}

class _ByPaymentReportPageState extends ConsumerState<ByPaymentReportPage> {
  static const _colors = [
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.teal,
    Colors.red,
  ];

  ReportPreset _preset = ReportPreset.today;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.today);
  List<PaymentMethodStat> _rows = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ref
        .read(reportServiceProvider)
        .byPaymentMethod(from: _period.from, to: _period.to);
    if (mounted) {
      setState(() {
        _rows = rows;
        _loading = false;
      });
    }
  }

  int get _total => _rows.fold(0, (sum, row) => sum + row.total);

  @override
  Widget build(BuildContext context) {
    final canExport = ref.watch(sessionProvider.select((s) => s.permissions.contains('report.export')));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Per Metode Bayar'),
        actions: [
          if (canExport) ...[
            IconButton(
              icon: const Icon(CupertinoIcons.table),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Per Metode',
                export: (ctx) => ref.read(exportServiceProvider).exportByPaymentXlsx(_rows, ctx),
              ),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.doc_text),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Per Metode',
                export: (ctx) => ref.read(exportServiceProvider).exportByPaymentPdf(_rows, ctx),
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
            const Divider(height: 24),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else ...[
              SummaryCard(label: 'Total Pembayaran', value: formatRupiah(_total), icon: CupertinoIcons.money_dollar),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CustomPaint(
                      painter: _PiePainter(
                        values: [for (final row in _rows) row.total],
                        colors: _colors,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        for (var i = 0; i < _rows.length; i++)
                          Row(
                            children: [
                              Container(width: 10, height: 10, color: _colors[i % _colors.length]),
                              const SizedBox(width: 6),
                              Expanded(child: Text(_rows[i].metode)),
                              Text(formatRupiah(_rows[i].total)),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ReportTable(
                headers: const ['Metode', 'Transaksi', 'Total', '%'],
                rows: [
                  for (final row in _rows)
                    [
                      row.metode,
                      '${row.transaksi}',
                      formatRupiah(row.total),
                      _total == 0 ? '0%' : '${(row.total * 100 / _total).toStringAsFixed(1)}%',
                    ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter({required this.values, required this.colors});

  final List<int> values;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total <= 0) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        math.min(size.width, size.height) / 2,
        Paint()..color = Colors.grey.shade300,
      );
      return;
    }

    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * 2 * math.pi;
      canvas.drawArc(rect, start, sweep, true, Paint()..color = colors[i % colors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_PiePainter oldDelegate) => true;
}
