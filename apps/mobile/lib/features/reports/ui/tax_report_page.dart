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

class TaxReportPage extends ConsumerStatefulWidget {
  const TaxReportPage({super.key});

  @override
  ConsumerState<TaxReportPage> createState() => _TaxReportPageState();
}

class _TaxReportPageState extends ConsumerState<TaxReportPage> {
  ReportPreset _preset = ReportPreset.today;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.today);
  String _groupBy = 'hari';
  TaxReport? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final report = await ref.read(reportServiceProvider).taxReport(
            from: _period.from,
            to: _period.to,
            groupBy: _groupBy,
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

  String _filterInfo() =>
      'Periode: ${_date(_period.from)} - ${_date(_period.to)} | Kelompok: $_groupBy';

  @override
  Widget build(BuildContext context) {
    final canExport = ref.watch(sessionProvider.select((s) => s.permissions.contains('report.export')));
    final report = _report;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Pajak'),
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
                        subject: 'Laporan Pajak',
                        filterInfo: _filterInfo(),
                        export: (ctx) => ref.read(exportServiceProvider).exportTaxXlsx(report, ctx),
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
                        subject: 'Laporan Pajak',
                        filterInfo: _filterInfo(),
                        export: (ctx) => ref.read(exportServiceProvider).exportTaxPdf(report, ctx),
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
              children: [
                for (final entry in const {'hari': 'Hari', 'minggu': 'Minggu', 'bulan': 'Bulan'}.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _groupBy == entry.key,
                    onSelected: (_) {
                      setState(() => _groupBy = entry.key);
                      _load();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(CupertinoIcons.info_circle, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Laporan memakai tipe pajak saat ini. '
                      'Nominal pajak diambil dari snapshot transaksi.',
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 24),
            if (report != null) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SummaryCard(label: 'DPP Total', value: formatRupiah(report.dppTotal)),
                  SummaryCard(label: 'Pajak Total', value: formatRupiah(report.pajakTotal)),
                  SummaryCard(
                    label: 'Effective Rate',
                    value: '${report.effectiveRate.toStringAsFixed(2).replaceAll('.', ',')}%',
                  ),
                  SummaryCard(label: 'Transaksi', value: '${report.transaksiCount}'),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (report == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Tidak ada data pajak di periode ini.')),
              )
            else
              ReportTable(
                headers: const ['Periode', 'Transaksi', 'DPP', 'Pajak', 'Rate'],
                rows: [
                  for (final row in report.rows)
                    [
                      _date(row.periode),
                      '${row.transaksi}',
                      formatRupiah(row.dpp),
                      formatRupiah(row.pajak),
                      '${row.rate.toStringAsFixed(2).replaceAll('.', ',')}%',
                    ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
