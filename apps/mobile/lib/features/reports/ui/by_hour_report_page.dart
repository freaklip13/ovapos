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

class ByHourReportPage extends ConsumerStatefulWidget {
  const ByHourReportPage({super.key});

  @override
  ConsumerState<ByHourReportPage> createState() => _ByHourReportPageState();
}

class _ByHourReportPageState extends ConsumerState<ByHourReportPage> {
  ReportPreset _preset = ReportPreset.today;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.today);
  List<HourStat> _rows = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ref.read(reportServiceProvider).byHour(from: _period.from, to: _period.to);
    if (mounted) {
      setState(() {
        _rows = rows;
        _loading = false;
      });
    }
  }

  List<int> _daypart(bool Function(int jam) test) {
    var trx = 0;
    var omzet = 0;
    var item = 0;
    for (final row in _rows.where((r) => test(r.jam))) {
      trx += row.transaksi;
      omzet += row.omzet;
      item += row.item;
    }
    return [trx, omzet, item];
  }

  @override
  Widget build(BuildContext context) {
    final canExport = ref.watch(sessionProvider.select((s) => s.permissions.contains('report.export')));
    final maxOmzet = _rows.fold<int>(1, (max, row) => math.max(max, row.omzet));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Per Jam'),
        actions: [
          if (canExport) ...[
            IconButton(
              icon: const Icon(CupertinoIcons.table),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Per Jam',
                export: (ctx) => ref.read(exportServiceProvider).exportByHourXlsx(_rows, ctx),
              ),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.doc_text),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Per Jam',
                export: (ctx) => ref.read(exportServiceProvider).exportByHourPdf(_rows, ctx),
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
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final row in _rows)
                      Expanded(
                        child: Tooltip(
                          message: '${row.jam}:00 · ${formatRupiah(row.omzet)} · ${row.transaksi} trx',
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                height: math.max(2, 110 * row.omzet / maxOmzet),
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              SizedBox(
                                height: 12,
                                child: row.jam % 3 == 0
                                    ? Text('${row.jam}', style: const TextStyle(fontSize: 7))
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _daypartCard('Breakfast (<10)', _daypart((j) => j < 10)),
                  _daypartCard('Lunch (10-15)', _daypart((j) => j >= 10 && j < 15)),
                  _daypartCard('Dinner (15-21)', _daypart((j) => j >= 15 && j < 21)),
                  _daypartCard('Late (21-24)', _daypart((j) => j >= 21)),
                ],
              ),
              const SizedBox(height: 12),
              ReportTable(
                headers: const ['Jam', 'Transaksi', 'Omzet', 'Item'],
                rows: [
                  for (final row in _rows)
                    [
                      '${row.jam.toString().padLeft(2, '0')}:00',
                      '${row.transaksi}',
                      formatRupiah(row.omzet),
                      '${row.item}',
                    ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _daypartCard(String label, List<int> values) {
    return SummaryCard(
      label: label,
      value: formatRupiah(values[1]),
      subtitle: '${values[0]} trx · ${values[2]} item',
    );
  }
}
