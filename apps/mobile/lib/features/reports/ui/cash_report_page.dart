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

class CashReportPage extends ConsumerStatefulWidget {
  const CashReportPage({super.key});

  @override
  ConsumerState<CashReportPage> createState() => _CashReportPageState();
}

class _CashReportPageState extends ConsumerState<CashReportPage> {
  ReportPreset _preset = ReportPreset.last7Days;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.last7Days);
  CashReport? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await ref.read(reportServiceProvider).cashReport(from: _period.from, to: _period.to);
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Kas / Shift'),
        actions: [
          if (canExport && data != null) ...[
            IconButton(
              icon: const Icon(CupertinoIcons.table),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Kas',
                export: (ctx) => ref.read(exportServiceProvider).exportCashXlsx(data, ctx),
              ),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.doc_text),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Kas',
                export: (ctx) => ref.read(exportServiceProvider).exportCashPdf(data, ctx),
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
            else if (data == null)
              const Center(child: Text('Gagal memuat laporan.'))
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SummaryCard(label: 'Total Shift', value: '${data.shifts.length}', icon: CupertinoIcons.money_dollar),
                  SummaryCard(
                    label: 'Total Selisih',
                    value: formatRupiah(data.totalSelisih),
                    // Cupertino tidak punya ikon balance; chart_bar terdekat.
                    icon: CupertinoIcons.chart_bar,
                    valueColor: data.totalSelisih == 0 ? Colors.green : Colors.red,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ReportTable(
                headers: const [
                  'Shift', 'Kasir', 'Kas Awal', 'Tunai', 'Non-Tunai',
                  'Kas Sistem', 'Kas Fisik', 'Selisih', 'Status',
                ],
                rowColors: [
                  for (final row in data.shifts)
                    row.selisih == 0 ? null : Colors.red.shade50,
                ],
                rows: [
                  for (final row in data.shifts)
                    [
                      _date(row.dibukaAt),
                      row.kasirNama,
                      formatRupiah(row.kasAwal),
                      formatRupiah(row.totalTunai),
                      formatRupiah(row.totalNonTunai),
                      formatRupiah(row.kasSistem),
                      formatRupiah(row.kasAkhir),
                      formatRupiah(row.selisih),
                      row.isOpen ? 'OPEN' : 'CLOSED',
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
