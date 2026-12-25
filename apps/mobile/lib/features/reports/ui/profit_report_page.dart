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
import 'widgets/report_format.dart';
import 'widgets/report_period.dart';
import 'widgets/report_table.dart';
import 'widgets/summary_card.dart';

class ProfitReportPage extends ConsumerStatefulWidget {
  const ProfitReportPage({super.key});

  @override
  ConsumerState<ProfitReportPage> createState() => _ProfitReportPageState();
}

class _ProfitReportPageState extends ConsumerState<ProfitReportPage> {
  ReportPreset _preset = ReportPreset.today;
  ReportPeriod _period = ReportPeriod.resolve(ReportPreset.today);
  String? _kasirId;
  String _groupBy = 'hari';
  List<User> _users = const [];
  ProfitReport? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _load();
  }

  Future<void> _loadUsers() async {
    final users = await ref.read(authRepositoryProvider).listUsers(activeOnly: false);
    if (mounted) setState(() => _users = users);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await ref.read(reportServiceProvider).profitReport(
          from: _period.from,
          to: _period.to,
          kasirId: _kasirId,
        );
    if (mounted) {
      setState(() {
        _data = data;
        _loading = false;
      });
    }
  }

  List<ProfitRow> _rows() {
    final rows = _data?.rows ?? const <ProfitRow>[];
    if (_groupBy == 'hari') return rows;
    final map = <String, List<ProfitRow>>{};
    for (final row in rows) {
      final key = _groupBy == 'minggu'
          ? row.periode.subtract(Duration(days: row.periode.weekday - 1)).toIso8601String().substring(0, 10)
          : '${row.periode.year}-${row.periode.month.toString().padLeft(2, '0')}';
      map.putIfAbsent(key, () => []).add(row);
    }
    final result = [
      for (final list in map.values)
        ProfitRow(
          periode: list.first.periode,
          omzet: list.fold(0, (s, r) => s + r.omzet),
          hpp: list.fold(0, (s, r) => s + r.hpp),
        ),
    ];
    result.sort((a, b) => a.periode.compareTo(b.periode));
    return result;
  }

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  String _percent(double value) => formatPercent(value);

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final canExport = ref.watch(sessionProvider.select((s) => s.permissions.contains('report.export')));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Laba Kotor'),
        actions: [
          if (canExport && data != null) ...[
            IconButton(
              tooltip: 'Export XLSX',
              icon: const Icon(CupertinoIcons.table),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Laba Kotor',
                export: (ctx) => ref.read(exportServiceProvider).exportProfitXlsx(data, ctx),
              ),
            ),
            IconButton(
              tooltip: 'Export PDF',
              icon: const Icon(CupertinoIcons.doc_text),
              onPressed: () => runReportExport(
                context,
                ref,
                subject: 'Laporan Laba Kotor',
                export: (ctx) => ref.read(exportServiceProvider).exportProfitPdf(data, ctx),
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
              extraFilters: [
                DropdownButton<String?>(
                  value: _kasirId,
                  hint: const Text('Kasir'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Semua kasir')),
                    for (final user in _users) DropdownMenuItem(value: user.id, child: Text(user.nama)),
                  ],
                  onChanged: (value) {
                    setState(() => _kasirId = value);
                    _load();
                  },
                ),
                for (final entry in const {'hari': 'Hari', 'minggu': 'Minggu', 'bulan': 'Bulan'}.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _groupBy == entry.key,
                    onSelected: (_) => setState(() => _groupBy = entry.key),
                  ),
              ],
            ),
            const Divider(height: 24),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (data == null)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Gagal memuat laporan.')))
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SummaryCard(label: 'Omzet', value: formatRupiah(data.omzet), icon: CupertinoIcons.money_dollar),
                  SummaryCard(label: 'HPP', value: formatRupiah(data.hpp), icon: CupertinoIcons.cube_box),
                  SummaryCard(label: 'Laba Kotor', value: formatRupiah(data.labaKotor), icon: CupertinoIcons.graph_square),
                  SummaryCard(label: 'Margin', value: _percent(data.margin), icon: CupertinoIcons.percent),
                ],
              ),
              const SizedBox(height: 12),
              ReportTable(
                headers: const ['Periode', 'Omzet', 'HPP', 'Laba', 'Margin'],
                rows: [
                  for (final row in _rows())
                    [
                      _date(row.periode),
                      formatRupiah(row.omzet),
                      formatRupiah(row.hpp),
                      formatRupiah(row.laba),
                      _percent(row.margin),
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
