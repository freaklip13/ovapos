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

class ByCategoryReportPage extends ConsumerStatefulWidget {
  const ByCategoryReportPage({super.key});

  @override
  ConsumerState<ByCategoryReportPage> createState() => _ByCategoryReportPageState();
}

class _ByCategoryReportPageState extends ConsumerState<ByCategoryReportPage> {
  ReportPreset _preset = ReportPreset.today;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.today);
  List<CategoryStat> _rows = const [];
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
        .byCategory(from: _period.from, to: _period.to);
    if (mounted) {
      setState(() {
        _rows = rows;
        _loading = false;
      });
    }
  }

  String _percent(CategoryStat row) =>
      row.omzet == 0 ? '0%' : '${(row.laba * 100 / row.omzet).toStringAsFixed(1).replaceAll('.', ',')}%';

  @override
  Widget build(BuildContext context) {
    final canExport = ref.watch(sessionProvider.select((s) => s.permissions.contains('report.export')));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Per Kategori'),
        actions: [
          if (canExport) ...[
            IconButton(
              icon: const Icon(CupertinoIcons.table),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Per Kategori',
                export: (ctx) => ref.read(exportServiceProvider).exportByCategoryXlsx(_rows, ctx),
              ),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.doc_text),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Per Kategori',
                export: (ctx) => ref.read(exportServiceProvider).exportByCategoryPdf(_rows, ctx),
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
            else
              ReportTable(
                headers: const ['Kategori', 'Qty', 'Omzet', 'HPP', 'Laba', 'Margin'],
                rows: [
                  for (final row in _rows)
                    [
                      row.nama,
                      '${row.qty}',
                      formatRupiah(row.omzet),
                      formatRupiah(row.hpp),
                      formatRupiah(row.laba),
                      _percent(row),
                    ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
